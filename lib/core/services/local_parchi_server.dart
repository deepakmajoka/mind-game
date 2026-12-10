import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../models/parchi_models.dart';

/// Shared snapshot pushed to UI for both Host (seat 0) and remote TCP Clients.
class ParchiMultiplayerSnapshot {
  const ParchiMultiplayerSnapshot({
    required this.mySeatIndex,
    required this.theme,
    required this.started,
    required this.myCards,
    required this.seats,
    required this.currentTurn,
    required this.passes,
    required this.statusText,
    this.cooldownSeconds = 0,
    this.winnerSeat,
    this.winnerName,
    this.winningCharacter,
    this.reveals = const [],
  });

  final int mySeatIndex;
  final ParchiTheme theme;
  final bool started;
  final List<ParchiCard> myCards;
  final List<ParchiSeatSummary> seats;
  final int currentTurn;
  final int passes;
  final String statusText;
  final int cooldownSeconds;
  final int? winnerSeat;
  final String? winnerName;
  final String? winningCharacter;
  final List<ParchiRevealHand> reveals;
}

/// Authoritative offline TCP Host Server (default port 4545) for 16 Parchi.
///
/// Strictly isolates card privacy: each client socket receives ONLY its own
/// 4/5 cards inside `HAND_UPDATE` packets.
class LocalParchiHostServer {
  LocalParchiHostServer({
    required this.theme,
    required this.hostName,
  });

  static const int defaultPort = 4545;

  final ParchiTheme theme;
  final String hostName;
  final math.Random _random = math.Random();

  ServerSocket? _serverSocket;
  final Map<int, Socket> _clientSockets = {};
  final Map<int, StreamSubscription<String>> _socketSubs = {};
  final List<String> _seatNames = ['', 'Player 2', 'Player 3', 'Player 4'];
  final List<bool> _seatIsBot = [false, true, true, true];
  final List<bool> _seatConnected = [true, false, false, false];

  late List<List<ParchiCard>> _hands;
  bool _started = false;
  int _currentTurn = 0;
  int _passes = 0;
  String _statusText = 'Waiting for players to scan QR...';
  int? _winnerSeat;
  String? _winnerName;
  String? _winningChar;
  List<ParchiRevealHand> _reveals = const [];

  Timer? _botTurnTimer;
  Timer? _botShowTimer;
  Timer? _hostCooldownTimer;
  int _hostCooldown = 0;

  final _stateController =
      StreamController<ParchiMultiplayerSnapshot>.broadcast();
  final _chatController = StreamController<ParchiChatBubble>.broadcast();

  Stream<ParchiMultiplayerSnapshot> get stateStream => _stateController.stream;
  Stream<ParchiChatBubble> get chatStream => _chatController.stream;

  int get boundPort => _serverSocket?.port ?? defaultPort;

