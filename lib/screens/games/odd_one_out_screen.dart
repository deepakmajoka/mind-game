import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../result_screen.dart';

enum _GlyphType {
  notchedRing,
  arrowChevron,
  pacArc,
  dotCluster,
  splitHex,
}

/// 45-second visual perception & mental rotation rush ("Odd One Out").
class OddOneOutScreen extends StatefulWidget {
  const OddOneOutScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<OddOneOutScreen> createState() => _OddOneOutScreenState();
}

class _OddOneOutScreenState extends State<OddOneOutScreen> {
  static const double _durationSeconds = 45.0;
  static const double _wrongPenaltySeconds = 1.5;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _wrongFlashTimer;

  bool _started = false;
  bool _finishing = false;

  int _solved = 0;
  int _mistakes = 0;
  int _maxGridReached = 3;
  double _penaltySeconds = 0.0;
  double _remainingSeconds = _durationSeconds;

  late int _gridSize;
  late int _oddIndex;
  late _GlyphType _glyphType;
  late double _baseAngle;
  late double _oddAngle;
  late Color _glyphColor;
  late bool _oddOmitFeature;
  int? _wrongFlashIndex;

  @override
  void initState() {
    super.initState();
    _generateBoard();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _wrongFlashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  int _gridSizeForSolved(int solved) {
    if (solved < 3) return 3;
    if (solved < 7) return 4;
    if (solved < 12) return 5;
    return 6;
  }

  void _generateBoard() {
    _gridSize = _gridSizeForSolved(_solved);
    if (_gridSize > _maxGridReached) _maxGridReached = _gridSize;

    final total = _gridSize * _gridSize;
    _oddIndex = _random.nextInt(total);
    _glyphType = _GlyphType.values[_random.nextInt(_GlyphType.values.length)];

    const palette = [
      AppColors.neonRose,
      AppColors.neonCyan,
      AppColors.neonGold,
      AppColors.neonMint,
      AppColors.neonViolet,
    ];
    _glyphColor = palette[_random.nextInt(palette.length)];

    final quarterTurns = _random.nextInt(4);
    _baseAngle = quarterTurns * (math.pi / 2);

    // Odd tile rotates by 90° or 180°, or omits a key sub-feature.
    _oddOmitFeature =
        (_glyphType == _GlyphType.dotCluster || _glyphType == _GlyphType.splitHex) &&
            _random.nextBool();
    final deltaTurn = _random.nextBool() ? 1 : 2;
    _oddAngle = _oddOmitFeature
        ? _baseAngle
        : ((quarterTurns + deltaTurn) % 4) * (math.pi / 2);
  }

  void _startRush() {
    widget.feedback.tap();
    _solved = 0;
    _mistakes = 0;
    _maxGridReached = 3;
    _penaltySeconds = 0.0;
    _remainingSeconds = _durationSeconds;
    _wrongFlashIndex = null;
    _generateBoard();

    _stopwatch
      ..reset()
      ..start();
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _finishing) return;
      final remaining = _durationSeconds -
          (_stopwatch.elapsedMilliseconds / 1000.0) -
          _penaltySeconds;
      if (remaining <= 0) {
        _finishRush();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  void _onTilePointerDown(int index) {
    if (!_started || _finishing) return;

    if (index == _oddIndex) {
      _solved++;
      widget.feedback.tap();
      setState(() {
        _wrongFlashIndex = null;
        _generateBoard();
      });
    } else {
      _mistakes++;
      _penaltySeconds += _wrongPenaltySeconds;
      widget.feedback.error();
      _wrongFlashTimer?.cancel();
      setState(() => _wrongFlashIndex = index);

      _wrongFlashTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) setState(() => _wrongFlashIndex = null);
      });

      final remaining = _durationSeconds -
          (_stopwatch.elapsedMilliseconds / 1000.0) -
          _penaltySeconds;
      if (remaining <= 0) {
        _finishRush();
      }
    }
  }

  Future<void> _finishRush() async {
    if (_finishing) return;
    _finishing = true;
    _stopwatch.stop();
    _tickTimer?.cancel();
    setState(() => _remainingSeconds = 0.0);

    final attempts = _solved + _mistakes;
    final accuracy = attempts == 0 ? 0 : (_solved / attempts * 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.oddOneOut,
      score: _solved.toDouble(),
      details: {
        'Grids Solved': '$_solved',
        'Max Grid': '$_maxGridReached×$_maxGridReached',
        'Mistakes': '$_mistakes',
        'Accuracy': '$accuracy%',
      },
      replayBuilder: (_) => OddOneOutScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_remainingSeconds / _durationSeconds).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(title: const Text('ODD ONE OUT')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          child: _started ? _buildActiveRush(progress) : _buildStartView(),
        ),
      ),
    );
  }

  Widget _buildActiveRush(double progress) {
    final totalTiles = _gridSize * _gridSize;

    return Column(
      children: [
        Row(
          children: [
            _HudChip(
              label: 'TIME',
              value: '${_remainingSeconds.toStringAsFixed(1)}s',
              color: _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _HudChip(
              label: 'SOLVED',
              value: '$_solved',
              color: AppColors.neonRose,
            ),
            const SizedBox(width: 8),
            _HudChip(
              label: 'GRID',
              value: '$_gridSize×$_gridSize',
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
                  : AppColors.neonRose,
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
                itemCount: totalTiles,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _gridSize,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemBuilder: (context, index) {
                  final isOdd = index == _oddIndex;
                  final isWrong = _wrongFlashIndex == index;
                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => _onTilePointerDown(index),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isWrong
                            ? AppColors.neonMagenta.withValues(alpha: 0.25)
                            : AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(
                          _gridSize >= 5 ? 10 : 14,
                        ),
                        border: Border.all(
                          color: isWrong
                              ? AppColors.neonMagenta
                              : AppColors.border,
                          width: 1.5,
                        ),
                      ),
                      padding: EdgeInsets.all(_gridSize >= 5 ? 6 : 10),
                      child: CustomPaint(
                        painter: _GlyphPainter(
                          type: _glyphType,
                          color: _glyphColor,
                          angle: isOdd ? _oddAngle : _baseAngle,
                          omitFeature: isOdd && _oddOmitFeature,
                        ),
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
          'Spot the single rotated or altered glyph. (−1.5s per wrong tap)',
          textAlign: TextAlign.center,
          style: AppTypography.display(
            fontSize: 13,
            color: AppColors.textSecondary,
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
              color: AppColors.neonRose.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.center_focus_strong_rounded,
                size: 56,
                color: AppColors.neonRose,
              ),
              const SizedBox(height: 14),
              Text(
                '45s Visual Perception Rush',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Find the single geometric glyph that differs in orientation or detail as grids scale from 3×3 to 6×6.',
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
                  onPressed: _startRush,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neonRose,
                    foregroundColor: AppColors.background,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 45s RUSH'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudChip extends StatelessWidget {
  const _HudChip({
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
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
            const SizedBox(height: 3),
            Text(
              value,
              style: AppTypography.mono(
                fontSize: 16,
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

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({
    required this.type,
    required this.color,
    required this.angle,
    required this.omitFeature,
  });

  final _GlyphType type;
  final Color color;
  final double angle;
  final bool omitFeature;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.38;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.4, size.shortestSide * 0.08)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (type) {
      case _GlyphType.notchedRing:
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          0.38,
          2 * math.pi - 0.76,
          false,
          stroke,
        );
        canvas.drawCircle(Offset(r * 0.36, 0), r * 0.18, fill);
      case _GlyphType.arrowChevron:
        final p = Path()
          ..moveTo(-r * 0.75, 0)
          ..lineTo(r * 0.65, 0)
          ..moveTo(r * 0.12, -r * 0.6)
          ..lineTo(r * 0.75, 0)
          ..lineTo(r * 0.12, r * 0.6);
        canvas.drawPath(p, stroke);
        canvas.drawCircle(Offset(-r * 0.75, -r * 0.45), r * 0.16, fill);
      case _GlyphType.pacArc:
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          0.55,
          math.pi * 1.45,
          true,
          stroke,
        );
      case _GlyphType.dotCluster:
        final d = r * 0.52;
        final dotR = r * 0.22;
        canvas.drawCircle(Offset(-d, -d), dotR, fill);
        canvas.drawCircle(Offset(d, -d), dotR, fill);
        canvas.drawCircle(Offset(-d, d), dotR, fill);
        if (!omitFeature) {
          canvas.drawCircle(Offset(d, d), dotR, fill);
        } else {
          canvas.drawCircle(Offset(d, d), dotR * 0.75, stroke);
        }
      case _GlyphType.splitHex:
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          final pt = Offset(math.cos(a) * r, math.sin(a) * r);
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, stroke);
        canvas.drawLine(Offset.zero, Offset(r * 0.78, 0), stroke);
        if (!omitFeature) {
          canvas.drawLine(Offset.zero, Offset(0, -r * 0.78), stroke);
        }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter oldDelegate) {
    return oldDelegate.type != type ||
        oldDelegate.color != color ||
        oldDelegate.angle != angle ||
        oldDelegate.omitFeature != omitFeature;
  }
}
