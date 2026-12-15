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

enum OddGlyphType {
  notchedRing(false),
  lDotShape(false),
  triangleTick(false),
  pacArc(false),
  dotCluster(true),
  splitHex(false);

  const OddGlyphType(this.isRotationallySymmetrical);

  /// Whether rotating this base glyph alone can produce a visually identical tile.
  final bool isRotationallySymmetrical;
}

enum OddGlyphMutation {
  rotationOnly,
  missingFeature,
  extraCenterDot,
  accentColorDot,
  missingHexEdge,
}

/// Pure specification for one Odd-One-Out board, guaranteeing unmistakable difference.
class OddGlyphBoard {
  const OddGlyphBoard({
    required this.gridSize,
    required this.oddIndex,
    required this.glyphType,
    required this.glyphColor,
    required this.accentColor,
    required this.baseAngle,
    required this.oddAngle,
    required this.mutation,
  });

  final int gridSize;
  final int oddIndex;
  final OddGlyphType glyphType;
  final Color glyphColor;
  final Color accentColor;
  final double baseAngle;
  final double oddAngle;
  final OddGlyphMutation mutation;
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

  /// Pure board generator exposed for deterministic & invariant testing.
  static OddGlyphBoard generateBoardSpec({
    required int gridSize,
    required math.Random random,
  }) {
    final total = gridSize * gridSize;
    final oddIndex = random.nextInt(total);
    final glyphType =
        OddGlyphType.values[random.nextInt(OddGlyphType.values.length)];

    const palette = [
      AppColors.neonMint,
      AppColors.neonCyan,
      AppColors.neonRose,
      AppColors.neonGold,
      AppColors.neonViolet,
    ];
    final glyphColor = palette[random.nextInt(palette.length)];
    final Color accentColor = (glyphColor == AppColors.neonGold ||
            glyphColor == AppColors.neonRose)
        ? AppColors.neonCyan
        : (random.nextBool() ? AppColors.neonGold : AppColors.neonMagenta);

    final quarterTurns = random.nextInt(4);
    final baseAngle = quarterTurns * (math.pi / 2);

    // Pick allowed structural mutations; NEVER pick rotationOnly for symmetrical glyphs.
    final allowedMutations = switch (glyphType) {
      OddGlyphType.dotCluster => const [
          OddGlyphMutation.missingFeature,
          OddGlyphMutation.extraCenterDot,
          OddGlyphMutation.accentColorDot,
        ],
      OddGlyphType.splitHex => const [
          OddGlyphMutation.missingHexEdge,
          OddGlyphMutation.missingFeature,
          OddGlyphMutation.accentColorDot,
          OddGlyphMutation.extraCenterDot,
        ],
      OddGlyphType.lDotShape ||
      OddGlyphType.triangleTick ||
      OddGlyphType.notchedRing ||
      OddGlyphType.pacArc =>
        const [
          OddGlyphMutation.rotationOnly,
          OddGlyphMutation.missingFeature,
          OddGlyphMutation.accentColorDot,
          OddGlyphMutation.extraCenterDot,
        ],
    };

    final mutation = allowedMutations[random.nextInt(allowedMutations.length)];
    final deltaTurn = random.nextBool() ? 1 : 2;
    final oddAngle = mutation == OddGlyphMutation.rotationOnly
        ? ((quarterTurns + deltaTurn) % 4) * (math.pi / 2)
        : baseAngle;

    return OddGlyphBoard(
      gridSize: gridSize,
      oddIndex: oddIndex,
      glyphType: glyphType,
      glyphColor: glyphColor,
      accentColor: accentColor,
      baseAngle: baseAngle,
      oddAngle: oddAngle,
      mutation: mutation,
    );
  }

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
  late OddGlyphBoard _board;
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
    _board = OddOneOutScreen.generateBoardSpec(
      gridSize: _gridSize,
      random: _random,
    );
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