  /// Detects the best local IPv4 address for Wi-Fi / Android-iOS Hotspot QR encoding.
  static Future<String> detectLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('192.168.') || ip.startsWith('10.')) {
            return ip;
          }
          fallback ??= ip;
        }
      }
      return fallback ?? '192.168.43.1';
    } catch (_) {
      return '192.168.43.1';
    }
  }

  Future<void> start({int port = defaultPort}) async {
    _seatNames[0] = hostName.trim().isEmpty ? 'Host' : hostName.trim();
    _hands = List.generate(4, (_) => <ParchiCard>[]);
    _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    _serverSocket!.listen(_handleIncomingClient);
    _emitHostSnapshot();
  }

  void _handleIncomingClient(Socket socket) {
    if (_started) {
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
      'theme': theme.name,
    });
    _broadcastLobbyState();

    final sub = utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .listen(
          (line) => _handleClientMessage(seat, line),
          onError: (_) => _handleClientDisconnect(seat),
          onDone: () => _handleClientDisconnect(seat),
        );
    _socketSubs[seat] = sub;
  }

  void _handleClientMessage(int seat, String rawLine) {
    try {
      final msg = jsonDecode(rawLine) as Map<String, dynamic>;
      final type = msg['type'] as String?;
      switch (type) {
        case 'JOIN':
          final name = (msg['name'] as String?)?.trim();
          if (name != null && name.isNotEmpty) {
            _seatNames[seat] = name.length > 14 ? name.substring(0, 14) : name;
          }
          if (!_started) _broadcastLobbyState();
        case 'PASS_CARD':
          final idx = (msg['cardIndex'] as num?)?.toInt();
          if (idx != null) {
            passCard(seat, idx);
          }
        case 'CLAIM_SHOW':
          claimShow(seat);
        case 'CHAT_MSG':
          final emoji = (msg['emoji'] as String?) ?? '';
          final text = (msg['text'] as String?) ?? '';
          sendChat(senderId: seat, emoji: emoji, text: text);
      }
    } catch (e) {
      debugPrint('Malformed Parchi packet from seat $seat: $e');
    }
  }

  void _handleClientDisconnect(int seat) {
    _socketSubs.remove(seat)?.cancel();
    _clientSockets.remove(seat)?.destroy();
    _seatConnected[seat] = false;
    _seatIsBot[seat] = true;
    _seatNames[seat] = _started ? 'Bot ${seat + 1}' : 'Open Seat';

    if (_started) {
      _statusText = '${_seatNames[seat]} took over disconnected seat.';
      _broadcastHandUpdates();
      if (_currentTurn == seat && _winnerSeat == null) {
        _scheduleBotTurn(seat);
      }
    } else {
      _broadcastLobbyState();
    }
  }

  /// Starts the match, filling any unconnected seats with Smart AI Bots.
  void startMatch() {
    _botTurnTimer?.cancel();
    _botShowTimer?.cancel();
    _hostCooldownTimer?.cancel();
    _hostCooldown = 0;

    for (var s = 1; s <= 3; s++) {
      if (!_seatConnected[s]) {
        _seatIsBot[s] = true;
        _seatNames[s] = 'Bot ${['', 'West', 'North', 'East'][s]}';
      }
    }

    _hands = ParchiDeck.dealHands(theme, random: _random);
    _started = true;
    _currentTurn = 0;
    _passes = 0;
    _winnerSeat = null;
    _winnerName = null;
    _winningChar = null;
    _reveals = const [];
    _statusText = '${_seatNames[0]}\'s turn to pass clockwise!';

    _broadcastHandUpdates();
  }

  /// Passes [cardIndex] clockwise from [seat] to `(seat + 1) % 4`.
  void passCard(int seat, int cardIndex) {
    if (!_started || _winnerSeat != null || _currentTurn != seat) return;
    final hand = _hands[seat];
    if (cardIndex < 0 || cardIndex >= hand.length) return;

    final passed = hand.removeAt(cardIndex);
    final nextSeat = (seat + 1) % 4;
    _hands[nextSeat].add(passed);
    _passes++;
    _currentTurn = nextSeat;
    _statusText = '${_seatNames[seat]} passed to ${_seatNames[nextSeat]}';

    _broadcastHandUpdates();

    if (_seatIsBot[nextSeat]) {
      _scheduleBotTurn(nextSeat);
    }
  }

  /// Evaluates a SHOW! claim from [seat].
  void claimShow(int seat) {
    if (!_started || _winnerSeat != null) return;

    if (_hasFourMatching(_hands[seat])) {
      _botTurnTimer?.cancel();
      _botShowTimer?.cancel();
      _hostCooldownTimer?.cancel();
      _hostCooldown = 0;

      _winnerSeat = seat;
      _winnerName = _seatNames[seat];
      _winningChar = _mostFrequentChar(_hands[seat]);
      _statusText = '$_winnerName won with 4 × $_winningChar!';
      _reveals = List.generate(4, (i) {
        return ParchiRevealHand(
          seatIndex: i,
          playerName: _seatNames[i],
          cards: List<ParchiCard>.from(_hands[i]),
        );
      });

      final payload = {
        'type': 'GAME_OVER',
        'winnerSeat': _winnerSeat,
        'winnerName': _winnerName,
        'winningChar': _winningChar,
        'reveals': _reveals.map((r) => r.toJson()).toList(),
      };
      for (final socket in _clientSockets.values) {
        _sendJson(socket, payload);
      }
      _emitHostSnapshot();
      return;
    }

    // False Show: 3-second cooldown penalty for claiming seat
    if (seat == 0) {
      _hostCooldownTimer?.cancel();
      _hostCooldown = 3;
      _emitHostSnapshot();
      _hostCooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_hostCooldown <= 1) {
          _hostCooldown = 0;
          t.cancel();
        } else {
          _hostCooldown--;
        }
        _emitHostSnapshot();
      });
    } else {
      final sock = _clientSockets[seat];
      if (sock != null) {
        _sendJson(sock, {
          'type': 'FALSE_SHOW',
          'seatIndex': seat,
          'cooldownSeconds': 3,
        });
      }
    }
  }

  /// Broadcasts an emoji/quick-chat bubble to all players including the host.
  void sendChat({
    required int senderId,
    required String emoji,
    required String text,
  }) {
    final cleanText = text.trim();
    final limitedText =
        cleanText.length > 30 ? cleanText.substring(0, 30) : cleanText;
    final senderName = _seatNames[senderId];

    final packet = {
      'type': 'CHAT_MSG',
      'senderId': senderId,
      'senderName': senderName,
      'emoji': emoji,
      'text': limitedText,
    };

    for (final socket in _clientSockets.values) {
      _sendJson(socket, packet);
    }

    _chatController.add(
      ParchiChatBubble(
        senderId: senderId,
        senderName: senderName,
        emoji: emoji,
        text: limitedText,
        expiresAt: DateTime.now().add(const Duration(seconds: 3)),
      ),
    );
  }

  void _scheduleBotTurn(int botSeat) {
    _botTurnTimer?.cancel();
    _botTurnTimer = Timer(Duration(milliseconds: 520 + _random.nextInt(320)), () {
      if (!_started || _winnerSeat != null || _currentTurn != botSeat) return;

      final botHand = _hands[botSeat];
      final passIdx = ParchiDeck.pickSmartBotPassIndex(botHand, _random);
      passCard(botSeat, passIdx);

      if (_hasFourMatching(botHand)) {
        _botShowTimer?.cancel();
        _botShowTimer = Timer(
          Duration(milliseconds: 800 + _random.nextInt(600)),
          () => claimShow(botSeat),
        );
      }
    });
  }

  static bool _hasFourMatching(List<ParchiCard> hand) {
    final counts = <String, int>{};
    for (final c in hand) {
      final next = (counts[c.character] ?? 0) + 1;
      counts[c.character] = next;
      if (next >= 4) return true;
    }
    return false;
  }

  static String _mostFrequentChar(List<ParchiCard> hand) {
    final counts = <String, int>{};
    for (final c in hand) {
      counts[c.character] = (counts[c.character] ?? 0) + 1;
    }
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  List<ParchiSeatSummary> _buildSeatSummaries() {
    return List.generate(4, (i) {
      return ParchiSeatSummary(
        seatIndex: i,
        name: _seatNames[i],
        isBot: _seatIsBot[i],
        cardCount: _hands[i].length,
        isConnected: i == 0 || _seatConnected[i],
      );
    });
  }

  void _broadcastLobbyState() {
    final summaries = _buildSeatSummaries();
    final payload = {
      'type': 'LOBBY_STATE',
      'seats': summaries.map((s) => s.toJson()).toList(),
      'started': _started,
    };
    for (final socket in _clientSockets.values) {
      _sendJson(socket, payload);
    }
    _emitHostSnapshot();
  }

  void _broadcastHandUpdates() {
    final summaries = _buildSeatSummaries();
    final seatsJson = summaries.map((s) => s.toJson()).toList();

    for (final entry in _clientSockets.entries) {
      final seat = entry.key;
      final socket = entry.value;
      // Strict privacy: send ONLY `seat`'s own cards!
      _sendJson(socket, {
        'type': 'HAND_UPDATE',
        'myCards': _hands[seat].map((c) => c.toJson()).toList(),
        'currentTurn': _currentTurn,
        'seats': seatsJson,
        'passes': _passes,
        'status': _statusText,
      });
    }
    _emitHostSnapshot();
  }

  void _emitHostSnapshot() {
    if (_stateController.isClosed) return;
    _stateController.add(
      ParchiMultiplayerSnapshot(
        mySeatIndex: 0,
        theme: theme,
        started: _started,
        myCards: List<ParchiCard>.from(_hands[0]),
        seats: _buildSeatSummaries(),
        currentTurn: _currentTurn,
        passes: _passes,
        statusText: _statusText,
        cooldownSeconds: _hostCooldown,
        winnerSeat: _winnerSeat,
        winnerName: _winnerName,
        winningCharacter: _winningChar,
        reveals: _reveals,
      ),
    );
  }

  void _sendJson(Socket socket, Map<String, dynamic> data) {
    try {
      socket.writeln(jsonEncode(data));
    } catch (_) {
      // Disconnect handler will clean up dropped sockets.
    }
  }

  Future<void> dispose() async {
    _botTurnTimer?.cancel();
    _botShowTimer?.cancel();
    _hostCooldownTimer?.cancel();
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

/// TCP Client controller for joining a Host's offline 16 Parchi Hotspot room.
class LocalParchiClient {
  Socket? _socket;
  StreamSubscription<String>? _sub;
  Timer? _cooldownTimer;

  int _mySeatIndex = 1;
  ParchiTheme _theme = ParchiTheme.ramayan;
  bool _started = false;
  List<ParchiCard> _myCards = const [];
  List<ParchiSeatSummary> _seats = const [];
  int _currentTurn = 0;
  int _passes = 0;
  String _statusText = 'Connected to room...';
  int _cooldownSeconds = 0;
  int? _winnerSeat;
  String? _winnerName;
  String? _winningChar;
  List<ParchiRevealHand> _reveals = const [];

  final _stateController =
      StreamController<ParchiMultiplayerSnapshot>.broadcast();
  final _chatController = StreamController<ParchiChatBubble>.broadcast();
  final _disconnectController = StreamController<void>.broadcast();

  Stream<ParchiMultiplayerSnapshot> get stateStream => _stateController.stream;
  Stream<ParchiChatBubble> get chatStream => _chatController.stream;
  Stream<void> get onDisconnect => _disconnectController.stream;

  Future<void> connect({
    required String hostIp,
    int port = LocalParchiHostServer.defaultPort,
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

  void _handleServerLine(String rawLine) {
    try {
      final msg = jsonDecode(rawLine) as Map<String, dynamic>;
      final type = msg['type'] as String?;

      switch (type) {
        case 'WELCOME':
          _mySeatIndex = (msg['seatIndex'] as num).toInt();
          final themeName = msg['theme'] as String?;
          _theme = ParchiTheme.values.firstWhere(
            (t) => t.name == themeName,
            orElse: () => ParchiTheme.ramayan,
          );
          _emitSnapshot();

        case 'LOBBY_STATE':
          _started = (msg['started'] as bool?) ?? false;
          _seats = (msg['seats'] as List<dynamic>)
              .map((e) => ParchiSeatSummary.fromJson(e as Map<String, dynamic>))
              .toList();
          _emitSnapshot();

        case 'HAND_UPDATE':
          _started = true;
          _winnerSeat = null;
          _winnerName = null;
          _winningChar = null;
          _reveals = const [];
          _myCards = (msg['myCards'] as List<dynamic>)
              .map((e) => ParchiCard.fromJson(e as Map<String, dynamic>))
              .toList();
          _currentTurn = (msg['currentTurn'] as num).toInt();
          _passes = (msg['passes'] as num).toInt();
          _statusText = (msg['status'] as String?) ?? '';
          _seats = (msg['seats'] as List<dynamic>)
              .map((e) => ParchiSeatSummary.fromJson(e as Map<String, dynamic>))
              .toList();
          _emitSnapshot();

        case 'FALSE_SHOW':
          _cooldownTimer?.cancel();
          _cooldownSeconds = (msg['cooldownSeconds'] as num?)?.toInt() ?? 3;
          _emitSnapshot();
          _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
            if (_cooldownSeconds <= 1) {
              _cooldownSeconds = 0;
              t.cancel();
            } else {
              _cooldownSeconds--;
            }
            _emitSnapshot();
          });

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

        case 'GAME_OVER':
          _winnerSeat = (msg['winnerSeat'] as num).toInt();
          _winnerName = msg['winnerName'] as String?;
          _winningChar = msg['winningChar'] as String?;
          _reveals = (msg['reveals'] as List<dynamic>)
              .map((e) => ParchiRevealHand.fromJson(e as Map<String, dynamic>))
              .toList();
          _emitSnapshot();
      }
    } catch (e) {
      debugPrint('Malformed packet from Host: $e');
    }
  }

  void passCard(int cardIndex) {
    _sendJson({'type': 'PASS_CARD', 'cardIndex': cardIndex});
  }

  void claimShow() {
    _sendJson({'type': 'CLAIM_SHOW'});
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
      ParchiMultiplayerSnapshot(
        mySeatIndex: _mySeatIndex,
        theme: _theme,
        started: _started,
        myCards: _myCards,
        seats: _seats,
        currentTurn: _currentTurn,
        passes: _passes,
        statusText: _statusText,
        cooldownSeconds: _cooldownSeconds,
        winnerSeat: _winnerSeat,
        winnerName: _winnerName,
        winningCharacter: _winningChar,
        reveals: _reveals,
      ),
    );
  }

  void _notifyDisconnect() {
    if (!_disconnectController.isClosed) {
      _disconnectController.add(null);
    }
  }

  Future<void> dispose() async {
    _cooldownTimer?.cancel();
    await _sub?.cancel();
    _socket?.destroy();
    _socket = null;
    await _stateController.close();
    await _chatController.close();
    await _disconnectController.close();
  }
}
