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

enum _PatternPhase {
  preview,
  recall,
  levelComplete,
  gameOver,
}

/// Progressive spatial matrix recall challenge with 3 lives.
class PatternMemoryScreen extends StatefulWidget {
  const PatternMemoryScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<PatternMemoryScreen> createState() => _PatternMemoryScreenState();
}

class _PatternMemoryScreenState extends State<PatternMemoryScreen>
    with SingleTickerProviderStateMixin {
  static const int _maxLives = 3;

  final Random _random = Random();
  late final AnimationController _previewController;
  Timer? _transitionTimer;

  int _level = 1;
  int _lives = _maxLives;
  int _totalHits = 0;
  int _totalMisses = 0;

  Set<int> _targets = {};
  Set<int> _found = {};
  Set<int> _wrongFlash = {};
  _PatternPhase _phase = _PatternPhase.preview;

  int get _gridSize {
    if (_level <= 2) return 3;
    if (_level <= 5) return 4;
    if (_level <= 8) return 5;
    return 6;
  }

  int get _targetCount {
    if (_level <= 8) return _level + 2;
    return min(11 + (_level - 9), 18);
  }

  @override
  void initState() {
    super.initState();
    _previewController = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _phase == _PatternPhase.preview &&
            mounted) {
          setState(() => _phase = _PatternPhase.recall);
        }
      });
    _startLevel();
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    _previewController.dispose();
    super.dispose();
  }

  void _startLevel() {
    _transitionTimer?.cancel();
    final totalCells = _gridSize * _gridSize;
    final indices = List<int>.generate(totalCells, (i) => i)..shuffle(_random);

    _targets = indices.take(_targetCount).toSet();
    _found = {};
    _wrongFlash = {};

    final previewMs = 1150 + (_targetCount * 75);
    _previewController.duration = Duration(milliseconds: previewMs);
    _previewController.forward(from: 0);

    setState(() => _phase = _PatternPhase.preview);
  }

  void _onTileTap(int index) {
    if (_phase != _PatternPhase.recall) return;
    if (_found.contains(index) || _wrongFlash.contains(index)) return;

    if (_targets.contains(index)) {
      _totalHits++;
      widget.feedback.tap();
      setState(() => _found.add(index));

      if (_found.length == _targets.length) {
        widget.feedback.success();
        setState(() => _phase = _PatternPhase.levelComplete);
        _transitionTimer = Timer(const Duration(milliseconds: 650), () {
          if (!mounted) return;
          _level++;
          _startLevel();
        });
      }
    } else {
      _totalMisses++;
      widget.feedback.error();
      setState(() {
        _lives--;
        _wrongFlash.add(index);
      });

      if (_lives <= 0) {
        setState(() => _phase = _PatternPhase.gameOver);
        final cleared = _level - 1;
        _transitionTimer = Timer(const Duration(milliseconds: 950), () {
          if (!mounted) return;
          final attempts = _totalHits + _totalMisses;
          final accuracy =
              attempts == 0 ? 0 : (_totalHits / attempts * 100).round();

          ResultScreen.completeAndNavigate(
            context: context,
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
            gameType: GameType.patternMemory,
            score: cleared.toDouble(),
            details: {
              'Levels Cleared': '$cleared',
              'Max Grid': '$_gridSize×$_gridSize',
              'Tiles Matched': '$_totalHits',
              'Accuracy': '$accuracy%',
            },
            replayBuilder: (_) => PatternMemoryScreen(
              storage: widget.storage,
              feedback: widget.feedback,
              ads: widget.ads,
            ),
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalCells = _gridSize * _gridSize;

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _transitionTimer?.cancel();
        _previewController.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('PATTERN MEMORY')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  _StatusPill(
                    label: 'LEVEL $_level • $_gridSize×$_gridSize',
                    color: AppColors.neonGold,
                  ),
                  const Spacer(),
                  Row(
                    children: List.generate(_maxLives, (index) {
                      final active = index < _lives;
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(
                          active
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: active
                              ? AppColors.neonMagenta
                              : AppColors.textMuted,
                          size: 22,
                        ),
                      );
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 36,
                child: _phase == _PatternPhase.preview
                    ? Column(
                        children: [
                          Text(
                            'MEMORIZE $_targetCount TILES',
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.neonGold,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedBuilder(
                            animation: _previewController,
                            builder: (_, __) => ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: 1.0 - _previewController.value,
                                minHeight: 5,
                                backgroundColor: AppColors.surfaceElevated,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.neonGold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: Text(
                          _phase == _PatternPhase.recall
                              ? 'TAP ${_targets.length - _found.length} REMAINING TILES'
                              : _phase == _PatternPhase.levelComplete
                                  ? 'PATTERN CLEARED!'
                                  : 'OUT OF LIVES',
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _phase == _PatternPhase.gameOver
                                ? AppColors.neonMagenta
                                : _phase == _PatternPhase.levelComplete
                                    ? AppColors.neonMint
                                    : AppColors.textSecondary,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: totalCells,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: _gridSize,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemBuilder: (context, index) {
                        final isTarget = _targets.contains(index);
                        final isFound = _found.contains(index);
                        final isWrong = _wrongFlash.contains(index);
                        final showTarget = (_phase == _PatternPhase.preview ||
                                _phase == _PatternPhase.gameOver) &&
                            isTarget;

                        Color tileColor = AppColors.surfaceElevated;
                        Color borderColor = AppColors.border;

                        if (isWrong) {
                          tileColor = AppColors.neonMagenta.withValues(alpha: 0.3);
                          borderColor = AppColors.neonMagenta;
                        } else if (isFound) {
                          tileColor = AppColors.neonGold;
                          borderColor = AppColors.neonGold;
                        } else if (showTarget) {
                          tileColor = _phase == _PatternPhase.gameOver
                              ? AppColors.neonGold.withValues(alpha: 0.35)
                              : AppColors.neonGold;
                          borderColor = AppColors.neonGold;
                        }

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            color: tileColor,
                            borderRadius: BorderRadius.circular(
                              _gridSize >= 5 ? 10 : 14,
                            ),
                            border: Border.all(color: borderColor, width: 1.5),
                            boxShadow: (isFound ||
                                    (_phase == _PatternPhase.preview &&
                                        isTarget))
                                ? [
                                    BoxShadow(
                                      color: AppColors.neonGold
                                          .withValues(alpha: 0.32),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                _gridSize >= 5 ? 10 : 14,
                              ),
                              onTap: () => _onTileTap(index),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Recall all highlighted coordinates after they vanish.',
                style: AppTypography.display(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