    if (index == _board.oddIndex) {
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

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _tickTimer?.cancel();
        _wrongFlashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('ODD ONE OUT')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: _started ? _buildActiveRush(progress) : _buildStartView(),
          ),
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
                  final isOdd = index == _board.oddIndex;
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
                          type: _board.glyphType,
                          color: _board.glyphColor,
                          accentColor: _board.accentColor,
                          angle: isOdd ? _board.oddAngle : _board.baseAngle,
                          mutation: isOdd ? _board.mutation : null,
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
          'Spot the single structurally altered or rotated glyph. (−1.5s per wrong tap)',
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
    required this.accentColor,
    required this.angle,
    required this.mutation,
  });

  final OddGlyphType type;
  final Color color;
  final Color accentColor;
  final double angle;
  final OddGlyphMutation? mutation;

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

    final accentFill = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;

    final isMissing = mutation == OddGlyphMutation.missingFeature;
    final hasExtraCenter = mutation == OddGlyphMutation.extraCenterDot;
    final hasAccentDot = mutation == OddGlyphMutation.accentColorDot;
    final isMissingHexEdge = mutation == OddGlyphMutation.missingHexEdge;

    switch (type) {
      case OddGlyphType.notchedRing:
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          0.38,
          2 * math.pi - 0.76,
          false,
          stroke,
        );
        if (!isMissing) {
          canvas.drawCircle(
            Offset(r * 0.36, 0),
            r * 0.2,
            hasAccentDot ? accentFill : fill,
          );
        }
        if (hasExtraCenter) {
          canvas.drawCircle(Offset(-r * 0.28, 0), r * 0.17, accentFill);
        }

      case OddGlyphType.lDotShape:
        final d = r * 0.56;
        final dotR = r * 0.21;
        canvas.drawCircle(Offset(-d, -d), dotR, fill);
        canvas.drawCircle(Offset(-d, 0), dotR, fill);
        canvas.drawCircle(Offset(-d, d), dotR, fill);
        if (!isMissing) {
          canvas.drawCircle(
            Offset(0.35 * r, d),
            dotR,
            hasAccentDot ? accentFill : fill,
          );
        }
        if (hasExtraCenter) {
          canvas.drawCircle(Offset(0.35 * r, -d), dotR, accentFill);
        }

      case OddGlyphType.triangleTick:
        final tri = Path()
          ..moveTo(0, -r * 0.85)
          ..lineTo(r * 0.78, r * 0.68)
          ..lineTo(-r * 0.78, r * 0.68)
          ..close();
        canvas.drawPath(tri, stroke);
        // External tick mark on the right side
        if (!isMissing) {
          canvas.drawLine(
            Offset(r * 0.38, -r * 0.08),
            Offset(r * 0.88, -r * 0.34),
            hasAccentDot ? (stroke..color = accentColor) : stroke,
          );
        }
        if (hasExtraCenter) {
          canvas.drawCircle(Offset(0, r * 0.18), r * 0.2, accentFill);
        }

      case OddGlyphType.pacArc:
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          0.55,
          math.pi * 1.45,
          true,
          stroke,
        );
        if (!isMissing) {
          canvas.drawCircle(
            Offset(-r * 0.15, -r * 0.42),
            r * 0.16,
            hasAccentDot ? accentFill : fill,
          );
        }
        if (hasExtraCenter) {
          canvas.drawCircle(Offset(r * 0.62, 0), r * 0.18, accentFill);
        }

      case OddGlyphType.dotCluster:
        // Symmetrical 2×2 4-dot square: ALWAYS altered structurally on odd tile.
        final d = r * 0.52;
        final dotR = r * 0.22;
        canvas.drawCircle(Offset(-d, -d), dotR, fill);
        canvas.drawCircle(Offset(d, -d), dotR, fill);
        canvas.drawCircle(Offset(-d, d), dotR, fill);
        if (!isMissing) {
          canvas.drawCircle(
            Offset(d, d),
            dotR,
            hasAccentDot ? accentFill : fill,
          );
        }
        if (hasExtraCenter) {
          canvas.drawCircle(Offset.zero, dotR * 0.95, accentFill);
        }

      case OddGlyphType.splitHex:
        final vertices = <Offset>[
          for (var i = 0; i < 6; i++)
            Offset(
              math.cos(i * math.pi / 3) * r,
              math.sin(i * math.pi / 3) * r,
            ),
        ];
        // Draw 6 hexagon edges individually so we can omit edge 0 cleanly
        for (var i = 0; i < 6; i++) {
          if (isMissingHexEdge && i == 0) continue;
          canvas.drawLine(vertices[i], vertices[(i + 1) % 6], stroke);
        }
        canvas.drawLine(Offset.zero, Offset(r * 0.78, 0), stroke);
        if (!isMissing) {
          canvas.drawLine(Offset.zero, Offset(0, -r * 0.78), stroke);
        }
        if (hasAccentDot || hasExtraCenter) {
          canvas.drawCircle(Offset.zero, r * 0.22, accentFill);
        }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter oldDelegate) {
    return oldDelegate.type != type ||
        oldDelegate.color != color ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.angle != angle ||
        oldDelegate.mutation != mutation;
  }
}
