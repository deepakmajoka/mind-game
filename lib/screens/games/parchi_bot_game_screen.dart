import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../models/parchi_models.dart';
import '../../widgets/game_exit_guard.dart';
import '../../widgets/parchi_card_widget.dart';
import '../result_screen.dart';

/// Mode 1: Solo 16 Parchi vs 3 Smart AI Bots on a 4-seat square table.
class ParchiBotGameScreen extends StatefulWidget {
  const ParchiBotGameScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
    this.theme = ParchiTheme.ramayan,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;
  final ParchiTheme theme;

  @override
  State<ParchiBotGameScreen> createState() => _ParchiBotGameScreenState();
}

class _ParchiBotGameScreenState extends State<ParchiBotGameScreen> {
  static const List<String> _seatNames = [
    'You',
    'Bot West',
    'Bot North',
    'Bot East',
  ];

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _clockTimer;
  Timer? _botTurnTimer;
  Timer? _botShowTimer;
  Timer? _cooldownTimer;

  late List<List<ParchiCard>> _hands;
  int _currentTurn = 0; // 0 = Human, 1..3 = Bots
  int _passesMade = 0;
  int _cooldownSeconds = 0;
  double _elapsedSeconds = 0.0;
  String _statusLine = 'Your turn! Tap or swipe up 1 parchi to pass clockwise.';

