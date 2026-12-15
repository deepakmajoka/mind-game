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

class HexPatternSpec {
  const HexPatternSpec({
    required this.rotationStep,
    required this.edgeMask,
    required this.spokeMask,
    required this.dotMask,
    required this.hasInnerTriangle,
    required this.invertTriangle,
    this.centerDotColor,
  });

  final int rotationStep; // 0..5 (60 deg increments)
  final int edgeMask; // 6-bit outer edge mask (0x3F = all 6 edges intact)
  final int spokeMask; // 6-bit mask
  final int dotMask; // 6-bit mask
  final bool hasInnerTriangle;
  final bool invertTriangle;
  final Color? centerDotColor;
}

/// Railway CBAT Battery 5: Perceptual Speed — Hexagon & Signal Test (45s).
class PsychoPerceptualScreen extends StatefulWidget {
  const PsychoPerceptualScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  /// Pure cluster generator exposed for invariant testing.
  static ({List<HexPatternSpec> hexes, int oddIndex, Color clusterColor})
      generateClusterSpec({
    required int clusterCount,
    required math.Random random,
  }) {
    const palette = [
      AppColors.neonMagenta,
      AppColors.neonCyan,
      AppColors.neonGold,
      AppColors.neonMint,
      AppColors.neonSky,
    ];
    final clusterColor = palette[random.nextInt(palette.length)];

    final baseSpokes = 0x15 ^ (1 << random.nextInt(6)); // 2 or 4 spokes
    final baseDots = 0x2A ^ (1 << random.nextInt(6));
    final invert = random.nextBool();

    final oddIndex = random.nextInt(clusterCount);
    final mutationKind = random.nextInt(4);

    // Ensure spoke/dot count strictly differs on spoke/dot mutations so rotation can NEVER mimic it.
    int bitCount(int mask) {
      int c = 0;
      for (int b = 0; b < 6; b++) {
        if ((mask & (1 << b)) != 0) c++;
      }
      return c;
    }

    int toggleOneBit(int mask) => mask ^ (1 << random.nextInt(6));

    final altSpokes = toggleOneBit(baseSpokes);
    final altDots = toggleOneBit(baseDots);
    assert(bitCount(altSpokes) != bitCount(baseSpokes));
    assert(bitCount(altDots) != bitCount(baseDots));

    final Color centerAccent =
        clusterColor == AppColors.neonGold ? AppColors.neonMagenta : AppColors.neonGold;

    final hexes = List.generate(clusterCount, (i) {
      final rot = random.nextInt(6);
      if (i != oddIndex) {
        return HexPatternSpec(
          rotationStep: rot,
          edgeMask: 0x3F,
          spokeMask: baseSpokes,
          dotMask: baseDots,
          hasInnerTriangle: true,
          invertTriangle: invert,
        );
      }

      // Guaranteed rotation-invariant structural difference on the odd hexagon.
      return switch (mutationKind) {
        0 => HexPatternSpec(
            rotationStep: rot,
            edgeMask: 0x3F ^ (1 << random.nextInt(6)), // 1 missing outer edge
            spokeMask: baseSpokes,
            dotMask: baseDots,
            hasInnerTriangle: true,
            invertTriangle: invert,
          ),
        1 => HexPatternSpec(
            rotationStep: rot,
            edgeMask: 0x3F,
            spokeMask: altSpokes, // strictly different spoke count
            dotMask: baseDots,
            hasInnerTriangle: true,
            invertTriangle: invert,
          ),
        2 => HexPatternSpec(
            rotationStep: rot,
            edgeMask: 0x3F,
            spokeMask: baseSpokes,
            dotMask: altDots, // strictly different dot count
            hasInnerTriangle: true,
            invertTriangle: invert,
          ),
        _ => HexPatternSpec(
            rotationStep: rot,
            edgeMask: 0x3F,
            spokeMask: baseSpokes,
            dotMask: baseDots,
            hasInnerTriangle: false, // missing inner triangle + accent center dot
            invertTriangle: invert,
            centerDotColor: centerAccent,
          ),
      };
    });

    return (hexes: hexes, oddIndex: oddIndex, clusterColor: clusterColor);
  }

  @override
  State<PsychoPerceptualScreen> createState() => _PsychoPerceptualScreenState();
}

class _PsychoPerceptualScreenState extends State<PsychoPerceptualScreen> {
  static const double _durationSeconds = 45.0;
  static const int _clusterCount = 6;
  static const double _wrongPenaltySeconds = 1.5;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _wrongFlashTimer;

  bool _started = false;
  bool _finishing = false;

  int _solved = 0;
  int _mistakes = 0;
  double _penaltySeconds = 0.0;
  double _remainingSeconds = _durationSeconds;

  late List<HexPatternSpec> _hexes;
  late int _oddIndex;
  late Color _clusterColor;
  int? _wrongFlashIndex;

