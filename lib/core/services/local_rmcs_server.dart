import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../models/parchi_models.dart';
import '../../models/rmcs_models.dart';

enum RmcsNetPhase {
  lobby,
  rajaMantriGuess,
  roundResolved,
  matchFinished,
}

/// Public seat summary for RMCS multiplayer lobby & table.
class RmcsSeatInfo {
  const RmcsSeatInfo({
    required this.seatIndex,
    required this.name,
    required this.isBot,
    required this.isConnected,
  });

  final int seatIndex;
  final String name;
  final bool isBot;
  final bool isConnected;

  Map<String, dynamic> toJson() => {
        'seatIndex': seatIndex,
        'name': name,
        'isBot': isBot,
        'isConnected': isConnected,
      };

  factory RmcsSeatInfo.fromJson(Map<String, dynamic> json) {
    return RmcsSeatInfo(
      seatIndex: (json['seatIndex'] as num).toInt(),
      name: json['name'] as String,
      isBot: json['isBot'] as bool,
      isConnected: json['isConnected'] as bool,
    );
  }
}

/// Synchronized RMCS state snapshot pushed to Host (seat 0) and remote Clients.
class RmcsMultiplayerSnapshot {
  const RmcsMultiplayerSnapshot({
    required this.mySeatIndex,
    required this.phase,
    required this.seats,
    required this.totalRounds,
    required this.currentRound,
    required this.myRole,
    required this.publicRoles,
    required this.history,
    required this.statusText,
    this.lastRecord,
  });

  final int mySeatIndex;
  final RmcsNetPhase phase;
  final List<RmcsSeatInfo> seats;
  final int? totalRounds;
  final int currentRound;
  final RmcsRole? myRole;
  final List<RmcsRole?> publicRoles;
  final List<RmcsRoundRecord> history;
  final String statusText;
  final RmcsRoundRecord? lastRecord;
}

/// Authoritative offline TCP Host Server (port 4546) for Raja-Mantri-Chor-Sipahi.
///
/// Strictly enforces role privacy: each client receives ONLY its own private role
/// (`myRole`) while Sipahi and Chor remain `null` in `publicRoles` until Mantri guesses.
class LocalRmcsHostServer {
  LocalRmcsHostServer({
    required this.hostName,
    required this.totalRounds,
  });

  static const int defaultPort = 4546;

  final String hostName;
  final int? totalRounds;
  final math.Random _random = math.Random();

  ServerSocket? _serverSocket;
  final Map<int, Socket> _clientSockets = {};
  final Map<int, StreamSubscription<String>> _socketSubs = {};

  final List<String> _seatNames = ['', 'Player 2', 'Player 3', 'Player 4'];
  final List<bool> _seatIsBot = [false, true, true, true];
  final List<bool> _seatConnected = [true, false, false, false];

  RmcsNetPhase _phase = RmcsNetPhase.lobby;
  int _currentRound = 0;
  List<RmcsRole> _roles = const [];
  final List<RmcsRoundRecord> _history = [];
  RmcsRoundRecord? _lastRecord;
  String _statusText = 'Waiting for friends to scan QR...';
  Timer? _botGuessTimer;

  final _stateController =
      StreamController<RmcsMultiplayerSnapshot>.broadcast();
  final _chatController = StreamController<ParchiChatBubble>.broadcast();

  Stream<RmcsMultiplayerSnapshot> get stateStream => _stateController.stream;
  Stream<ParchiChatBubble> get chatStream => _chatController.stream;

  int get boundPort => _serverSocket?.port ?? defaultPort;

  Future<void> start({int port = defaultPort}) async {
    _seatNames[0] = hostName.trim().isEmpty ? 'Host' : hostName.trim();
    _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    _serverSocket!.listen(_handleIncomingClient);
    _emitHostSnapshot();
  }

  void _handleIncomingClient(Socket socket) {
    if (_phase != RmcsNetPhase.lobby) {
      socket.destroy();
      return;
    }

    int? assignedSeat;
    for (var seat = 1; seat <= 3; seat++) {
      if (!_seatConnected[seat]) {
        assignedSeat = seat;
        break;
      }
    }
    if (assignedSeat == null) {
      socket.destroy();
      return;
    }

    final seat = assignedSeat;
    _clientSockets[seat] = socket;
    _seatConnected[seat] = true;
    _seatIsBot[seat] = false;
    _seatNames[seat] = 'Player ${seat + 1}';

    _sendJson(socket, {
      'type': 'WELCOME',
      'seatIndex': seat,
      'totalRounds': totalRounds,
    });
    _broadcastLobby();

    final sub = utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .listen(
          (line) => _handleClientMessage(seat, line),
          onError: (_) => _handleDisconnect(seat),
          onDone: () => _handleDisconnect(seat),
        );
    _socketSubs[seat] = sub;
  }