  int? _botWinnerSeat;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _startNewRound();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _botTurnTimer?.cancel();
    _botShowTimer?.cancel();
    _cooldownTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startNewRound() {
    _clockTimer?.cancel();
    _botTurnTimer?.cancel();
    _botShowTimer?.cancel();
    _cooldownTimer?.cancel();

    _hands = ParchiDeck.dealHands(widget.theme, random: _random);
    _currentTurn = 0;
    _passesMade = 0;
    _cooldownSeconds = 0;
    _elapsedSeconds = 0.0;
    _botWinnerSeat = null;
    _finishing = false;
    _statusLine = 'Your turn! Tap or swipe up 1 parchi to pass clockwise.';

    _stopwatch
      ..reset()
      ..start();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _botWinnerSeat != null || _finishing) return;
      setState(() {
        _elapsedSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
      });
    });

    setState(() {});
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

  void _passHumanCard(int cardIndex) {
    if (_currentTurn != 0 || _botWinnerSeat != null || _finishing) return;
    if (cardIndex < 0 || cardIndex >= _hands[0].length) return;

    widget.feedback.tap();
    final passed = _hands[0].removeAt(cardIndex);
    _hands[1].add(passed);
    _passesMade++;

    setState(() {
      _currentTurn = 1;
      _statusLine = 'Passed ${passed.character} to Bot West...';
    });

    _scheduleBotTurn(1);
  }

  void _scheduleBotTurn(int seat) {
    _botTurnTimer?.cancel();
    _botTurnTimer = Timer(Duration(milliseconds: 520 + _random.nextInt(280)), () {
      if (!mounted || _botWinnerSeat != null || _finishing) return;

      final botHand = _hands[seat];
      final passIdx = ParchiDeck.pickSmartBotPassIndex(botHand, _random);
      final passed = botHand.removeAt(passIdx);
      final nextSeat = (seat + 1) % 4;
      _hands[nextSeat].add(passed);
      _passesMade++;

      // Check if this bot now holds 4 of a kind after discarding.
      if (_hasFourMatching(botHand)) {
        _scheduleBotShowClaim(seat);
      }

      if (nextSeat == 0) {
        widget.feedback.selection();
        setState(() {
          _currentTurn = 0;
          _statusLine = _hasFourMatching(_hands[0])
              ? 'You have 4 matching parchis! Tap SHOW! now!'
              : 'Your turn! Pass 1 unwanted parchi to Bot West.';
        });
      } else {
        setState(() {
          _currentTurn = nextSeat;
          _statusLine = '${_seatNames[seat]} passed a parchi clockwise...';
        });
        _scheduleBotTurn(nextSeat);
      }
    });
  }

  void _scheduleBotShowClaim(int botSeat) {
    _botShowTimer?.cancel();
    final delayMs = 800 + _random.nextInt(600); // 0.8s - 1.4s realistic reflex
    _botShowTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted || _botWinnerSeat != null || _finishing) return;
      if (!_hasFourMatching(_hands[botSeat])) return;

      _stopwatch.stop();
      _clockTimer?.cancel();
      _botTurnTimer?.cancel();
      widget.feedback.error();
      setState(() {
        _botWinnerSeat = botSeat;
        _statusLine = '${_seatNames[botSeat]} tapped SHOW! first!';
      });
    });
  }

  void _onHumanShowPressed() {
    if (_botWinnerSeat != null || _finishing || _cooldownSeconds > 0) return;

    if (_hasFourMatching(_hands[0])) {
      _completeHumanWin();
    } else {
      widget.feedback.error();
      _cooldownTimer?.cancel();
      setState(() {
        _cooldownSeconds = 3;
        _statusLine = 'False Show! 3s cooldown penalty.';
      });
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _cooldownSeconds--;
          if (_cooldownSeconds <= 0) {
            timer.cancel();
            _statusLine = _currentTurn == 0
                ? 'Your turn! Pass 1 unwanted parchi.'
                : 'Waiting for ${_seatNames[_currentTurn]}...';
          }
        });
      });
    }
  }

  Future<void> _completeHumanWin() async {
    _finishing = true;
    _stopwatch.stop();
    _clockTimer?.cancel();
    _botTurnTimer?.cancel();
    _botShowTimer?.cancel();
    _cooldownTimer?.cancel();

    final totalSeconds = math.max(0.5, _stopwatch.elapsedMilliseconds / 1000.0);

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.parchiGame,
      score: totalSeconds,
      details: {
        'Theme': widget.theme.label,
        'Time': '${totalSeconds.toStringAsFixed(1)} s',
        'Passes': '$_passesMade',
        'Mode': 'Vs 3 Smart Bots',
      },
      replayBuilder: (_) => ParchiBotGameScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        theme: widget.theme,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canHumanShow = _hasFourMatching(_hands[0]);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _clockTimer?.cancel();
        _botTurnTimer?.cancel();
        _botShowTimer?.cancel();
        _cooldownTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('16 PARCHI • VS BOTS'),
        actions: [
          IconButton(
            tooltip: 'Restart Deal',
            onPressed: () {
              widget.feedback.tap();
              _startNewRound();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: Column(
            children: [
              _TopInfoStrip(
                themeLabel: widget.theme.label,
                elapsedSeconds: _elapsedSeconds,
                passes: _passesMade,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Stack(
                  children: [
                    _buildFourSeatTable(),
                    if (_botWinnerSeat != null) _buildBotWinOverlay(),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _statusLine,
                textAlign: TextAlign.center,
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: canHumanShow
                      ? AppColors.neonGold
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 122,
                child: Row(
                  children: [
                    for (var i = 0; i < _hands[0].length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: ParchiCardView(
                          card: _hands[0][i],
                          enabled: _currentTurn == 0 && _botWinnerSeat == null,
                          compact: _hands[0].length >= 5,
                          onPass: () => _passHumanCard(i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ParchiShowButton(
                canWin: canHumanShow,
                cooldownSeconds: _cooldownSeconds,
                onPressed: _onHumanShowPressed,
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildFourSeatTable() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.neonGold.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ParchiOpponentSeat(
            name: _seatNames[2],
            cardCount: _hands[2].length,
            isTurn: _currentTurn == 2,
            isBot: true,
            accentColor: AppColors.neonViolet,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ParchiOpponentSeat(
                name: _seatNames[1],
                cardCount: _hands[1].length,
                isTurn: _currentTurn == 1,
                isBot: true,
                accentColor: AppColors.neonCyan,
              ),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.rotate_right_rounded,
                      color: AppColors.neonGold,
                      size: 24,
                    ),
                    Text(
                      'PASS',
                      style: AppTypography.mono(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              ParchiOpponentSeat(
                name: _seatNames[3],
                cardCount: _hands[3].length,
                isTurn: _currentTurn == 3,
                isBot: true,
                accentColor: AppColors.neonMint,
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: _currentTurn == 0
                  ? AppColors.neonGold.withValues(alpha: 0.16)
                  : AppColors.background,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: _currentTurn == 0
                    ? AppColors.neonGold
                    : AppColors.border,
              ),
            ),
            child: Text(
              _currentTurn == 0 ? 'YOUR SEAT • PASS CLOCKWISE' : 'WAITING...',
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _currentTurn == 0
                    ? AppColors.neonGold
                    : AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBotWinOverlay() {
    final winnerName = _seatNames[_botWinnerSeat!];
    final winningChar = _hands[_botWinnerSeat!].first.character;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.neonMagenta, width: 2),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.smart_toy_rounded,
            size: 46,
            color: AppColors.neonMagenta,
          ),
          const SizedBox(height: 8),
          Text(
            '$winnerName CLAIMED SHOW!',
            style: AppTypography.display(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.neonMagenta,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Collected 4 × $winningChar in ${_elapsedSeconds.toStringAsFixed(1)}s',
            style: AppTypography.mono(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              widget.feedback.tap();
              _startNewRound();
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neonGold,
              foregroundColor: AppColors.background,
            ),
            icon: const Icon(Icons.replay_rounded),
            label: const Text('PLAY AGAIN'),
          ),
        ],
      ),
    );
  }
}

class _TopInfoStrip extends StatelessWidget {
  const _TopInfoStrip({
    required this.themeLabel,
    required this.elapsedSeconds,
    required this.passes,
  });

  final String themeLabel;
  final double elapsedSeconds;
  final int passes;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            themeLabel.toUpperCase(),
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.neonGold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${elapsedSeconds.toStringAsFixed(1)}s',
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neonCyan,
                  ),
                ),
                Text(
                  'PASSES $passes',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
