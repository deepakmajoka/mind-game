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

enum _NeonShape {
  circle('Circle', AppColors.neonCyan),
  triangle('Triangle', AppColors.neonMint),
  square('Square', AppColors.neonGold),
  diamond('Diamond', AppColors.neonViolet),
  star('Star', AppColors.neonMagenta);

  const _NeonShape(this.label, this.color);
  final String label;
  final Color color;
}

/// Working-memory 1-Back & 2-Back shape recognition challenge (25 trials).
class NBackMemoryScreen extends StatefulWidget {
  const NBackMemoryScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<NBackMemoryScreen> createState() => _NBackMemoryScreenState();
}

class _NBackMemoryScreenState extends State<NBackMemoryScreen> {
  static const int _totalTrials = 25;
  static const Duration _visibleDuration = Duration(milliseconds: 1700);
  static const Duration _blankDuration = Duration(milliseconds: 300);

  final math.Random _random = math.Random();
  Timer? _phaseTimer;
  Timer? _flashTimer;

  int _nBack = 1; // 1 or 2
  bool _started = false;
  bool _finishing = false;
  bool _isBlankGap = false;

  late List<_NeonShape> _sequence;
  int _trialIndex = 0;
  bool _answeredCurrentTrial = false;
  bool? _trialFeedback; // true=correct, false=wrong

  int _correct = 0;
  int _wrong = 0;
  int _missed = 0;

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  void _startRun() {
    widget.feedback.tap();
    _sequence = _buildBalancedSequence();
    _trialIndex = 0;
    _correct = 0;
    _wrong = 0;
    _missed = 0;
    _answeredCurrentTrial = false;
    _trialFeedback = null;
    _isBlankGap = false;
    _finishing = false;

    setState(() => _started = true);
    _scheduleTrialTimers();
  }

  List<_NeonShape> _buildBalancedSequence() {
    const shapes = _NeonShape.values;
    final seq = <_NeonShape>[];
    for (var i = 0; i < _totalTrials; i++) {
      if (i >= _nBack && _random.nextDouble() < 0.38) {
        seq.add(seq[i - _nBack]);
      } else {
        var candidate = shapes[_random.nextInt(shapes.length)];
        if (i >= _nBack && candidate == seq[i - _nBack]) {
          candidate = shapes[(candidate.index + 1 + _random.nextInt(shapes.length - 1)) %
              shapes.length];
        }
        seq.add(candidate);
      }
    }
    return seq;
  }

  void _scheduleTrialTimers() {
    _phaseTimer?.cancel();
    _phaseTimer = Timer(_visibleDuration, () {
      if (!mounted || _finishing) return;
      setState(() => _isBlankGap = true);

      _phaseTimer = Timer(_blankDuration, () {
        if (!mounted || _finishing) return;

        // Check if player missed answering a scorable trial.
        if (_trialIndex >= _nBack && !_answeredCurrentTrial) {
          _missed++;
          widget.feedback.error();
        }

        if (_trialIndex + 1 >= _totalTrials) {
          _finishRun();
          return;
        }

        setState(() {
          _trialIndex++;
          _isBlankGap = false;
          _answeredCurrentTrial = false;
          _trialFeedback = null;
        });
        _scheduleTrialTimers();
      });
    });
  }

  void _submitChoice(bool userSaysMatch) {
    if (!_started ||
        _finishing ||
        _trialIndex < _nBack ||
        _answeredCurrentTrial) {
      return;
    }

    final actualMatch =
        _sequence[_trialIndex] == _sequence[_trialIndex - _nBack];
    final isCorrect = userSaysMatch == actualMatch;

    if (isCorrect) {
      _correct++;
      widget.feedback.tap();
    } else {
      _wrong++;
      widget.feedback.error();
    }

    _flashTimer?.cancel();
    setState(() {
      _answeredCurrentTrial = true;
      _trialFeedback = isCorrect;
    });
  }