  void _handleClientMessage(int seat, String line) {
    try {
      final msg = jsonDecode(line) as Map<String, dynamic>;
      switch (msg['type'] as String?) {
        case 'JOIN':
          final name = (msg['name'] as String?)?.trim();
          if (name != null && name.isNotEmpty) {
            _seatNames[seat] = name.length > 14 ? name.substring(0, 14) : name;
          }
          if (_phase == RmcsNetPhase.lobby) _broadcastLobby();
        case 'GUESS_CHOR':
          final target = (msg['targetSeat'] as num?)?.toInt();
          if (target != null) {
            submitGuess(seat, target);
          }
        case 'CHAT_MSG':
          sendChat(
            senderId: seat,
            emoji: (msg['emoji'] as String?) ?? '',
            text: (msg['text'] as String?) ?? '',
          );
      }
    } catch (e) {
      debugPrint('Malformed RMCS packet from seat $seat: $e');
    }
  }

  void _handleDisconnect(int seat) {
    _socketSubs.remove(seat)?.cancel();
    _clientSockets.remove(seat)?.destroy();
    _seatConnected[seat] = false;
    _seatIsBot[seat] = true;
    _seatNames[seat] = _phase == RmcsNetPhase.lobby ? 'Open Seat' : 'Bot ${seat + 1}';

    if (_phase == RmcsNetPhase.lobby) {
      _broadcastLobby();
    } else {
      _broadcastRoundState();
      if (_phase == RmcsNetPhase.rajaMantriGuess &&
          _roles.indexOf(RmcsRole.mantri) == seat) {
        _scheduleBotGuess(seat);
      }
    }
  }

  /// Starts the match from lobby (or resets on rematch), filling open seats with bots.
  void startMatch() {
    _history.clear();
    _currentRound = 0;
    _lastRecord = null;
    for (var s = 1; s <= 3; s++) {
      if (!_seatConnected[s]) {
        _seatIsBot[s] = true;
        _seatNames[s] = 'Bot ${['', 'Rahul', 'Amit', 'Neha'][s]}';
      }
    }
    nextRound();
  }

  /// Deals a fresh 4-parchi round and reveals Raja & Mantri publicly.
  void nextRound() {
    _botGuessTimer?.cancel();
    _currentRound++;
    _roles = RmcsEngine.dealRoles(random: _random);
    _lastRecord = null;
    _phase = RmcsNetPhase.rajaMantriGuess;

    final rajaSeat = _roles.indexOf(RmcsRole.raja);
    final mantriSeat = _roles.indexOf(RmcsRole.mantri);
    _statusText =
        '${_seatNames[rajaSeat]} (Raja): "Mera Mantri Kaun?" • ${_seatNames[mantriSeat]} must catch Chor!';

    _broadcastRoundState();

    if (_seatIsBot[mantriSeat]) {
      _scheduleBotGuess(mantriSeat);
    }
  }

  void _scheduleBotGuess(int mantriSeat) {
    _botGuessTimer?.cancel();
    _botGuessTimer = Timer(const Duration(milliseconds: 1500), () {
      if (_phase != RmcsNetPhase.rajaMantriGuess) return;
      final hidden = <int>[];
      for (var i = 0; i < 4; i++) {
        if (_roles[i] == RmcsRole.sipahi || _roles[i] == RmcsRole.chor) {
          hidden.add(i);
        }
      }
      if (hidden.isNotEmpty) {
        submitGuess(mantriSeat, hidden[_random.nextInt(hidden.length)]);
      }
    });
  }

  /// Resolves Mantri's Chor guess and syncs updated scoreboard to all 4 phones.
  void submitGuess(int callerSeat, int targetSeat) {
    if (_phase != RmcsNetPhase.rajaMantriGuess) return;
    final mantriSeat = _roles.indexOf(RmcsRole.mantri);
    if (callerSeat != mantriSeat) return;
    if (_roles[targetSeat] != RmcsRole.sipahi &&
        _roles[targetSeat] != RmcsRole.chor) {
      return;
    }

    _botGuessTimer?.cancel();
    final record = RmcsEngine.resolveRound(
      roundNumber: _currentRound,
      roles: _roles,
      guessedSeat: targetSeat,
    );
    _history.add(record);
    _lastRecord = record;

    final isMatchOver = totalRounds != null && _currentRound >= totalRounds!;
    _phase = isMatchOver
        ? RmcsNetPhase.matchFinished
        : RmcsNetPhase.roundResolved;

    _statusText = record.mantriCaughtChor
        ? '${_seatNames[mantriSeat]} caught the CHOR! (+800)'
        : '${_seatNames[mantriSeat]} tapped SIPAHI! Chor stole +800!';

    _broadcastRoundState();
  }