  @override
  void initState() {
    super.initState();
    _generateCluster();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _wrongFlashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _generateCluster() {
    final spec = PsychoPerceptualScreen.generateClusterSpec(
      clusterCount: _clusterCount,
      random: _random,
    );
    _clusterColor = spec.clusterColor;
    _oddIndex = spec.oddIndex;
    _hexes = spec.hexes;
  }

  void _startRound() {
    widget.feedback.tap();
    _solved = 0;
    _mistakes = 0;
    _penaltySeconds = 0.0;
    _remainingSeconds = _durationSeconds;
    _wrongFlashIndex = null;
    _generateCluster();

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
        _finishRound();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  void _onHexPointerDown(int index) {
    if (!_started || _finishing) return;

    if (index == _oddIndex) {
      _solved++;
      widget.feedback.tap();
      setState(() {
        _wrongFlashIndex = null;
        _generateCluster();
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
        _finishRound();
      }
    }
  }

  Future<void> _finishRound() async {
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
      gameType: GameType.psychoPerceptual,
      score: _solved.toDouble(),
      details: {
        'Clusters Solved': '$_solved',
        'Accuracy': '$accuracy%',
        'Mistakes': '$_mistakes',
        'Battery': 'CBAT #5',
      },
      replayBuilder: (_) => PsychoPerceptualScreen(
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
        _wrongFlashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('PERCEPTUAL HEX')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: _started ? _buildActiveRound(progress) : _buildStartView(),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveRound(double progress) {
    return Column(
      children: [
        Row(
          children: [
            _MetricPill(
              label: 'TIME',
              value: '${_remainingSeconds.toStringAsFixed(1)}s',
              color: _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _MetricPill(
              label: 'SOLVED',
              value: '$_solved',
              color: AppColors.neonMagenta,
            ),
            const SizedBox(width: 8),
            _MetricPill(
              label: 'ERRORS',
              value: '$_mistakes',
              color: _mistakes > 0 ? AppColors.neonGold : AppColors.textSecondary,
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
                  : AppColors.neonMagenta,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > constraints.maxHeight;
                final cols = isWide ? 3 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _clusterCount,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.05,
                  ),
                  itemBuilder: (context, index) {
                    final isWrong = _wrongFlashIndex == index;
                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (_) => _onHexPointerDown(index),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isWrong
                              ? AppColors.neonMagenta.withValues(alpha: 0.25)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isWrong
                                ? AppColors.neonMagenta
                                : AppColors.border,
                            width: 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.all(12),
                        child: CustomPaint(
                          painter: _HexEmblemPainter(
                            pattern: _hexes[index],
                            color: _clusterColor,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Tap the 1 hexagon with a structural difference (rotations are identical).',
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
              color: AppColors.neonMagenta.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.hexagon_rounded,
                size: 56,
                color: AppColors.neonMagenta,
              ),
              const SizedBox(height: 14),
              Text(
                'CBAT Battery #5: Perceptual Speed',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '5 hexagons match (even when rotated). Tap the single structurally altered hexagon as fast as possible for 45 seconds.',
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
                    backgroundColor: AppColors.neonMagenta,
                    foregroundColor: AppColors.textPrimary,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 45s SCAN'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HexEmblemPainter extends CustomPainter {
  const _HexEmblemPainter({
    required this.pattern,
    required this.color,
  });

  final HexPatternSpec pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.42;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(pattern.rotationStep * math.pi / 3);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, size.shortestSide * 0.032)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final vertices = <Offset>[
      for (var i = 0; i < 6; i++)
        Offset(
          math.cos(i * math.pi / 3) * r,
          math.sin(i * math.pi / 3) * r,
        ),
    ];

    // Draw outer hexagon edges individually so a missing edge renders cleanly.
    for (var i = 0; i < 6; i++) {
      if ((pattern.edgeMask & (1 << i)) != 0) {
        canvas.drawLine(vertices[i], vertices[(i + 1) % 6], stroke);
      }
    }

    // Radial spokes
    for (var i = 0; i < 6; i++) {
      if ((pattern.spokeMask & (1 << i)) != 0) {
        canvas.drawLine(Offset.zero, vertices[i] * 0.88, stroke);
      }
      if ((pattern.dotMask & (1 << i)) != 0) {
        final dotPos = vertices[i] * 0.62;
        canvas.drawCircle(
          dotPos,
          r * 0.1,
          Paint()..color = AppColors.neonGold,
        );
      }
    }

    // Inner triangle motif or contrasting center dot
    if (pattern.hasInnerTriangle) {
      final triR = r * 0.36;
      final start = pattern.invertTriangle ? math.pi : 0.0;
      final tri = Path();
      for (var i = 0; i < 3; i++) {
        final a = start + i * (2 * math.pi / 3);
        final p = Offset(math.cos(a) * triR, math.sin(a) * triR);
        if (i == 0) {
          tri.moveTo(p.dx, p.dy);
        } else {
          tri.lineTo(p.dx, p.dy);
        }
      }
      tri.close();
      canvas.drawPath(
        tri,
        Paint()..color = color.withValues(alpha: 0.25),
      );
      canvas.drawPath(tri, stroke);
    } else if (pattern.centerDotColor != null) {
      canvas.drawCircle(
        Offset.zero,
        r * 0.22,
        Paint()..color = pattern.centerDotColor!,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HexEmblemPainter oldDelegate) =>
      oldDelegate.pattern != pattern || oldDelegate.color != color;
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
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
