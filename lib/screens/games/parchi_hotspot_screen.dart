import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/local_parchi_server.dart';
import '../../core/theme/app_theme.dart';
import '../../models/parchi_models.dart';
import '../../widgets/game_exit_guard.dart';
import '../../widgets/parchi_card_widget.dart';

enum _HotspotView {
  entry,
  scanner,
  room,
}

/// Mode 3: Offline Wi-Fi / Hotspot 16 Parchi Multiplayer with QR Join & Live Reactions.
class ParchiHotspotScreen extends StatefulWidget {
  const ParchiHotspotScreen({
    super.key,
    required this.feedback,
    this.ads,
    this.theme = ParchiTheme.ramayan,
  });

  final FeedbackService feedback;
  final AdService? ads;
  final ParchiTheme theme;

  @override
  State<ParchiHotspotScreen> createState() => _ParchiHotspotScreenState();
}

class _ParchiHotspotScreenState extends State<ParchiHotspotScreen> {
  static const List<String> _emojis = ['😂', '🔥', '😱', '👀', '👏', '👑'];
  static const List<String> _quickPhrases = [
    'Jaldi pass kar!',
    'Meri ban gayi!',
    'Pakad lo!',
    'Bach gaya!',
  ];

  final TextEditingController _nameController =
      TextEditingController(text: 'Player');
  final TextEditingController _ipController =
      TextEditingController(text: '192.168.43.1');
  final TextEditingController _chatController = TextEditingController();

  _HotspotView _view = _HotspotView.entry;
  bool _isHost = false;
  bool _isConnecting = false;
  String? _hostIp;
  String? _errorMsg;

  LocalParchiHostServer? _hostServer;
  LocalParchiClient? _client;
  StreamSubscription<ParchiMultiplayerSnapshot>? _stateSub;
  StreamSubscription<ParchiChatBubble>? _chatSub;
  StreamSubscription<void>? _disconnectSub;

  ParchiMultiplayerSnapshot? _snapshot;
  final Map<int, ParchiChatBubble> _activeBubbles = {};
  final Map<int, Timer> _bubbleTimers = {};
  bool _handledScan = false;

  @override
  void dispose() {
    _nameController.dispose();
    _ipController.dispose();
    _chatController.dispose();
    _cleanupNetworking();
    super.dispose();
  }

  Future<void> _cleanupNetworking() async {
    for (final t in _bubbleTimers.values) {
      t.cancel();
    }
    _bubbleTimers.clear();
    await _stateSub?.cancel();
    await _chatSub?.cancel();
    await _disconnectSub?.cancel();
    _stateSub = null;
    _chatSub = null;
    _disconnectSub = null;
    await _hostServer?.dispose();
    _hostServer = null;
    await _client?.dispose();
    _client = null;
  }

