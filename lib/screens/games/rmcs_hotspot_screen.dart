import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/local_parchi_server.dart';
import '../../core/services/local_rmcs_server.dart';
import '../../core/theme/app_theme.dart';
import '../../models/parchi_models.dart';
import '../../models/rmcs_models.dart';
import '../../widgets/game_exit_guard.dart';
import '../../widgets/rmcs_scoreboard_sheet.dart';

enum _RmcsHotspotView {
  entry,
  scanner,
  room,
}

/// Mode 3: 4-Phone Wi-Fi / Hotspot Multiplayer for Raja-Mantri-Chor-Sipahi (port 4546).
class RmcsHotspotScreen extends StatefulWidget {
  const RmcsHotspotScreen({
    super.key,
    required this.feedback,
    this.ads,
    this.totalRounds = 5,
    this.defaultName = 'Deepak',
  });

  final FeedbackService feedback;
  final AdService? ads;
  final int? totalRounds;
  final String defaultName;

  @override
  State<RmcsHotspotScreen> createState() => _RmcsHotspotScreenState();
}

class _RmcsHotspotScreenState extends State<RmcsHotspotScreen> {
  static const List<String> _emojis = ['👑', '😂', '🕵️', '🔥', '😱', '👏'];
  static const List<String> _quickPhrases = [
    'Mera Mantri Kaun?',
    'Pakad Chor ko!',
    'Main Sipahi hoon!',
    'Loot liya!',
  ];

  late final TextEditingController _nameController;
  final TextEditingController _ipController =
      TextEditingController(text: '192.168.43.1');
  final TextEditingController _chatController = TextEditingController();

  _RmcsHotspotView _view = _RmcsHotspotView.entry;
  bool _isHost = false;
  bool _isConnecting = false;
  String? _hostIp;
  String? _errorMsg;
  bool _handledScan = false;

  LocalRmcsHostServer? _hostServer;
  LocalRmcsClient? _client;
  StreamSubscription<RmcsMultiplayerSnapshot>? _stateSub;
  StreamSubscription<ParchiChatBubble>? _chatSub;
  StreamSubscription<void>? _disconnectSub;

