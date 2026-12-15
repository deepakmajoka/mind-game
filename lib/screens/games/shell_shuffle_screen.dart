import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _ShufflePhase { ready, revealing, shuffling, guessing, verifying }

class _RoundConfig {
  const _RoundConfig({
    required this.orbCount,
    required this.swapCount,
    required this.swapDurationMs,
  });

  final int orbCount;
  final int swapCount;
  final int swapDurationMs;
}

const List<_RoundConfig> _roundConfigs = [
  _RoundConfig(orbCount: 4, swapCount: 6, swapDurationMs: 460),
  _RoundConfig(orbCount: 4, swapCount: 8, swapDurationMs: 390),
  _RoundConfig(orbCount: 5, swapCount: 9, swapDurationMs: 340),
  _RoundConfig(orbCount: 5, swapCount: 11, swapDurationMs: 290),
  _RoundConfig(orbCount: 5, swapCount: 13, swapDurationMs: 245),
];

/// Game D: Shell Shuffle Visual Tracker — track 2 hidden golden stars across 5 rapid rounds.
class ShellShuffleScreen extends StatefulWidget {
  const ShellShuffleScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<ShellShuffleScreen> createState() => _ShellShuffleScreenState();
}

class _ShellShuffleScreenState extends State<ShellShuffleScreen>
    with SingleTickerProviderStateMixin {
  static const int _totalRounds = 5;
  static const int _maxLives = 3;

  final Random _rng = Random();
  late final AnimationController _swapController;

  _ShufflePhase _phase = _ShufflePhase.ready;
  int _round = 1;
  int _lives = _maxLives;
  int _score = 0;
  int _perfectRounds = 0;

  /// `slotOfOrb[orbId]` = current visual horizontal slot index `0..orbCount-1`.
  List<int> _slotOfOrb = [0, 1, 2, 3];
  Set<int> _starOrbIds = {0, 2};
  final Set<int> _selectedOrbIds = {};

  int? _swapOrbA;
  int? _swapOrbB;
  int _remainingSwaps = 0;
  int _lastHits = 0;

  Timer? _phaseTimer;

  _RoundConfig get _config =>
      _roundConfigs[(_round - 1).clamp(0, _roundConfigs.length - 1)];

  @override
  void initState() {
    super.initState();
    _swapController = AnimationController(vsync: this)
      ..addStatusListener(_onSwapStatus);
    _prepareRoundEntities(_roundConfigs[0]);
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _swapController.dispose();
    super.dispose();
  }

  void _prepareRoundEntities(_RoundConfig cfg) {
    final ids = List<int>.generate(cfg.orbCount, (i) => i);
    final starCandidates = List<int>.from(ids)..shuffle(_rng);
    _slotOfOrb = ids;
    _starOrbIds = starCandidates.take(2).toSet();
    _selectedOrbIds.clear();
    _swapOrbA = null;
    _swapOrbB = null;
    _remainingSwaps = cfg.swapCount;
  }

  void _startGame() {
    _phaseTimer?.cancel();
    widget.feedback.tap();
    setState(() {
      _round = 1;
      _lives = _maxLives;
      _score = 0;
      _perfectRounds = 0;
    });
    _beginRound();
  }

  void _beginRound() {
    _phaseTimer?.cancel();
    _swapController.stop();
    final cfg = _config;
    _prepareRoundEntities(cfg);

    setState(() {
      _phase = _ShufflePhase.revealing;
    });

    // Reveal the 2 golden stars for 1.5s before closing & shuffling.
    _phaseTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() {
        _phase = _ShufflePhase.shuffling;
      });
      _phaseTimer = Timer(const Duration(milliseconds: 240), () {
        if (!mounted || _phase != _ShufflePhase.shuffling) return;
        _triggerNextSwap();
      });
    });
  }

  void _triggerNextSwap() {
    if (!mounted || _phase != _ShufflePhase.shuffling) return;
    if (_remainingSwaps <= 0) {
      setState(() {
        _swapOrbA = null;
        _swapOrbB = null;
        _phase = _ShufflePhase.guessing;
      });
      return;
    }

    final count = _slotOfOrb.length;
    int orbA = _rng.nextInt(count);
    int orbB = _rng.nextInt(count);
    while (orbB == orbA) {
      orbB = _rng.nextInt(count);
    }

    _swapOrbA = orbA;
    _swapOrbB = orbB;
    _remainingSwaps--;
    widget.feedback.selection();

    _swapController
      ..duration = Duration(milliseconds: _config.swapDurationMs)
      ..forward(from: 0.0);
  }

  void _onSwapStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    if (_phase != _ShufflePhase.shuffling) return;

    if (_swapOrbA != null && _swapOrbB != null) {
      final a = _swapOrbA!;
      final b = _swapOrbB!;
      final tmp = _slotOfOrb[a];
      _slotOfOrb[a] = _slotOfOrb[b];
      _slotOfOrb[b] = tmp;
    }
    _swapOrbA = null;
    _swapOrbB = null;
    setState(() {});
    _triggerNextSwap();
  }

  void _handleOrbTap(int orbId) {
    if (_phase != _ShufflePhase.guessing) return;
    if (_selectedOrbIds.contains(orbId) || _selectedOrbIds.length >= 2) return;

    widget.feedback.tap();
    setState(() {
      _selectedOrbIds.add(orbId);
    });

    if (_selectedOrbIds.length == 2) {
      _verifyGuess();
    }
  }

  void _verifyGuess() {
    int hits = 0;
    for (final orbId in _selectedOrbIds) {
      if (_starOrbIds.contains(orbId)) {
        hits++;
      }
    }

    _score += hits;
    _lastHits = hits;
    if (hits == 2) {
      _perfectRounds++;
      widget.feedback.success();
    } else {
      _lives = (_lives - 1).clamp(0, _maxLives);
      widget.feedback.error();
    }

    setState(() {
      _phase = _ShufflePhase.verifying;
    });

    _phaseTimer?.cancel();
    _phaseTimer = Timer(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      if (_lives <= 0 || _round >= _totalRounds) {
        ResultScreen.completeAndNavigate(
          context: context,
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
          gameType: GameType.shellShuffle,
          score: _score.toDouble(),
          details: {
            'Stars Tracked': '$_score / ${_totalRounds * 2}',
            'Rounds Reached': '$_round / $_totalRounds',
            'Perfect Rounds': '$_perfectRounds',
            'Lives Left': '$_lives / $_maxLives',
          },
          replayBuilder: (_) => ShellShuffleScreen(
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
          ),
        );
      } else {
        setState(() => _round++);
        _beginRound();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.shellShuffle);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _phaseTimer?.cancel();
        _swapController.stop();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          'SHELL SHUFFLE',
          style: AppTypography.display(fontSize: 18, letterSpacing: 1.0),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < _maxLives; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      i < _lives
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                      color: i < _lives
                          ? AppColors.neonMagenta
                          : AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              _buildHeaderCard(accent),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border, width: 1.5),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return _buildShuffleStage(constraints, accent);
                    },
                  ),
                ),
              ),
              if (_phase == _ShufflePhase.ready) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    key: const ValueKey('shell_start_btn'),
                    onPressed: _startGame,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: AppColors.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      'START TRACKING',
                      style: AppTypography.display(
                        fontSize: 16,
                        color: AppColors.background,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildHeaderCard(Color accent) {
    final (String msg, Color msgColor) = switch (_phase) {
      _ShufflePhase.ready => (
          'Track 2 hidden golden stars across 5 faster rounds',
          AppColors.textSecondary,
        ),
      _ShufflePhase.revealing => (
          'MEMORIZE THE 2 STAR ORBS!',
          AppColors.neonGold,
        ),
      _ShufflePhase.shuffling => (
          'KEEP YOUR EYES LOCKED... ($_remainingSwaps SWAPS LEFT)',
          accent,
        ),
      _ShufflePhase.guessing => (
          'TAP 2 ORBS HIDING STARS (${_selectedOrbIds.length}/2)',
          AppColors.neonCyan,
        ),
      _ShufflePhase.verifying => _lastHits == 2
          ? ('BOTH STARS FOUND! +2 PTS', AppColors.neonMint)
          : ('FOUND $_lastHits/2 STARS • -1 LIFE', const Color(0xFFFF1E42)),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: msgColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              msg,
              style: AppTypography.mono(fontSize: 12, color: msgColor),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'R$_round/$_totalRounds • $_score PTS',
            style: AppTypography.mono(fontSize: 12.5, color: accent),
          ),
        ],
      ),
    );
  }

  Widget _buildShuffleStage(BoxConstraints constraints, Color accent) {
    final stageW = constraints.maxWidth;
    final stageH = constraints.maxHeight;
    final count = _slotOfOrb.length;

    final orbSize = min(68.0, (stageW - 32) / (count + 0.9));
    final slotSpacing = (stageW - 32 - orbSize) / max(1, count - 1);
    final baseY = (stageH - orbSize) * 0.52;
    final arcAmplitude = min(76.0, stageH * 0.24);
    final showStars =
        _phase == _ShufflePhase.revealing || _phase == _ShufflePhase.verifying;

    return AnimatedBuilder(
      animation: _swapController,
      builder: (context, _) {
        final t = Curves.easeInOutSine.transform(_swapController.value);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Subtle horizontal stage baseline guide.
            Positioned(
              left: 20,
              right: 20,
              top: baseY + orbSize * 0.5,
              child: Container(
                height: 1.5,
                color: AppColors.border.withValues(alpha: 0.6),
              ),
            ),
            for (int orbId = 0; orbId < count; orbId++)
              _buildOrbWidget(
                orbId: orbId,
                orbSize: orbSize,
                slotSpacing: slotSpacing,
                baseY: baseY,
                arcAmplitude: arcAmplitude,
                t: t,
                showStars: showStars,
                accent: accent,
              ),
          ],
        );
      },
    );
  }

  Widget _buildOrbWidget({
    required int orbId,
    required double orbSize,
    required double slotSpacing,
    required double baseY,
    required double arcAmplitude,
    required double t,
    required bool showStars,
    required Color accent,
  }) {
    final slotIdx = _slotOfOrb[orbId];
    double x = 16 + slotIdx * slotSpacing;
    double y = baseY;

    if (_phase == _ShufflePhase.shuffling &&
        (_swapOrbA == orbId || _swapOrbB == orbId) &&
        _swapOrbA != null &&
        _swapOrbB != null) {
      final otherOrb = _swapOrbA == orbId ? _swapOrbB! : _swapOrbA!;
      final targetX = 16 + _slotOfOrb[otherOrb] * slotSpacing;
      x = x + (targetX - x) * t;
      final dir = _swapOrbA == orbId ? -1.0 : 1.0;
      y = baseY + dir * arcAmplitude * sin(t * pi);
    }

    final hasStar = _starOrbIds.contains(orbId);
    final isSelected = _selectedOrbIds.contains(orbId);
    final isLifted = showStars && (hasStar || isSelected);

    final Color domeColor = _phase == _ShufflePhase.verifying
        ? (hasStar
            ? AppColors.neonGold
            : isSelected
                ? const Color(0xFFFF1E42)
                : accent)
        : (_phase == _ShufflePhase.revealing && hasStar)
            ? AppColors.neonGold
            : isSelected
                ? AppColors.neonCyan
                : accent;

    return Positioned(
      left: x,
      top: y - (isLifted ? 24 : 0),
      width: orbSize,
      height: orbSize + 24,
      child: Listener(
        key: ValueKey('shuffle_orb_$orbId'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: _phase == _ShufflePhase.guessing
            ? (_) => _handleOrbTap(orbId)
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: orbSize,
              height: orbSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.28, -0.32),
                  colors: [
                    domeColor.withValues(alpha: 0.92),
                    AppColors.surfaceElevated,
                  ],
                ),
                border: Border.all(
                  color: isSelected || (showStars && hasStar)
                      ? Colors.white.withValues(alpha: 0.95)
                      : domeColor.withValues(alpha: 0.7),
                  width: isSelected || (showStars && hasStar) ? 2.6 : 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: domeColor.withValues(alpha: isLifted ? 0.55 : 0.25),
                    blurRadius: isLifted ? 18 : 10,
                  ),
                ],
              ),
              child: Center(
                child: showStars && hasStar
                    ? const Icon(
                        Icons.star_rounded,
                        size: 32,
                        color: AppColors.background,
                      )
                    : (_phase == _ShufflePhase.verifying && isSelected && !hasStar)
                        ? const Icon(
                            Icons.close_rounded,
                            size: 28,
                            color: Colors.white,
                          )
                        : Container(
                            width: orbSize * 0.28,
                            height: orbSize * 0.28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
              ),
            ),
            if (isLifted && showStars && hasStar)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'STAR',
                  style: AppTypography.mono(
                    fontSize: 10,
                    color: AppColors.neonGold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