  Future<void> _createHostRoom() async {
    await widget.feedback.tap();
    setState(() {
      _isConnecting = true;
      _errorMsg = null;
    });

    try {
      await _cleanupNetworking();
      final ip = await LocalParchiHostServer.detectLocalIp();
      final server = LocalParchiHostServer(
        theme: widget.theme,
        hostName: _nameController.text,
      );
      await server.start();

      _stateSub = server.stateStream.listen((snap) {
        if (mounted) setState(() => _snapshot = snap);
      });
      _chatSub = server.chatStream.listen(_showBubble);

      _hostServer = server;
      _isHost = true;
      _hostIp = ip;
      // Trigger initial snapshot after listener attaches
      setState(() {
        _isConnecting = false;
        _view = _HotspotView.room;
        _snapshot = ParchiMultiplayerSnapshot(
          mySeatIndex: 0,
          theme: widget.theme,
          started: false,
          myCards: const [],
          seats: [
            ParchiSeatSummary(
              seatIndex: 0,
              name: _nameController.text.trim().isEmpty
                  ? 'Host'
                  : _nameController.text.trim(),
              isBot: false,
              cardCount: 0,
              isConnected: true,
            ),
            const ParchiSeatSummary(
              seatIndex: 1,
              name: 'Open Seat',
              isBot: true,
              cardCount: 0,
              isConnected: false,
            ),
            const ParchiSeatSummary(
              seatIndex: 2,
              name: 'Open Seat',
              isBot: true,
              cardCount: 0,
              isConnected: false,
            ),
            const ParchiSeatSummary(
              seatIndex: 3,
              name: 'Open Seat',
              isBot: true,
              cardCount: 0,
              isConnected: false,
            ),
          ],
          currentTurn: 0,
          passes: 0,
          statusText: 'Waiting for friends to scan QR...',
        );
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _errorMsg = 'Could not start room server: $e';
        });
      }
    }
  }

  Future<void> _joinRoom(String rawAddress) async {
    await widget.feedback.tap();
    final parsed = _parseRoomAddress(rawAddress);
    if (parsed == null) {
      setState(() => _errorMsg = 'Invalid IP or QR format.');
      return;
    }

    setState(() {
      _isConnecting = true;
      _errorMsg = null;
    });

    try {
      await _cleanupNetworking();
      final client = LocalParchiClient();
      _stateSub = client.stateStream.listen((snap) {
        if (mounted) setState(() => _snapshot = snap);
      });
      _chatSub = client.chatStream.listen(_showBubble);
      _disconnectSub = client.onDisconnect.listen((_) {
        if (mounted) {
          setState(() {
            _view = _HotspotView.entry;
            _errorMsg = 'Disconnected from Host room.';
          });
        }
      });

      await client.connect(
        hostIp: parsed.$1,
        port: parsed.$2,
        playerName: _nameController.text,
      );

      _client = client;
      _isHost = false;
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _view = _HotspotView.room;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _view = _HotspotView.entry;
          _errorMsg =
              'Unable to reach ${parsed.$1}:${parsed.$2}. Check hotspot connection.';
        });
      }
    }
  }

  static (String, int)? _parseRoomAddress(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('mindage://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.host.isEmpty) return null;
      return (
        uri.host,
        uri.hasPort ? uri.port : LocalParchiHostServer.defaultPort,
      );
    }

    if (trimmed.contains(':')) {
      final parts = trimmed.split(':');
      final port = int.tryParse(parts.last);
      if (port != null && parts.first.isNotEmpty) {
        return (parts.first, port);
      }
    }
    return (trimmed, LocalParchiHostServer.defaultPort);
  }

  void _showBubble(ParchiChatBubble bubble) {
    if (!mounted) return;
    _bubbleTimers[bubble.senderId]?.cancel();
    setState(() => _activeBubbles[bubble.senderId] = bubble);
    _bubbleTimers[bubble.senderId] = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _activeBubbles.remove(bubble.senderId));
    });
  }

  void _sendReaction(String emoji, String text) {
    widget.feedback.selection();
    if (_isHost) {
      _hostServer?.sendChat(senderId: 0, emoji: emoji, text: text);
    } else {
      _client?.sendChat(emoji: emoji, text: text);
    }
  }

  void _passCard(int cardIndex) {
    widget.feedback.tap();
    if (_isHost) {
      _hostServer?.passCard(0, cardIndex);
    } else {
      _client?.passCard(cardIndex);
    }
  }

  void _claimShow() {
    widget.feedback.tap();
    if (_isHost) {
      _hostServer?.claimShow(0);
    } else {
      _client?.claimShow();
    }
  }

  bool _hasFourMatching(List<ParchiCard> hand) {
    final counts = <String, int>{};
    for (final c in hand) {
      final next = (counts[c.character] ?? 0) + 1;
      counts[c.character] = next;
      if (next >= 4) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return GameExitGuard(
      ads: widget.ads,
      shouldInterceptExit: () {
        if (_view == _HotspotView.scanner) {
          setState(() => _view = _HotspotView.entry);
          return false;
        }
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('16 PARCHI • HOTSPOT'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (_view == _HotspotView.scanner) {
                setState(() => _view = _HotspotView.entry);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: switch (_view) {
              _HotspotView.entry => _buildEntryScreen(),
              _HotspotView.scanner => _buildQrScanner(),
              _HotspotView.room => _buildRoomOrGame(),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEntryScreen() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR NICKNAME',
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    maxLength: 14,
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: AppColors.background,
                      hintText: 'Enter your name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isConnecting ? null : _createHostRoom,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.neonGold,
                        foregroundColor: AppColors.background,
                      ),
                      icon: const Icon(Icons.wifi_tethering_rounded),
                      label: Text(
                        _isConnecting
                            ? 'STARTING SERVER...'
                            : 'CREATE HOTSPOT ROOM (HOST)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'JOIN FRIEND ON HOTSPOT',
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neonCyan,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _isConnecting
                        ? null
                        : () {
                            _handledScan = false;
                            setState(() {
                              _errorMsg = null;
                              _view = _HotspotView.scanner;
                            });
                          },
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('SCAN QR TO JOIN'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ipController,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.background,
                            hintText: 'Host IP (e.g. 192.168.43.1)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _isConnecting
                            ? null
                            : () => _joinRoom(_ipController.text),
                        child: const Text('JOIN IP'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMsg!,
                textAlign: TextAlign.center,
                style: AppTypography.mono(
                  fontSize: 12,
                  color: AppColors.neonMagenta,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQrScanner() {
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: MobileScanner(
              onDetect: (BarcodeCapture capture) {
                if (_handledScan) return;
                for (final barcode in capture.barcodes) {
                  final raw = barcode.rawValue;
                  if (raw != null && raw.contains('mindage://')) {
                    _handledScan = true;
                    _joinRoom(raw);
                    break;
                  }
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Point camera at Host phone QR code (mindage://IP:4545)',
          style: AppTypography.display(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildRoomOrGame() {
    final snap = _snapshot;
    if (snap == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!snap.started) {
      return _buildLobbyWaitRoom(snap);
    }

    if (snap.winnerSeat != null) {
      return _buildWinnerScreen(snap);
    }

    return _buildLiveMultiplayerTable(snap);
  }

  Widget _buildLobbyWaitRoom(ParchiMultiplayerSnapshot snap) {
    final connectedCount = snap.seats.where((s) => s.isConnected).length;
    final port = _hostServer?.boundPort ?? LocalParchiHostServer.defaultPort;
    final qrPayload = 'mindage://${_hostIp ?? '192.168.43.1'}:$port';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isHost)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: AppColors.neonGold.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    'FRIENDS SCAN QR ON SAME HOTSPOT',
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neonGold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: QrImageView(
                      data: qrPayload,
                      size: 168,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    qrPayload,
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.neonCyan,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PLAYERS ($connectedCount/4 CONNECTED)',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                ...snap.seats.map((seat) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(
                          seat.isConnected
                              ? Icons.check_circle_rounded
                              : Icons.smart_toy_outlined,
                          size: 16,
                          color: seat.isConnected
                              ? AppColors.neonMint
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          seat.name,
                          style: AppTypography.display(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: seat.isConnected
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          seat.isConnected ? 'READY' : 'AI FILL',
                          style: AppTypography.mono(
                            fontSize: 10,
                            color: seat.isConnected
                                ? AppColors.neonMint
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_isHost)
            FilledButton.icon(
              onPressed: () {
                widget.feedback.tap();
                _hostServer?.startMatch();
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neonGold,
                foregroundColor: AppColors.background,
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                connectedCount < 4
                    ? 'START NOW (FILL WITH AI BOTS)'
                    : 'START 4-PLAYER MATCH',
              ),
            )
          else
            Text(
              'Connected as Seat ${snap.mySeatIndex + 1}! Waiting for Host to start...',
              textAlign: TextAlign.center,
              style: AppTypography.mono(
                fontSize: 12,
                color: AppColors.neonCyan,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLiveMultiplayerTable(ParchiMultiplayerSnapshot snap) {
    final mySeat = snap.mySeatIndex;
    final leftSeat = snap.seats[(mySeat + 1) % 4];
    final topSeat = snap.seats[(mySeat + 2) % 4];
    final rightSeat = snap.seats[(mySeat + 3) % 4];
    final isMyTurn = snap.currentTurn == mySeat;
    final canShow = _hasFourMatching(snap.myCards);

    return Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isMyTurn
                    ? AppColors.neonGold.withValues(alpha: 0.7)
                    : AppColors.border,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ParchiOpponentSeat(
                    name: topSeat.name,
                    cardCount: topSeat.cardCount,
                    isTurn: snap.currentTurn == topSeat.seatIndex,
                    isBot: topSeat.isBot,
                    accentColor: AppColors.neonViolet,
                    bubble: _activeBubbles[topSeat.seatIndex],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ParchiOpponentSeat(
                      name: leftSeat.name,
                      cardCount: leftSeat.cardCount,
                      isTurn: snap.currentTurn == leftSeat.seatIndex,
                      isBot: leftSeat.isBot,
                      accentColor: AppColors.neonCyan,
                      bubble: _activeBubbles[leftSeat.seatIndex],
                    ),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          snap.statusText,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.mono(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    ParchiOpponentSeat(
                      name: rightSeat.name,
                      cardCount: rightSeat.cardCount,
                      isTurn: snap.currentTurn == rightSeat.seatIndex,
                      isBot: rightSeat.isBot,
                      accentColor: AppColors.neonMint,
                      bubble: _activeBubbles[rightSeat.seatIndex],
                    ),
                  ],
                ),
                if (_activeBubbles[mySeat] != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.neonGold),
                    ),
                    child: Text(
                      'You: ${_activeBubbles[mySeat]!.emoji} ${_activeBubbles[mySeat]!.text}',
                      style: AppTypography.display(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Text(
                    isMyTurn
                        ? 'YOUR TURN • PASS TO ${leftSeat.name.toUpperCase()}'
                        : 'PASSES: ${snap.passes}',
                    style: AppTypography.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: isMyTurn ? AppColors.neonGold : AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 112,
          child: Row(
            children: [
              for (var i = 0; i < snap.myCards.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: ParchiCardView(
                    card: snap.myCards[i],
                    enabled: isMyTurn,
                    compact: true,
                    onPass: () => _passCard(i),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        ParchiShowButton(
          canWin: canShow,
          cooldownSeconds: snap.cooldownSeconds,
          onPressed: _claimShow,
        ),
        const SizedBox(height: 8),
        _ReactionBar(
          emojis: _emojis,
          quickPhrases: _quickPhrases,
          chatController: _chatController,
          onSendReaction: _sendReaction,
        ),
      ],
    );
  }

  Widget _buildWinnerScreen(ParchiMultiplayerSnapshot snap) {
    final iWon = snap.winnerSeat == snap.mySeatIndex;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: (iWon ? AppColors.neonGold : AppColors.neonCyan)
                .withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: iWon ? AppColors.neonGold : AppColors.neonCyan,
              width: 1.8,
            ),
          ),
          child: Column(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                size: 46,
                color: iWon ? AppColors.neonGold : AppColors.neonCyan,
              ),
              const SizedBox(height: 6),
              Text(
                '${snap.winnerName ?? 'Winner'} WON!',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: iWon ? AppColors.neonGold : AppColors.neonCyan,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '4 × ${snap.winningCharacter ?? ''} • ${snap.passes} passes',
                style: AppTypography.mono(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            itemCount: snap.reveals.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final rev = snap.reveals[idx];
              final isWin = rev.seatIndex == snap.winnerSeat;
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isWin ? AppColors.neonGold : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      rev.playerName,
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isWin
                            ? AppColors.neonGold
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        alignment: WrapAlignment.end,
                        children: rev.cards.map((c) {
                          final color = ParchiCard.colorFor(c.character);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              c.character,
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: color,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (_isHost)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                widget.feedback.tap();
                _hostServer?.startMatch();
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neonGold,
                foregroundColor: AppColors.background,
              ),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('REMATCH (SAME ROOM)'),
            ),
          ),
      ],
    );
  }
}

class _ReactionBar extends StatelessWidget {
  const _ReactionBar({
    required this.emojis,
    required this.quickPhrases,
    required this.chatController,
    required this.onSendReaction,
  });

  final List<String> emojis;
  final List<String> quickPhrases;
  final TextEditingController chatController;
  final void Function(String emoji, String text) onSendReaction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...emojis.map((e) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onSendReaction(e, ''),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(e, style: const TextStyle(fontSize: 18)),
                    ),
                  );
                }),
                const SizedBox(width: 6),
                ...quickPhrases.map((phrase) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AppColors.surfaceElevated,
                      side: const BorderSide(color: AppColors.border),
                      label: Text(
                        phrase,
                        style: AppTypography.display(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => onSendReaction('💬', phrase),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: chatController,
                  maxLength: 30,
                  style: AppTypography.display(fontSize: 12),
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    hintText: 'Quick message (max 30 chars)...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: () {
                  final text = chatController.text.trim();
                  if (text.isEmpty) return;
                  chatController.clear();
                  onSendReaction('⚡', text);
                },
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.neonCyan,
                  foregroundColor: AppColors.background,
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