  void sendChat({
    required int senderId,
    required String emoji,
    required String text,
  }) {
    final clean = text.trim();
    final limited = clean.length > 30 ? clean.substring(0, 30) : clean;
    final senderName = _seatNames[senderId];

    final packet = {
      'type': 'CHAT_MSG',
      'senderId': senderId,
      'senderName': senderName,
      'emoji': emoji,
      'text': limited,
    };
    for (final socket in _clientSockets.values) {
      _sendJson(socket, packet);
    }

    _chatController.add(
      ParchiChatBubble(
        senderId: senderId,
        senderName: senderName,
        emoji: emoji,
        text: limited,
        expiresAt: DateTime.now().add(const Duration(seconds: 3)),
      ),
    );
  }

  List<RmcsSeatInfo> _buildSeats() {
    return List.generate(4, (i) {
      return RmcsSeatInfo(
        seatIndex: i,
        name: _seatNames[i],
        isBot: _seatIsBot[i],
        isConnected: i == 0 || _seatConnected[i],
      );
    });
  }

  List<RmcsRole?> _buildPublicRoles() {
    if (_roles.isEmpty) return [null, null, null, null];
    if (_phase == RmcsNetPhase.roundResolved ||
        _phase == RmcsNetPhase.matchFinished) {
      return List<RmcsRole?>.from(_roles);
    }
    // Only Raja and Mantri are publicly visible; Sipahi & Chor stay null (hidden).
    return List<RmcsRole?>.generate(4, (i) {
      final r = _roles[i];
      return (r == RmcsRole.raja || r == RmcsRole.mantri) ? r : null;
    });
  }

  void _broadcastLobby() {
    final seatsJson = _buildSeats().map((s) => s.toJson()).toList();
    for (final socket in _clientSockets.values) {
      _sendJson(socket, {
        'type': 'LOBBY_STATE',
        'seats': seatsJson,
        'totalRounds': totalRounds,
      });
    }
    _emitHostSnapshot();
  }

  void _broadcastRoundState() {
    final seatsJson = _buildSeats().map((s) => s.toJson()).toList();
    final publicRoleNames =
        _buildPublicRoles().map((r) => r?.name).toList();
    final historyJson = _history.map((h) => h.toJson()).toList();

    for (final entry in _clientSockets.entries) {
      final seat = entry.key;
      _sendJson(entry.value, {
        'type': 'ROUND_STATE',
        'phase': _phase.name,
        'seats': seatsJson,
        'totalRounds': totalRounds,
        'currentRound': _currentRound,
        'myRole': _roles.isNotEmpty ? _roles[seat].name : null,
        'publicRoles': publicRoleNames,
        'history': historyJson,
        'lastRecord': _lastRecord?.toJson(),
        'status': _statusText,
      });
    }
    _emitHostSnapshot();
  }

  void _emitHostSnapshot() {
    if (_stateController.isClosed) return;
    _stateController.add(
      RmcsMultiplayerSnapshot(
        mySeatIndex: 0,
        phase: _phase,
        seats: _buildSeats(),
        totalRounds: totalRounds,
        currentRound: _currentRound,
        myRole: _roles.isNotEmpty ? _roles[0] : null,
        publicRoles: _buildPublicRoles(),
        history: List<RmcsRoundRecord>.from(_history),
        lastRecord: _lastRecord,
        statusText: _statusText,
      ),
    );
  }

  void _sendJson(Socket socket, Map<String, dynamic> data) {
    try {
      socket.writeln(jsonEncode(data));
    } catch (_) {}
  }

  Future<void> dispose() async {
    _botGuessTimer?.cancel();
    for (final sub in _socketSubs.values) {
      await sub.cancel();
    }
    _socketSubs.clear();
    for (final s in _clientSockets.values) {
      s.destroy();
    }
    _clientSockets.clear();
    await _serverSocket?.close();
    _serverSocket = null;
    await _stateController.close();
    await _chatController.close();
  }
}

/// TCP Client for joining a Host's offline Raja-Mantri-Chor-Sipahi room.
class LocalRmcsClient {
  Socket? _socket;
  StreamSubscription<String>? _sub;

  int _mySeatIndex = 1;
  int? _totalRounds;
  RmcsNetPhase _phase = RmcsNetPhase.lobby;
  List<RmcsSeatInfo> _seats = const [];
  int _currentRound = 0;
  RmcsRole? _myRole;
  List<RmcsRole?> _publicRoles = [null, null, null, null];
  List<RmcsRoundRecord> _history = const [];
  RmcsRoundRecord? _lastRecord;
  String _statusText = 'Connected to room...';

  final _stateController =
      StreamController<RmcsMultiplayerSnapshot>.broadcast();
  final _chatController = StreamController<ParchiChatBubble>.broadcast();
  final _disconnectController = StreamController<void>.broadcast();

