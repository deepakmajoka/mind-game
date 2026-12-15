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

/// Axis-aligned 3D integer brick box `[x0, x1) x [y0, y1) x [z0, z1)`.
class _Brick3D {
  const _Brick3D({
    required this.id,
    required this.x0,
    required this.y0,
    required this.z0,
    required this.x1,
    required this.y1,
    required this.z1,
    this.label,
  });

  final int id;
  final int x0;
  final int y0;
  final int z0;
  final int x1;
  final int y1;
  final int z1;
  final String? label;

  _Brick3D copyWith({String? label}) {
    return _Brick3D(
      id: id,
      x0: x0,
      y0: y0,
      z0: z0,
      x1: x1,
      y1: y1,
      z1: z1,
      label: label ?? this.label,
    );
  }
}

class _BrickPuzzle {
  const _BrickPuzzle({
    required this.bricks,
    required this.targetLabel,
    required this.targetTouchCount,
    required this.options,
  });

  final List<_Brick3D> bricks;
  final String targetLabel;
  final int targetTouchCount;
  final List<int> options;
}

/// Railway CBAT Battery 3: Depth Perception — 3D Isometric Brick Test (45s).
class PsychoBrickScreen extends StatefulWidget {
  const PsychoBrickScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<PsychoBrickScreen> createState() => _PsychoBrickScreenState();
}

class _PsychoBrickScreenState extends State<PsychoBrickScreen> {
  static const double _durationSeconds = 45.0;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _flashTimer;

  bool _started = false;
  bool _finishing = false;
  int _correct = 0;
  int _wrong = 0;
  double _remainingSeconds = _durationSeconds;
  bool? _lastWasCorrect;

  late _BrickPuzzle _puzzle;