  Future<void> _finishRun() async {
    if (_finishing) return;
    _finishing = true;
    _phaseTimer?.cancel();

    final scorable = math.max(1, _totalTrials - _nBack);
    final accuracy = (_correct / scorable * 100).clamp(0, 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.nBackMemory,
      score: accuracy.toDouble(),
      details: {
        'Mode': '$_nBack-Back',
        'Correct': '$_correct / $scorable',
        'Wrong': '$_wrong',
        'Missed': '$_missed',
      },
      replayBuilder: (_) => NBackMemoryScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _phaseTimer?.cancel();
        _flashTimer?.cancel();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('N-BACK MEMORY')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: _started ? _buildActiveRun() : _buildStartScreen(),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveRun() {
    final canAnswer = _trialIndex >= _nBack;
    final currentShape = _sequence[_trialIndex];

    return Column(
      children: [
        Row(
          children: [
            _PillChip(
              label: 'TRIAL ${_trialIndex + 1}/$_totalTrials',
              color: AppColors.neonIndigo,
            ),
            const Spacer(),
            _PillChip(
              label: '$_nBack-BACK',
              color: AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _PillChip(
              label: 'HIT $_correct',
              color: AppColors.neonMint,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: (_trialIndex + 1) / _totalTrials,
            minHeight: 6,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.neonIndigo,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: _trialFeedback == null
                    ? AppColors.neonIndigo.withValues(alpha: 0.45)
                    : _trialFeedback!
                        ? AppColors.neonMint
                        : AppColors.neonMagenta,
                width: 2,
              ),
            ),
            child: _isBlankGap
                ? const SizedBox.expand()
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 140,
                        height: 140,
                        child: CustomPaint(
                          painter: _NeonShapePainter(shape: currentShape),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        currentShape.label.toUpperCase(),
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: currentShape.color,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 74,
          child: canAnswer
              ? Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 64,
                        child: OutlinedButton.icon(
                          onPressed: _answeredCurrentTrial
                              ? null
                              : () => _submitChoice(false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.neonMagenta,
                            side: BorderSide(
                              color: AppColors.neonMagenta.withValues(
                                alpha: _answeredCurrentTrial ? 0.25 : 0.75,
                              ),
                              width: 1.5,
                            ),
                          ),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('NO MATCH'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 64,
                        child: FilledButton.icon(
                          onPressed: _answeredCurrentTrial
                              ? null
                              : () => _submitChoice(true),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.neonMint,
                            foregroundColor: AppColors.background,
                          ),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('MATCH'),
                        ),
                      ),
                    ),
                  ],
                )
              : Center(
                  child: Text(
                    'Memorize shape ${_trialIndex + 1} of $_nBack...',
                    style: AppTypography.mono(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildStartScreen() {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.neonIndigo.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.psychology_rounded,
                size: 56,
                color: AppColors.neonIndigo,
              ),
              const SizedBox(height: 14),
              Text(
                'N-Back Shape Memory',
                style: AppTypography.display(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Watch the sequence of neon shapes every 2.0s and decide whether the current shape matches the one shown $_nBack ${_nBack == 1 ? 'step' : 'steps'} earlier.',
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [1, 2].map((n) {
                  final active = _nBack == n;
                  return Padding(
                    padding: EdgeInsets.only(left: n == 1 ? 0 : 10),
                    child: ChoiceChip(
                      label: Text('$n-Back'),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: AppColors.neonIndigo.withValues(alpha: 0.25),
                      backgroundColor: AppColors.background,
                      side: BorderSide(
                        color: active ? AppColors.neonIndigo : AppColors.border,
                      ),
                      labelStyle: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: active
                            ? AppColors.neonIndigo
                            : AppColors.textSecondary,
                      ),
                      onSelected: (_) {
                        widget.feedback.selection();
                        setState(() => _nBack = n);
                      },
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startRun,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neonIndigo,
                    foregroundColor: AppColors.textPrimary,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 25 TRIALS'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillChip extends StatelessWidget {
  const _PillChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _NeonShapePainter extends CustomPainter {
  const _NeonShapePainter({required this.shape});

  final _NeonShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.38;

    final fillPaint = Paint()
      ..color = shape.color.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = shape.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeJoin = StrokeJoin.round;

    switch (shape) {
      case _NeonShape.circle:
        canvas.drawCircle(center, radius, fillPaint);
        canvas.drawCircle(center, radius, strokePaint);
      case _NeonShape.square:
        final rect = Rect.fromCenter(
          center: center,
          width: radius * 1.75,
          height: radius * 1.75,
        );
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
        canvas.drawRRect(rrect, fillPaint);
        canvas.drawRRect(rrect, strokePaint);
      case _NeonShape.triangle:
        final path = _polygonPath(center, radius, 3, -math.pi / 2);
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
      case _NeonShape.diamond:
        final path = _polygonPath(center, radius, 4, -math.pi / 2);
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
      case _NeonShape.star:
        final path = Path();
        const points = 5;
        for (var i = 0; i < points * 2; i++) {
          final r = i.isEven ? radius : radius * 0.46;
          final angle = -math.pi / 2 + (i * math.pi / points);
          final pt = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
    }
  }

  Path _polygonPath(
    Offset center,
    double radius,
    int sides,
    double startAngle,
  ) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final angle = startAngle + (2 * math.pi * i / sides);
      final pt = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _NeonShapePainter oldDelegate) {
    return oldDelegate.shape != shape;
  }
}
