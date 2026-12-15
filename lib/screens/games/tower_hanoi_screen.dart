import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

const List<Color> _ringColors = [
  AppColors.neonCyan,
  AppColors.neonMint,
  AppColors.neonGold,
  AppColors.neonOrange,
  AppColors.neonMagenta,
  AppColors.neonViolet,
  AppColors.neonLime,
];

/// Tower of Hanoi — Progressive Multi-Ring Levels (Lv1: 3 rings → Lv5: 7 rings).
class TowerHanoiScreen extends StatefulWidget {
  const TowerHanoiScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<TowerHanoiScreen> createState() => _TowerHanoiScreenState();
}

class _TowerHanoiScreenState extends State<TowerHanoiScreen>
    with SingleTickerProviderStateMixin {
  static const int _minRings = 3;
  static const int _maxRings = 7;

  final Stopwatch _stopwatch = Stopwatch();
  late final AnimationController _pulseController;

  Timer? _clockTimer;
  Timer? _errorTimer;
  Timer? _advanceTimer;
  Timer? _finishTimer;

  int _ringCount = _minRings; // 3..7 (Level 1..5)
  int _levelsCleared = 0;
  int _highestRingsCleared = 0;
  late List<List<int>> _pegs; // Ring index: 1 (smallest) .. _ringCount (largest)
  int? _liftedPeg;
  int? _errorPeg;
  int _moves = 0;
  int _totalMoves = 0;
  bool _levelTransitioning = false;
  String? _celebrationMessage;
  bool _solvedAll = false;
  bool _adShownForRun = false;

  int get _level => _ringCount - _minRings + 1;
  int get _optimalMoves => (1 << _ringCount) - 1;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _resetRun(startRings: _minRings);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _clockTimer?.cancel();
    _errorTimer?.cancel();
    _advanceTimer?.cancel();
    _finishTimer?.cancel();
    _stopwatch.stop();
  }

  void _setLiftedPeg(int? pegIndex) {
    _liftedPeg = pegIndex;
    if (pegIndex != null) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  void _resetRun({required int startRings}) {
    _stopTimers();
    _stopwatch.reset();

    setState(() {
      _ringCount = startRings.clamp(_minRings, _maxRings);
      _levelsCleared = 0;
      _highestRingsCleared = 0;
      _moves = 0;
      _totalMoves = 0;
      _levelTransitioning = false;
      _celebrationMessage = null;
      _solvedAll = false;
      _adShownForRun = false;
      _errorPeg = null;
      _setLiftedPeg(null);
      _pegs = [
        List<int>.generate(_ringCount, (i) => _ringCount - i),
        <int>[],
        <int>[],
      ];
    });
  }

  void _advanceToNextLevel() {
    final nextRings = (_ringCount + 1).clamp(_minRings, _maxRings);
    setState(() {
      _ringCount = nextRings;
      _moves = 0;
      _levelTransitioning = false;
      _celebrationMessage = null;
      _errorPeg = null;
      _setLiftedPeg(null);
      _pegs = [
        List<int>.generate(_ringCount, (i) => _ringCount - i),
        <int>[],
        <int>[],
      ];
    });
  }

  void _ensureClockStarted() {
    if (_stopwatch.isRunning) return;
    _stopwatch.start();
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _solvedAll) return;
      setState(() {});
    });
  }

  void _onPegTap(int pegIndex) {
    if (_solvedAll || _levelTransitioning) return;

    if (_liftedPeg == null) {
      if (_pegs[pegIndex].isEmpty) return;
      widget.feedback.selection();
      setState(() => _setLiftedPeg(pegIndex));
      return;
    }

    final sourcePeg = _liftedPeg!;
    if (sourcePeg == pegIndex) {
      widget.feedback.selection();
      setState(() => _setLiftedPeg(null));
      return;
    }

    final movingRing = _pegs[sourcePeg].last;
    final destStack = _pegs[pegIndex];
    if (destStack.isNotEmpty && movingRing > destStack.last) {
      // Strict Hanoi rule violation: larger ring cannot go onto smaller ring.
      widget.feedback.error();
      _errorTimer?.cancel();
      setState(() => _errorPeg = pegIndex);
      _errorTimer = Timer(const Duration(milliseconds: 380), () {
        if (mounted) setState(() => _errorPeg = null);
      });
      return;
    }

    _ensureClockStarted();
    widget.feedback.tap();
    setState(() {
      _pegs[sourcePeg].removeLast();
      _pegs[pegIndex].add(movingRing);
      _setLiftedPeg(null);
      _moves++;
      _totalMoves++;
    });

    if (_pegs[2].length == _ringCount) {
      final clearedLevel = _level;
      _levelsCleared++;
      _highestRingsCleared = math.max(_highestRingsCleared, _ringCount);
      widget.feedback.success();

      if (_ringCount < _maxRings) {
        setState(() {
          _levelTransitioning = true;
          _celebrationMessage =
              'LEVEL $clearedLevel CLEARED! +1 Level (${_ringCount + 1} Rings Next)';
        });
        _advanceTimer?.cancel();
        _advanceTimer = Timer(const Duration(milliseconds: 1150), () {
          if (!mounted || _solvedAll) return;
          _advanceToNextLevel();
        });
      } else {
        setState(() {
          _solvedAll = true;
          _celebrationMessage = 'ALL 5 LEVELS CONQUERED!';
        });
        _finishTimer = Timer(const Duration(milliseconds: 650), _finishAndClaim);
      }
    }
  }

  void _finishAndClaim() {
    if (_adShownForRun) return;
    _adShownForRun = true;
    _stopTimers();

    final elapsedSeconds =
        (_stopwatch.elapsedMilliseconds / 1000.0).clamp(0.1, 9999.0);
    ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.towerHanoi,
      score: elapsedSeconds,
      details: {
        'Levels Cleared': '$_levelsCleared / 5',
        'Highest Rings': '$_highestRingsCleared Rings',
        'Total Moves': '$_totalMoves',
        'Total Time': '${elapsedSeconds.toStringAsFixed(1)} s',
      },
      replayBuilder: (_) => TowerHanoiScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  bool _isValidTargetPeg(int pegIndex) {
    if (_liftedPeg == null || _liftedPeg == pegIndex) return false;
    final liftedRing = _pegs[_liftedPeg!].last;
    final dest = _pegs[pegIndex];
    return dest.isEmpty || liftedRing < dest.last;
  }

  void _showRulesSheet() {
    widget.feedback.tap();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.help_outline_rounded, color: AppColors.neonCyan),
                const SizedBox(width: 8),
                Text(
                  'TOWER OF HANOI RULES',
                  style: AppTypography.display(fontSize: 18),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '1. Move the entire stack from START to GOAL.\n'
              '2. Tap a peg to lift its top ring, then tap a glowing green peg to place it.\n'
              '3. Never place a larger ring on top of a smaller ring.',
              style: AppTypography.display(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _RuleDiagramCard(
                    title: 'ALLOWED',
                    color: AppColors.neonMint,
                    topSize: 1,
                    bottomSize: 3,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RuleDiagramCard(
                    title: 'FORBIDDEN',
                    color: AppColors.neonMagenta,
                    topSize: 3,
                    bottomSize: 1,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.towerHanoi);
    final elapsedStr = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);

    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('TOWER OF HANOI'),
          actions: [
            IconButton(
              key: const ValueKey('hanoi_help_btn'),
              tooltip: 'How to Play',
              onPressed: _showRulesSheet,
              icon: const Icon(Icons.help_outline_rounded),
            ),
            IconButton(
              tooltip: 'Restart Progression',
              onPressed: () {
                widget.feedback.tap();
                _resetRun(startRings: _minRings);
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
            Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
              ),
              child: Text(
                '${elapsedStr}s',
                style: AppTypography.mono(fontSize: 13, color: accent),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
            child: Column(
              children: [
                // Progressive Level Badge + Total Moves HUD
                Row(
                  children: [
                    Container(
                      key: const ValueKey('hanoi_level_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: accent.withValues(alpha: 0.65)),
                      ),
                      child: Text(
                        'LEVEL $_level ($_ringCount RINGS)',
                        style: AppTypography.mono(fontSize: 11.5, color: accent),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'MOVES $_moves / $_optimalMoves MIN • TOT $_totalMoves',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        color: _moves <= _optimalMoves
                            ? AppColors.neonMint
                            : AppColors.neonGold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Quick jump ring-selector pills (3, 4, 5, 6)
                Row(
                  children: [
                    Text(
                      'JUMP:',
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    for (final count in [3, 4, 5, 6]) ...[
                      if (count > 3) const SizedBox(width: 6),
                      GestureDetector(
                        key: ValueKey('hanoi_rings_$count'),
                        onTap: () {
                          if (_ringCount != count || _moves > 0) {
                            widget.feedback.selection();
                            _resetRun(startRings: count);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _ringCount == count
                                ? accent.withValues(alpha: 0.2)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _ringCount == count ? accent : AppColors.border,
                            ),
                          ),
                          child: Text(
                            '$count Rings',
                            style: AppTypography.mono(
                              fontSize: 11,
                              color: _ringCount == count
                                  ? accent
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                // Top rule hint / level-cleared celebration pill above the pegs
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _celebrationMessage != null
                        ? AppColors.neonMint.withValues(alpha: 0.14)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _errorPeg != null
                          ? AppColors.neonMagenta
                          : _celebrationMessage != null
                              ? AppColors.neonMint
                              : AppColors.neonGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    _celebrationMessage ??
                        (_errorPeg != null
                            ? 'INVALID! BIGGER RING CANNOT REST ON SMALLER RING'
                            : 'Move all rings to GOAL • Never place a bigger ring on a smaller one'),
                    textAlign: TextAlign.center,
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: _errorPeg != null
                          ? AppColors.neonMagenta
                          : _celebrationMessage != null
                              ? AppColors.neonMint
                              : AppColors.neonGold,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Row(
                    children: [
                      for (int p = 0; p < 3; p++) ...[
                        if (p > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _PegColumn(
                            key: ValueKey('hanoi_peg_$p'),
                            label: p == 0
                                ? 'START'
                                : p == 1
                                    ? 'HELPER'
                                    : 'GOAL',
                            rings: _pegs[p],
                            maxRingCount: _ringCount,
                            isLifted: _liftedPeg == p,
                            isValidTarget: _isValidTargetPeg(p),
                            isError: _errorPeg == p,
                            isGoal: p == 2,
                            pulseAnimation: _pulseController,
                            onTap: () => _onPegTap(p),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_levelsCleared >= 1 && !_solvedAll && !_levelTransitioning) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      key: const ValueKey('hanoi_finish_btn'),
                      onPressed: () {
                        widget.feedback.tap();
                        _finishAndClaim();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.neonGold,
                        side: const BorderSide(color: AppColors.neonGold),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.emoji_events_rounded, size: 18),
                      label: Text(
                        'FINISH & CLAIM SCORE ($_levelsCleared LVL)',
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: AppColors.neonGold,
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
}

class _PegColumn extends StatelessWidget {
  const _PegColumn({
    super.key,
    required this.label,
    required this.rings,
    required this.maxRingCount,
    required this.isLifted,
    required this.isValidTarget,
    required this.isError,
    required this.isGoal,
    required this.pulseAnimation,
    required this.onTap,
  });

  final String label;
  final List<int> rings;
  final int maxRingCount;
  final bool isLifted;
  final bool isValidTarget;
  final bool isError;
  final bool isGoal;
  final Animation<double> pulseAnimation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = isError
        ? AppColors.neonMagenta
        : isValidTarget
            ? AppColors.neonMint
            : isLifted
                ? AppColors.neonCyan
                : isGoal
                    ? AppColors.neonGold.withValues(alpha: 0.45)
                    : AppColors.border;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        decoration: BoxDecoration(
          color: isValidTarget
              ? AppColors.neonMint.withValues(alpha: 0.08)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: isLifted || isError || isValidTarget ? 2.2 : 1.4,
          ),
          boxShadow: [
            if (isValidTarget)
              BoxShadow(
                color: AppColors.neonMint.withValues(alpha: 0.2),
                blurRadius: 12,
              ),
          ],
        ),
        child: Column(
          children: [
            // Pulsing lifted ring hover slot
            SizedBox(
              height: 32,
              child: isLifted && rings.isNotEmpty
                  ? AnimatedBuilder(
                      animation: pulseAnimation,
                      builder: (context, child) {
                        final dy = -4.0 * pulseAnimation.value;
                        final scale = 1.0 + 0.05 * pulseAnimation.value;
                        return Transform.translate(
                          offset: Offset(0, dy),
                          child: Transform.scale(scale: scale, child: child),
                        );
                      },
                      child: Center(
                        child: _RingBar(
                          ringSize: rings.last,
                          maxRingCount: maxRingCount,
                          lifted: true,
                        ),
                      ),
                    )
                  : isValidTarget
                      ? Center(
                          child: Text(
                            'VALID',
                            style: AppTypography.mono(
                              fontSize: 10.5,
                              color: AppColors.neonMint,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      // Vertical peg rod
                      Positioned(
                        top: 4,
                        bottom: 10,
                        child: Container(
                          width: 8,
                          decoration: BoxDecoration(
                            color: isValidTarget
                                ? AppColors.neonMint.withValues(alpha: 0.65)
                                : isGoal
                                    ? AppColors.neonGold.withValues(alpha: 0.45)
                                    : AppColors.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      // Base pedestal
                      Positioned(
                        left: 4,
                        right: 4,
                        bottom: 0,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: borderColor.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                      ),
                      // Stacked rings resting on the base
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 12,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = rings.length - 1; i >= 0; i--) ...[
                              if (!(isLifted && i == rings.length - 1))
                                Padding(
                                  padding: const EdgeInsets.only(top: 5),
                                  child: _RingBar(
                                    ringSize: rings[i],
                                    maxRingCount: maxRingCount,
                                    lifted: false,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isGoal
                    ? AppColors.neonGold.withValues(alpha: 0.14)
                    : AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isValidTarget
                      ? AppColors.neonMint
                      : isGoal
                          ? AppColors.neonGold.withValues(alpha: 0.6)
                          : AppColors.border,
                ),
              ),
              child: Text(
                label,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: isValidTarget
                      ? AppColors.neonMint
                      : isGoal
                          ? AppColors.neonGold
                          : AppColors.textSecondary,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleDiagramCard extends StatelessWidget {
  const _RuleDiagramCard({
    required this.title,
    required this.color,
    required this.topSize,
    required this.bottomSize,
  });

  final String title;
  final Color color;
  final int topSize;
  final int bottomSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Column(
        children: [
          Text(title, style: AppTypography.mono(fontSize: 12, color: color)),
          const SizedBox(height: 10),
          _RingBar(ringSize: topSize, maxRingCount: 3, lifted: false),
          const SizedBox(height: 5),
          _RingBar(ringSize: bottomSize, maxRingCount: 3, lifted: false),
        ],
      ),
    );
  }
}

class _RingBar extends StatelessWidget {
  const _RingBar({
    required this.ringSize,
    required this.maxRingCount,
    required this.lifted,
  });

  final int ringSize; // 1 = smallest, maxRingCount = largest
  final int maxRingCount;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final color = _ringColors[(ringSize - 1) % _ringColors.length];
    final widthFrac = 0.28 + ((ringSize - 1) / math.max(1, maxRingCount)) * 0.68;
    final barHeight = maxRingCount >= 7
        ? 16.0
        : maxRingCount >= 6
            ? 18.0
            : 21.0;

    return FractionallySizedBox(
      widthFactor: widthFrac.clamp(0.28, 0.96),
      child: Container(
        height: barHeight,
        decoration: BoxDecoration(
          color: color.withValues(alpha: lifted ? 0.95 : 0.85),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: lifted ? 0.9 : 0.45),
            width: lifted ? 1.8 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: lifted ? 0.55 : 0.24),
              blurRadius: lifted ? 12 : 6,
            ),
          ],
        ),
        child: Center(
          child: Text(
            '$ringSize',
            style: AppTypography.mono(
              fontSize: maxRingCount >= 7 ? 10 : 11,
              color: AppColors.background,
            ),
          ),
        ),
      ),
    );
  }
}