  Stream<RmcsMultiplayerSnapshot> get stateStream => _stateController.stream;
  Stream<ParchiChatBubble> get chatStream => _chatController.stream;
  Stream<void> get onDisconnect => _disconnectController.stream;

  Future<void> connect({
    required String hostIp,
    int port = LocalRmcsHostServer.defaultPort,
    required String playerName,
  }) async {
    _socket = await Socket.connect(
      hostIp,
      port,
      timeout: const Duration(seconds: 6),
    );

    _sub = utf8.decoder
        .bind(_socket!)
        .transform(const LineSplitter())
        .listen(
          _handleServerLine,
          onError: (_) => _notifyDisconnect(),
          onDone: _notifyDisconnect,
        );

    _sendJson({
      'type': 'JOIN',
      'name': playerName.trim().isEmpty ? 'Friend' : playerName.trim(),
    });
  }

  void _handleServerLine(String line) {
    try {
      final msg = jsonDecode(line) as Map<String, dynamic>;
      switch (msg['type'] as String?) {
        case 'WELCOME':
          _mySeatIndex = (msg['seatIndex'] as num).toInt();
          _totalRounds = (msg['totalRounds'] as num?)?.toInt();
          _emitSnapshot();

        case 'LOBBY_STATE':
          _phase = RmcsNetPhase.lobby;
          _totalRounds = (msg['totalRounds'] as num?)?.toInt();
          _seats = (msg['seats'] as List<dynamic>)
              .map((e) => RmcsSeatInfo.fromJson(e as Map<String, dynamic>))
              .toList();
          _emitSnapshot();

        case 'ROUND_STATE':
          final phaseName = msg['phase'] as String?;
          _phase = RmcsNetPhase.values.firstWhere(
            (p) => p.name == phaseName,
            orElse: () => RmcsNetPhase.rajaMantriGuess,
          );
          _totalRounds = (msg['totalRounds'] as num?)?.toInt();
          _currentRound = (msg['currentRound'] as num).toInt();
          _seats = (msg['seats'] as List<dynamic>)
              .map((e) => RmcsSeatInfo.fromJson(e as Map<String, dynamic>))
              .toList();

          final myRoleName = msg['myRole'] as String?;
          _myRole = myRoleName == null
              ? null
              : RmcsRole.values.firstWhere((r) => r.name == myRoleName);

          final rawPub = msg['publicRoles'] as List<dynamic>;
          _publicRoles = rawPub.map((name) {
            if (name == null) return null;
            return RmcsRole.values.firstWhere((r) => r.name == name as String);
          }).toList();

          _history = (msg['history'] as List<dynamic>)
              .map((e) => RmcsRoundRecord.fromJson(e as Map<String, dynamic>))
              .toList();

          final rawLast = msg['lastRecord'] as Map<String, dynamic>?;
          _lastRecord =
              rawLast == null ? null : RmcsRoundRecord.fromJson(rawLast);
          _statusText = (msg['status'] as String?) ?? '';
          _emitSnapshot();

        case 'CHAT_MSG':
          _chatController.add(
            ParchiChatBubble(
              senderId: (msg['senderId'] as num).toInt(),
              senderName: (msg['senderName'] as String?) ?? 'Player',
              emoji: (msg['emoji'] as String?) ?? '',
              text: (msg['text'] as String?) ?? '',
              expiresAt: DateTime.now().add(const Duration(seconds: 3)),
            ),
          );
      }
    } catch (e) {
      debugPrint('Malformed RMCS packet from Host: $e');
    }
  }

  void submitGuess(int targetSeat) {
    _sendJson({'type': 'GUESS_CHOR', 'targetSeat': targetSeat});
  }

  void sendChat({required String emoji, required String text}) {
    _sendJson({
      'type': 'CHAT_MSG',
      'senderId': _mySeatIndex,
      'emoji': emoji,
      'text': text,
    });
  }

  void _sendJson(Map<String, dynamic> data) {
    try {
      _socket?.writeln(jsonEncode(data));
    } catch (_) {}
  }

  void _emitSnapshot() {
    if (_stateController.isClosed) return;
    _stateController.add(
      RmcsMultiplayerSnapshot(
        mySeatIndex: _mySeatIndex,
        phase: _phase,
        seats: _seats,
        totalRounds: _totalRounds,
        currentRound: _currentRound,
        myRole: _myRole,
        publicRoles: _publicRoles,
        history: _history,
        lastRecord: _lastRecord,
        statusText: _statusText,
      ),
    );
  }

  void _notifyDisconnect() {
    if (!_disconnectController.isClosed) {
      _disconnectController.add(null);
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _socket?.destroy();
    _socket = null;
    await _stateController.close();
    await _chatController.close();
    await _disconnectController.close();
  }
}
