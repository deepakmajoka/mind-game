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

class _FigureSpec {
  const _FigureSpec({
    required this.outerShape,
    required this.rotationTurns,
    required this.hasInnerBar,
    required this.topDot,
    required this.cornerDots,
  });

  final int outerShape; // 0=square, 1=circle, 2=diamond
  final int rotationTurns; // 0..3
  final bool hasInnerBar;
  final bool topDot;
  final int cornerDots; // 1..3
}

class _ConcentrationPair {
  const _ConcentrationPair({
    required this.isDigitMode,
    required this.isSame,
    this.leftDigits,
    this.rightDigits,
    this.leftFigure,
    this.rightFigure,
  });

  final bool isDigitMode;
  final bool isSame;
  final String? leftDigits;
  final String? rightDigits;
  final _FigureSpec? leftFigure;
  final _FigureSpec? rightFigure;
}

/// Railway CBAT Battery 4: Concentration — Digit & Figure Yes/No Match (45s).
class PsychoConcentrationScreen extends StatefulWidget {
  const PsychoConcentrationScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<PsychoConcentrationScreen> createState() =>
      _PsychoConcentrationScreenState();
}

class _PsychoConcentrationScreenState extends State<PsychoConcentrationScreen> {
  static const double _durationSeconds = 45.0;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _flashTimer;

  bool _started = false;
  bool _finishing = false;
  int _roundCount = 0;
  int _score = 0;
  int _correct = 0;
  int _wrong = 0;
  double _remainingSeconds = _durationSeconds;
  bool? _lastWasCorrect;

  late _ConcentrationPair _pair;