  @override
  void initState() {
    super.initState();
    _puzzle = _generatePuzzle();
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
    _correct = 0;
    _wrong = 0;
    _remainingSeconds = _durationSeconds;
    _puzzle = _generatePuzzle();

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

  _BrickPuzzle _generatePuzzle() {
    const gridW = 4;
    const gridD = 4;
    const maxLayers = 4;
    final targetCount = 8 + _random.nextInt(5); // 8..12 bricks

    // Track occupancy grid: grid[z][y][x] = brickId (-1 = empty)
    final grid = List.generate(
      maxLayers,
      (_) => List.generate(gridD, (_) => List<int>.filled(gridW, -1)),
    );

    final rawBricks = <_Brick3D>[];
    var attempts = 0;

    while (rawBricks.length < targetCount && attempts < 250) {
      attempts++;
      final z = rawBricks.length < 4 ? 0 : _random.nextInt(maxLayers);

      // Prefer 2x1, 1x2, and 1x1 rectangular bricks.
      final shapes = [(2, 1), (1, 2), (1, 1), (2, 1), (1, 2)];
      final (dx, dy) = shapes[_random.nextInt(shapes.length)];
      final x0 = _random.nextInt(gridW - dx + 1);
      final y0 = _random.nextInt(gridD - dy + 1);

      // Check empty space at z and full support at z - 1.
      var valid = true;
      for (var y = y0; y < y0 + dy && valid; y++) {
        for (var x = x0; x < x0 + dx; x++) {
          if (grid[z][y][x] != -1) {
            valid = false;
            break;
          }
          if (z > 0 && grid[z - 1][y][x] == -1) {
            valid = false;
            break;
          }
        }
      }
      if (!valid) continue;

      final id = rawBricks.length;
      for (var y = y0; y < y0 + dy; y++) {
        for (var x = x0; x < x0 + dx; x++) {
          grid[z][y][x] = id;
        }
      }

      rawBricks.add(
        _Brick3D(
          id: id,
          x0: x0,
          y0: y0,
          z0: z,
          x1: x0 + dx,
          y1: y0 + dy,
          z1: z + 1,
        ),
      );
    }

    // Topological painter's order back-to-front so isometric faces never glitch.
    final sorted = _sortBackToFront(rawBricks);

    // Pick 5 visible bricks (those with open top or front faces) for labels A..E.
    final visibleCandidates = sorted.where((b) {
      final hasOpenTop = _isTopExposed(b, grid, maxLayers);
      final hasOpenFrontX = b.x1 == gridW ||
          _isFaceExposedX(b, grid);
      final hasOpenFrontY = b.y1 == gridD ||
          _isFaceExposedY(b, grid);
      final touches = _countTouchingBricks(b, sorted);
      return (hasOpenTop || hasOpenFrontX || hasOpenFrontY) &&
          touches >= 1 &&
          touches <= 5;
    }).toList();

    final pool = visibleCandidates.length >= 5
        ? (List<_Brick3D>.from(visibleCandidates)..shuffle(_random)).take(5).toList()
        : (List<_Brick3D>.from(sorted)..shuffle(_random)).take(5).toList();

    final labelById = <int, String>{};
    for (var i = 0; i < pool.length; i++) {
      labelById[pool[i].id] = String.fromCharCode(65 + i);
    }

    final labeledBricks = sorted
        .map((b) => labelById.containsKey(b.id)
            ? b.copyWith(label: labelById[b.id])
            : b)
        .toList();

    final labeledChoices = labeledBricks
        .where((b) => b.label != null)
        .where((b) {
          final c = _countTouchingBricks(b, labeledBricks);
          return c >= 1 && c <= 5;
        })
        .toList();

    final targetBrick = labeledChoices.isNotEmpty
        ? labeledChoices[_random.nextInt(labeledChoices.length)]
        : labeledBricks.firstWhere((b) => b.label != null);

    final touchCount = _countTouchingBricks(targetBrick, labeledBricks);
    final optionSet = <int>{touchCount};
    final candidates = [1, 2, 3, 4, 5, 6]..shuffle(_random);
    for (final c in candidates) {
      if (optionSet.length >= 4) break;
      optionSet.add(c);
    }
    final options = optionSet.toList()..sort();

    return _BrickPuzzle(
      bricks: labeledBricks,
      targetLabel: targetBrick.label!,
      targetTouchCount: touchCount,
      options: options,
    );
  }

  static bool _isTopExposed(
    _Brick3D b,
    List<List<List<int>>> grid,
    int maxLayers,
  ) {
    if (b.z1 >= maxLayers) return true;
    for (var y = b.y0; y < b.y1; y++) {
      for (var x = b.x0; x < b.x1; x++) {
        if (grid[b.z1][y][x] == -1) return true;
      }
    }
    return false;
  }

  static bool _isFaceExposedX(_Brick3D b, List<List<List<int>>> grid) {
    for (var y = b.y0; y < b.y1; y++) {
      if (grid[b.z0][y][b.x1] == -1) return true;
    }
    return false;
  }

  static bool _isFaceExposedY(_Brick3D b, List<List<List<int>>> grid) {
    for (var x = b.x0; x < b.x1; x++) {
      if (grid[b.z0][b.y1][x] == -1) return true;
    }
    return false;
  }

  /// Exact 3D AABB face-to-face contact count.
  static int _countTouchingBricks(_Brick3D target, List<_Brick3D> all) {
    var count = 0;
    for (final other in all) {
      if (other.id == target.id) continue;
      if (_bricksTouchByFace(target, other)) {
        count++;
      }
    }
    return count;
  }

  static bool _bricksTouchByFace(_Brick3D a, _Brick3D b) {
    final overlapX = math.min(a.x1, b.x1) - math.max(a.x0, b.x0);
    final overlapY = math.min(a.y1, b.y1) - math.max(a.y0, b.y0);
    final overlapZ = math.min(a.z1, b.z1) - math.max(a.z0, b.z0);

    final touchX = (a.x1 == b.x0 || b.x1 == a.x0) && overlapY > 0 && overlapZ > 0;
    final touchY = (a.y1 == b.y0 || b.y1 == a.y0) && overlapX > 0 && overlapZ > 0;
    final touchZ = (a.z1 == b.z0 || b.z1 == a.z0) && overlapX > 0 && overlapY > 0;

    return touchX || touchY || touchZ;
  }

  /// Topological depth sort so every brick renders behind bricks closer to viewer.
  static List<_Brick3D> _sortBackToFront(List<_Brick3D> bricks) {
    final remaining = List<_Brick3D>.from(bricks);
    final result = <_Brick3D>[];

    while (remaining.isNotEmpty) {
      var pickedIdx = 0;
      for (var i = 0; i < remaining.length; i++) {
        final cand = remaining[i];
        var hasBehind = false;
        for (var j = 0; j < remaining.length; j++) {
          if (i == j) continue;
          final other = remaining[j];
          // `other` must be drawn BEFORE `cand` if `other` is strictly behind on any axis.
          if (other.x1 <= cand.x0 || other.y1 <= cand.y0 || other.z1 <= cand.z0) {
            // Check if `cand` is NOT strictly behind `other` on another axis.
            final candBehind =
                cand.x1 <= other.x0 || cand.y1 <= other.y0 || cand.z1 <= other.z0;
            if (!candBehind) {
              hasBehind = true;
              break;
            }
          }
        }
        if (!hasBehind) {
          pickedIdx = i;
          break;
        }
      }
      result.add(remaining.removeAt(pickedIdx));
    }
    return result;
  }

  void _onAnswerTap(int selected) {
    if (!_started || _finishing) return;

    final isCorrect = selected == _puzzle.targetTouchCount;
    if (isCorrect) {
      _correct++;
      widget.feedback.tap();
    } else {
      _wrong++;
      widget.feedback.error();
    }

    _flashTimer?.cancel();
    setState(() {
      _lastWasCorrect = isCorrect;
      _puzzle = _generatePuzzle();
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
      gameType: GameType.psychoBrick,
      score: _correct.toDouble(),
      details: {
        'Correct': '$_correct / $total',
        'Accuracy': '$accuracy%',
        'Wrong': '$_wrong',
        'Battery': 'CBAT #3',
      },
      replayBuilder: (_) => PsychoBrickScreen(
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
        appBar: AppBar(title: const Text('3D BRICK DEPTH')),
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
            _MetricCard(
              label: 'TIME',
              value: '${_remainingSeconds.toStringAsFixed(1)}s',
              color: _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _MetricCard(
              label: 'SCORE',
              value: '$_correct',
              color: AppColors.neonOrange,
            ),
            const SizedBox(width: 8),
            _MetricCard(
              label: 'TARGET',
              value: 'BRICK ${_puzzle.targetLabel}',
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
                  : AppColors.neonOrange,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _lastWasCorrect == null
                    ? AppColors.neonOrange.withValues(alpha: 0.45)
                    : _lastWasCorrect!
                        ? AppColors.neonMint
                        : AppColors.neonMagenta,
                width: 2,
              ),
            ),
            child: Column(
              children: [
                Expanded(
                  child: SizedBox.expand(
                    child: CustomPaint(
                      painter: _IsometricBrickPainter(
                        bricks: _puzzle.bricks,
                        highlightLabel: _puzzle.targetLabel,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'How many bricks touch Brick ${_puzzle.targetLabel}?',
                  textAlign: TextAlign.center,
                  style: AppTypography.display(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < _puzzle.options.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: AppColors.surfaceElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: AppColors.neonOrange.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _onAnswerTap(_puzzle.options[i]),
                      child: Center(
                        child: Text(
                          '${_puzzle.options[i]}',
                          style: AppTypography.mono(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.neonOrange,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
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
              color: AppColors.neonOrange.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.view_in_ar_rounded,
                size: 56,
                color: AppColors.neonOrange,
              ),
              const SizedBox(height: 14),
              Text(
                'CBAT Battery #3: 3D Brick Test',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Inspect the 3D isometric brick stack and count how many bricks share a touching face with the highlighted target brick.',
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
                    backgroundColor: AppColors.neonOrange,
                    foregroundColor: AppColors.background,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 45s TEST'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IsometricBrickPainter extends CustomPainter {
  const _IsometricBrickPainter({
    required this.bricks,
    required this.highlightLabel,
  });

  final List<_Brick3D> bricks;
  final String highlightLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide * 0.115;
    final isoW = unit * 0.88;
    final isoH = unit * 0.48;
    final isoZ = unit * 0.72;

    Offset project(num x, num y, num z) {
      return Offset(
        (x - y) * isoW,
        (x + y) * isoH - z * isoZ,
      );
    }

    // Center the entire stack cleanly inside the available canvas.
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (final b in bricks) {
      for (final x in [b.x0, b.x1]) {
        for (final y in [b.y0, b.y1]) {
          for (final z in [b.z0, b.z1]) {
            final p = project(x, y, z);
            minX = math.min(minX, p.dx);
            maxX = math.max(maxX, p.dx);
            minY = math.min(minY, p.dy);
            maxY = math.max(maxY, p.dy);
          }
        }
      }
    }

    final offset = Offset(
      size.width / 2 - (minX + maxX) / 2,
      size.height / 2 - (minY + maxY) / 2,
    );

    Offset pt(num x, num y, num z) => project(x, y, z) + offset;

    for (final b in bricks) {
      final isTarget = b.label == highlightLabel;

      final topFill = isTarget
          ? const Color(0xFF00F0FF)
          : const Color(0xFF334466);
      final leftFill = isTarget
          ? const Color(0xFF00B4C8)
          : const Color(0xFF23304A);
      final rightFill = isTarget
          ? const Color(0xFF008399)
          : const Color(0xFF182136);
      final edgeColor = isTarget ? AppColors.textPrimary : AppColors.neonOrange.withValues(alpha: 0.65);

      // Top face (z = z1)
      final topPath = Path()
        ..addPolygon([
          pt(b.x0, b.y0, b.z1),
          pt(b.x1, b.y0, b.z1),
          pt(b.x1, b.y1, b.z1),
          pt(b.x0, b.y1, b.z1),
        ], true);

      // Left-front face (y = y1)
      final leftPath = Path()
        ..addPolygon([
          pt(b.x0, b.y1, b.z1),
          pt(b.x1, b.y1, b.z1),
          pt(b.x1, b.y1, b.z0),
          pt(b.x0, b.y1, b.z0),
        ], true);

      // Right-front face (x = x1)
      final rightPath = Path()
        ..addPolygon([
          pt(b.x1, b.y0, b.z1),
          pt(b.x1, b.y1, b.z1),
          pt(b.x1, b.y1, b.z0),
          pt(b.x1, b.y0, b.z0),
        ], true);

      canvas.drawPath(topPath, Paint()..color = topFill);
      canvas.drawPath(leftPath, Paint()..color = leftFill);
      canvas.drawPath(rightPath, Paint()..color = rightFill);

      final stroke = Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isTarget ? 2.2 : 1.3
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(topPath, stroke);
      canvas.drawPath(leftPath, stroke);
      canvas.drawPath(rightPath, stroke);

      if (b.label != null) {
        final topCenter = pt(
          (b.x0 + b.x1) / 2,
          (b.y0 + b.y1) / 2,
          b.z1,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: b.label,
            style: AppTypography.mono(
              fontSize: unit * 0.44,
              fontWeight: FontWeight.w900,
              color: isTarget ? AppColors.background : AppColors.neonGold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, topCenter - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IsometricBrickPainter oldDelegate) => true;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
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
                fontSize: 14,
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