  RmcsMultiplayerSnapshot? _snapshot;
  final Map<int, ParchiChatBubble> _bubbles = {};
  final Map<int, Timer> _bubbleTimers = {};

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.defaultName);
  }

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
      final server = LocalRmcsHostServer(
        hostName: _nameController.text,
        totalRounds: widget.totalRounds,
      );
      await server.start();

      _stateSub = server.stateStream.listen((snap) {
        if (mounted) setState(() => _snapshot = snap);
      });
      _chatSub = server.chatStream.listen(_showBubble);

      _hostServer = server;
      _isHost = true;
      _hostIp = ip;

      if (mounted) {
        setState(() {
          _isConnecting = false;
          _view = _RmcsHotspotView.room;
          _snapshot = RmcsMultiplayerSnapshot(
            mySeatIndex: 0,
            phase: RmcsNetPhase.lobby,
            seats: [
              RmcsSeatInfo(
                seatIndex: 0,
                name: _nameController.text.trim().isEmpty
                    ? 'Host'
                    : _nameController.text.trim(),
                isBot: false,
                isConnected: true,
              ),
              const RmcsSeatInfo(
                seatIndex: 1,
                name: 'Open Seat',
                isBot: true,
                isConnected: false,
              ),
              const RmcsSeatInfo(
                seatIndex: 2,
                name: 'Open Seat',
                isBot: true,
                isConnected: false,
              ),
              const RmcsSeatInfo(
                seatIndex: 3,
                name: 'Open Seat',
                isBot: true,
                isConnected: false,
              ),
            ],
            totalRounds: widget.totalRounds,
            currentRound: 0,
            myRole: null,
            publicRoles: [null, null, null, null],
            history: const [],
            statusText: 'Waiting for friends to scan QR...',
          );
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _errorMsg = 'Could not host room: $e';
        });
      }
    }
  }

  Future<void> _joinRoom(String rawAddress) async {
    await widget.feedback.tap();
    final parsed = _parseAddress(rawAddress);
    if (parsed == null) {
      setState(() => _errorMsg = 'Invalid IP or QR code.');
      return;
    }

    setState(() {
      _isConnecting = true;
      _errorMsg = null;
    });

    try {
      await _cleanupNetworking();
      final client = LocalRmcsClient();
      _stateSub = client.stateStream.listen((snap) {
        if (mounted) setState(() => _snapshot = snap);
      });
      _chatSub = client.chatStream.listen(_showBubble);
      _disconnectSub = client.onDisconnect.listen((_) {
        if (mounted) {
          setState(() {
            _view = _RmcsHotspotView.entry;
            _errorMsg = 'Disconnected from Host.';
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
          _view = _RmcsHotspotView.room;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _view = _RmcsHotspotView.entry;
          _errorMsg = 'Unable to connect to ${parsed.$1}:${parsed.$2}.';
        });
      }
    }
  }

  static (String, int)? _parseAddress(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('mindage-rmcs://') || trimmed.startsWith('mindage://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.host.isEmpty) return null;
      return (
        uri.host,
        uri.hasPort ? uri.port : LocalRmcsHostServer.defaultPort,
      );
    }

    if (trimmed.contains(':')) {
      final parts = trimmed.split(':');
      final port = int.tryParse(parts.last);
      if (port != null && parts.first.isNotEmpty) {
        return (parts.first, port);
      }
    }
    return (trimmed, LocalRmcsHostServer.defaultPort);
  }

  void _showBubble(ParchiChatBubble bubble) {
    if (!mounted) return;
    _bubbleTimers[bubble.senderId]?.cancel();
    setState(() => _bubbles[bubble.senderId] = bubble);
    _bubbleTimers[bubble.senderId] = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _bubbles.remove(bubble.senderId));
    });
  }

  void _sendChat(String emoji, String text) {
    widget.feedback.selection();
    if (_isHost) {
      _hostServer?.sendChat(senderId: 0, emoji: emoji, text: text);
    } else {
      _client?.sendChat(emoji: emoji, text: text);
    }
  }

  void _submitGuess(int targetSeat) {
    widget.feedback.tap();
    if (_isHost) {
      _hostServer?.submitGuess(0, targetSeat);
    } else {
      _client?.submitGuess(targetSeat);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameExitGuard(
      ads: widget.ads,
      shouldInterceptExit: () {
        if (_view == _RmcsHotspotView.scanner) {
          setState(() => _view = _RmcsHotspotView.entry);
          return false;
        }
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('RMCS • HOTSPOT'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (_view == _RmcsHotspotView.scanner) {
                setState(() => _view = _RmcsHotspotView.entry);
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
              _RmcsHotspotView.entry => _buildEntry(),
              _RmcsHotspotView.scanner => _buildScanner(),
              _RmcsHotspotView.room => _buildRoom(),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEntry() {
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
                    'YOUR NAME',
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
                              _view = _RmcsHotspotView.scanner;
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

  Widget _buildScanner() {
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
                  if (raw != null && raw.contains('mindage-rmcs://')) {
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
          'Scan Host QR code (mindage-rmcs://IP:4546)',
          style: AppTypography.display(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildRoom() {
    final snap = _snapshot;
    if (snap == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snap.phase == RmcsNetPhase.lobby) {
      return _buildLobby(snap);
    }

    return _buildLiveGame(snap);
  }

  Widget _buildLobby(RmcsMultiplayerSnapshot snap) {
    final connectedCount = snap.seats.where((s) => s.isConnected).length;
    final port = _hostServer?.boundPort ?? LocalRmcsHostServer.defaultPort;
    final qrPayload = 'mindage-rmcs://${_hostIp ?? '192.168.43.1'}:$port';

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
                    'SCAN QR TO JOIN RMCS ROOM',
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
                      size: 164,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    qrPayload,
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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
                  'SEATS ($connectedCount/4 CONNECTED)',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                ...snap.seats.map((s) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(
                          s.isConnected
                              ? Icons.check_circle_rounded
                              : Icons.smart_toy_outlined,
                          size: 16,
                          color: s.isConnected
                              ? AppColors.neonMint
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.name,
                          style: AppTypography.display(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          s.isConnected ? 'READY' : 'AI BOT',
                          style: AppTypography.mono(
                            fontSize: 10,
                            color: s.isConnected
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
                    ? 'START NOW (FILL WITH BOTS)'
                    : 'START 4-PLAYER MATCH',
              ),
            )
          else
            Text(
              'Joined as Seat ${snap.mySeatIndex + 1}! Waiting for Host...',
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

  Widget _buildLiveGame(RmcsMultiplayerSnapshot snap) {
    final names = snap.seats.map((s) => s.name).toList();
    final totals = RmcsEngine.computeTotals(snap.history);
    final ranks = RmcsEngine.computeRanks(totals);
    final roundLabel = snap.totalRounds != null
        ? 'ROUND ${snap.currentRound} / ${snap.totalRounds}'
        : 'ROUND ${snap.currentRound} (ENDLESS)';

    final iAmMantri = snap.myRole == RmcsRole.mantri;
    final myRole = snap.myRole;
    final canMantriGuess =
        snap.phase == RmcsNetPhase.rajaMantriGuess && iAmMantri;

    return Column(
      children: [
        RmcsCompactScoreBar(
          playerNames: names,
          history: snap.history,
          roundLabel: roundLabel,
        ),
        const SizedBox(height: 8),
        if (myRole != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: myRole.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: myRole.color.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CustomPaint(painter: RmcsRoleIconPainter(role: myRole)),
                ),
                const SizedBox(width: 8),
                Text(
                  'YOUR ROLE: ${myRole.label} (${myRole.basePoints})',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: myRole.color,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(
          snap.statusText,
          textAlign: TextAlign.center,
          style: AppTypography.mono(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 4,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, seat) {
              final publicRole = snap.publicRoles[seat];
              final isMe = seat == snap.mySeatIndex;
              final visibleRole = publicRole ?? (isMe ? myRole : null);
              final isRevealed = visibleRole != null;
              final isTarget = canMantriGuess && publicRole == null;
              final bubble = _bubbles[seat];

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  RmcsParchiCard(
                    playerName: isMe ? '${names[seat]} (You)' : names[seat],
                    role: visibleRole ?? RmcsRole.chor,
                    isRevealed: isRevealed,
                    totalScore: totals[seat],
                    roundPoints: snap.lastRecord?.points[seat],
                    selectableTarget: isTarget,
                    isLeader: ranks[seat] == 1 && totals[seat] > 0,
                    isBot: snap.seats[seat].isBot,
                    badgeText: isRevealed && snap.lastRecord == null
                        ? (visibleRole == RmcsRole.raja
                            ? 'Mera Mantri Kaun?'
                            : visibleRole == RmcsRole.mantri
                                ? 'Main Mantri Hoon!'
                                : 'SECRET ROLE')
                        : null,
                    onTap: isTarget ? () => _submitGuess(seat) : null,
                  ),
                  if (bubble != null)
                    Positioned(
                      top: -10,
                      left: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.neonGold),
                        ),
                        child: Text(
                          '${bubble.emoji} ${bubble.text}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTypography.display(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        if (_isHost &&
            (snap.phase == RmcsNetPhase.roundResolved ||
                snap.phase == RmcsNetPhase.matchFinished))
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                widget.feedback.tap();
                if (snap.phase == RmcsNetPhase.matchFinished) {
                  _hostServer?.startMatch();
                } else {
                  _hostServer?.nextRound();
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neonGold,
                foregroundColor: AppColors.background,
              ),
              icon: Icon(
                snap.phase == RmcsNetPhase.matchFinished
                    ? Icons.replay_rounded
                    : Icons.arrow_forward_rounded,
              ),
              label: Text(
                snap.phase == RmcsNetPhase.matchFinished
                    ? 'REMATCH'
                    : 'NEXT ROUND',
              ),
            ),
          ),
        const SizedBox(height: 6),
        _RmcsReactionBar(
          emojis: _emojis,
          quickPhrases: _quickPhrases,
          controller: _chatController,
          onSend: _sendChat,
        ),
      ],
    );
  }
}

class _RmcsReactionBar extends StatelessWidget {
  const _RmcsReactionBar({
    required this.emojis,
    required this.quickPhrases,
    required this.controller,
    required this.onSend,
  });

  final List<String> emojis;
  final List<String> quickPhrases;
  final TextEditingController controller;
  final void Function(String emoji, String text) onSend;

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
                    onTap: () => onSend(e, ''),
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
                      onPressed: () => onSend('💬', phrase),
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
                  controller: controller,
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
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  controller.clear();
                  onSend('⚡', text);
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