  @override
  void initState() {
    super.initState();
    _pair = _generatePair(0);
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _flashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startRound() {
    widget.feedback.tap();
    _roundCount = 0;
    _score = 0;
    _correct = 0;
    _wrong = 0;
    _remainingSeconds = _durationSeconds;
    _pair = _generatePair(0);

    _stopwatch
      ..reset()
      ..start();
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _finishing) return;
      final remaining =
          _durationSeconds - (_stopwatch.elapsedMilliseconds / 1000.0);
      if (remaining <= 0) {
        _finishRound();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  _ConcentrationPair _generatePair(int index) {
    final isDigit = index.isEven;
    final isSame = _random.nextBool();

    if (isDigit) {
      final length = 6 + _random.nextInt(3); // 6..8 digits
      final digits = List<int>.generate(length, (_) => _random.nextInt(10));
      final left = digits.join();
      if (isSame) {
        return _ConcentrationPair(
          isDigitMode: true,
          isSame: true,
          leftDigits: left,
          rightDigits: left,
        );
      }
      final mutated = List<int>.from(digits);
      final mutateIdx = 1 + _random.nextInt(length - 2);
      mutated[mutateIdx] = (mutated[mutateIdx] + 1 + _random.nextInt(8)) % 10;
      return _ConcentrationPair(
        isDigitMode: true,
        isSame: false,
        leftDigits: left,
        rightDigits: mutated.join(),
      );
    }

    final left = _FigureSpec(
      outerShape: _random.nextInt(3),
      rotationTurns: _random.nextInt(4),
      hasInnerBar: _random.nextBool(),
      topDot: _random.nextBool(),
      cornerDots: 1 + _random.nextInt(3),
    );

    if (isSame) {
      return _ConcentrationPair(
        isDigitMode: false,
        isSame: true,
        leftFigure: left,
        rightFigure: left,
      );
    }

    // Subtle figure mutation (including rotation, which counts as NOT identical in CBAT).
    final mutationKind = _random.nextInt(3);
    final right = switch (mutationKind) {
      0 => _FigureSpec(
          outerShape: left.outerShape,
          rotationTurns: (left.rotationTurns + 1 + _random.nextInt(2)) % 4,
          hasInnerBar: left.hasInnerBar,
          topDot: left.topDot,
          cornerDots: left.cornerDots,
        ),
      1 => _FigureSpec(
          outerShape: left.outerShape,
          rotationTurns: left.rotationTurns,
          hasInnerBar: !left.hasInnerBar,
          topDot: left.topDot,
          cornerDots: left.cornerDots,
        ),
      _ => _FigureSpec(
          outerShape: left.outerShape,
          rotationTurns: left.rotationTurns,
          hasInnerBar: left.hasInnerBar,
          topDot: !left.topDot,
          cornerDots: left.cornerDots == 3 ? 2 : left.cornerDots + 1,
        ),
    };

    return _ConcentrationPair(
      isDigitMode: false,
      isSame: false,
      leftFigure: left,
      rightFigure: right,
    );
  }

  void _submitAnswer(bool userSaysSame) {
    if (!_started || _finishing) return;

    final isCorrect = userSaysSame == _pair.isSame;
    if (isCorrect) {
      _correct++;
      _score++;
      widget.feedback.tap();
    } else {
      _wrong++;
      _score = math.max(0, _score - 1);
      widget.feedback.error();
    }

    _flashTimer?.cancel();
    _roundCount++;
    setState(() {
      _lastWasCorrect = isCorrect;
      _pair = _generatePair(_roundCount);
    });
    _flashTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _lastWasCorrect = null);
    });
  }

  Future<void> _finishRound() async {
    if (_finishing) return;
    _finishing = true;
    _stopwatch.stop();
    _tickTimer?.cancel();
    setState(() => _remainingSeconds = 0.0);

    final total = _correct + _wrong;
    final accuracy = total == 0 ? 0 : (_correct / total * 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.psychoConcentration,
      score: _score.toDouble(),
      details: {
        'Correct': '$_correct / $total',
        'Accuracy': '$accuracy%',
        'Wrong (−1)': '$_wrong',
        'Battery': 'CBAT #4',
      },
      replayBuilder: (_) => PsychoConcentrationScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_remainingSeconds / _durationSeconds).clamp(0.0, 1.0);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _tickTimer?.cancel();
        _flashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('DIGIT & FIGURE MATCH')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: _started ? _buildActiveBlitz(progress) : _buildStartView(),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveBlitz(double progress) {
    return Column(
      children: [
        Row(
          children: [
            _StatBox(
              label: 'TIME',
              value: '${_remainingSeconds.toStringAsFixed(1)}s',
              color: _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _StatBox(
              label: 'NET SCORE',
              value: '$_score',
              color: AppColors.neonMint,
            ),
            const SizedBox(width: 8),
            _StatBox(
              label: 'ACCURACY',
              value: (_correct + _wrong) == 0
                  ? '100%'
                  : '${(_correct / (_correct + _wrong) * 100).round()}%',
              color: AppColors.neonGold,
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(
              _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonMint,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _lastWasCorrect == null
                    ? AppColors.neonMint.withValues(alpha: 0.45)
                    : _lastWasCorrect!
                        ? AppColors.neonMint
                        : AppColors.neonMagenta,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _pair.isDigitMode
                      ? 'ARE BOTH NUMBERS IDENTICAL?'
                      : 'ARE BOTH FIGURES IDENTICAL? (ROTATION = NO)',
                  textAlign: TextAlign.center,
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 26),
                if (_pair.isDigitMode) ...[
                  _DigitBox(value: _pair.leftDigits!),
                  const SizedBox(height: 16),
                  _DigitBox(value: _pair.rightDigits!),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _FigureBox(spec: _pair.leftFigure!),
                      _FigureBox(spec: _pair.rightFigure!),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 68,
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    onPressed: () => _submitAnswer(false),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.neonMagenta,
                      foregroundColor: AppColors.textPrimary,
                    ),
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('NO (DIFF)'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    onPressed: () => _submitAnswer(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.neonMint,
                      foregroundColor: AppColors.background,
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('YES (SAME)'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStartView() {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.neonMint.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.compare_rounded,
                size: 56,
                color: AppColors.neonMint,
              ),
              const SizedBox(height: 14),
              Text(
                'CBAT Battery #4: Concentration',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '45-second impulse & eye-focus blitz comparing 6–8 digit pairs and geometric figures. Wrong answers cost −1 point.',
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startRound,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neonMint,
                    foregroundColor: AppColors.background,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 45s BLITZ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DigitBox extends StatelessWidget {
  const _DigitBox({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: AppTypography.mono(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: 4,
          ),
        ),
      ),
    );
  }
}

class _FigureBox extends StatelessWidget {
  const _FigureBox({required this.spec});

  final _FigureSpec spec;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 126,
      height: 126,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: CustomPaint(
        painter: _ConcentrationFigurePainter(spec: spec),
      ),
    );
  }
}

class _ConcentrationFigurePainter extends CustomPainter {
  const _ConcentrationFigurePainter({required this.spec});

  final _FigureSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.42;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spec.rotationTurns * math.pi / 2);

    final stroke = Paint()
      ..color = AppColors.neonCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    final fill = Paint()..color = AppColors.neonMint;

    switch (spec.outerShape) {
      case 0:
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: r * 1.75, height: r * 1.75),
          stroke,
        );
      case 1:
        canvas.drawCircle(Offset.zero, r * 0.9, stroke);
      default:
        final diamond = Path()
          ..moveTo(0, -r)
          ..lineTo(r, 0)
          ..lineTo(0, r)
          ..lineTo(-r, 0)
          ..close();
        canvas.drawPath(diamond, stroke);
    }

    // Directional arc + needle
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r * 0.48),
      -math.pi / 4,
      math.pi,
      false,
      stroke,
    );
    if (spec.hasInnerBar) {
      canvas.drawLine(Offset(-r * 0.55, 0), Offset(r * 0.55, 0), stroke);
    }
    if (spec.topDot) {
      canvas.drawCircle(Offset(0, -r * 0.62), r * 0.13, fill);
    }
    for (var i = 0; i < spec.cornerDots; i++) {
      final dx = (i - 1) * r * 0.34;
      canvas.drawCircle(Offset(dx, r * 0.62), r * 0.1, Paint()..color = AppColors.neonGold);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ConcentrationFigurePainter oldDelegate) =>
      oldDelegate.spec != spec;
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: AppTypography.mono(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
