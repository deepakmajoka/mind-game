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

enum _MazeStage {
  standard(13, 17, '13×17'),
  expert(17, 23, '17×23');

  const _MazeStage(this.cols, this.rows, this.label);
  final int cols;
  final int rows;
  final String label;
}

class _MazeCell {
  _MazeCell(this.x, this.y);

  final int x;
  final int y;
  bool top = true;
  bool right = true;
  bool bottom = true;
  bool left = true;
  bool visited = false;
}

/// New Game 5: Neon Maze Runner — DFS procedural maze with drag, swipe-to-slide, & Fog of War.
class MazeRunnerScreen extends StatefulWidget {
  const MazeRunnerScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<MazeRunnerScreen> createState() => _MazeRunnerScreenState();
}

class _MazeRunnerScreenState extends State<MazeRunnerScreen> {
  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _clockTimer;
  Timer? _finishTimer;

  _MazeStage _stage = _MazeStage.standard;
  bool _fogOfWar = false;
  bool _solved = false;
  int _steps = 0;

  late List<List<_MazeCell>> _grid;
  math.Point<int> _player = const math.Point(0, 0);
  final List<math.Point<int>> _trail = [const math.Point(0, 0)];

  @override
  void initState() {
    super.initState();
    _generateMaze(_stage);
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _clockTimer?.cancel();
    _finishTimer?.cancel();
    _stopwatch.stop();
  }

  void _generateMaze(_MazeStage stage) {
    _stopTimers();
    _stopwatch.reset();

    final grid = List.generate(
      stage.rows,
      (y) => List.generate(stage.cols, (x) => _MazeCell(x, y)),
    );

    // Iterative recursive backtracker DFS so deep 17×23 stacks never overflow.
    final stack = <_MazeCell>[grid[0][0]..visited = true];
    while (stack.isNotEmpty) {
      final curr = stack.last;
      final neighbors = <(_MazeCell cell, int dir)>[];

      if (curr.y > 0 && !grid[curr.y - 1][curr.x].visited) {
        neighbors.add((grid[curr.y - 1][curr.x], 0)); // up
      }
      if (curr.x + 1 < stage.cols && !grid[curr.y][curr.x + 1].visited) {
        neighbors.add((grid[curr.y][curr.x + 1], 1)); // right
      }
      if (curr.y + 1 < stage.rows && !grid[curr.y + 1][curr.x].visited) {
        neighbors.add((grid[curr.y + 1][curr.x], 2)); // down
      }
      if (curr.x > 0 && !grid[curr.y][curr.x - 1].visited) {
        neighbors.add((grid[curr.y][curr.x - 1], 3)); // left
      }

      if (neighbors.isEmpty) {
        stack.removeLast();
        continue;
      }

      final pick = neighbors[_rng.nextInt(neighbors.length)];
      final next = pick.$1;
      switch (pick.$2) {
        case 0:
          curr.top = false;
          next.bottom = false;
        case 1:
          curr.right = false;
          next.left = false;
        case 2:
          curr.bottom = false;
          next.top = false;
        case 3:
          curr.left = false;
          next.right = false;
      }
      next.visited = true;
      stack.add(next);
    }

    setState(() {
      _stage = stage;
      _grid = grid;
      _player = const math.Point(0, 0);
      _trail
        ..clear()
        ..add(_player);
      _steps = 0;
      _solved = false;
    });
  }

  void _ensureClockStarted() {
    if (_stopwatch.isRunning) return;
    _stopwatch.start();
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _solved) return;
      setState(() {});
    });
  }

  bool _canMove(int x, int y, int dx, int dy) {
    final cell = _grid[y][x];
    if (dx == 1 && !cell.right && x + 1 < _stage.cols) return true;
    if (dx == -1 && !cell.left && x > 0) return true;
    if (dy == 1 && !cell.bottom && y + 1 < _stage.rows) return true;
    if (dy == -1 && !cell.top && y > 0) return true;
    return false;
  }

  int _openExitsCount(int x, int y) {
    final cell = _grid[y][x];
    int exits = 0;
    if (!cell.top) exits++;
    if (!cell.right) exits++;
    if (!cell.bottom) exits++;
    if (!cell.left) exits++;
    return exits;
  }

  bool _tryStep(int dx, int dy) {
    if (_solved) return false;
    if (!_canMove(_player.x, _player.y, dx, dy)) return false;

    _ensureClockStarted();
    final next = math.Point(_player.x + dx, _player.y + dy);
    setState(() {
      _player = next;
      _steps++;
      if (_trail.length >= 2 && _trail[_trail.length - 2] == next) {
        _trail.removeLast();
      } else {
        _trail.add(next);
      }
    });

    if (next.x == _stage.cols - 1 && next.y == _stage.rows - 1) {
      _onReachedExit();
    }
    return true;
  }

  void _slideToJunction(int dx, int dy) {
    if (_solved) return;
    if (!_tryStep(dx, dy)) return;
    widget.feedback.tap();

    // Slide along open corridor until hitting a wall, junction (>2 exits), or EXIT.
    for (int guard = 0; guard < 32; guard++) {
      if (_solved) break;
      final exits = _openExitsCount(_player.x, _player.y);
      if (exits != 2) break;
      if (!_tryStep(dx, dy)) break;
    }
  }

  void _handleDragUpdate(Offset localPos, Size canvasSize) {
    if (_solved || canvasSize.width <= 0 || canvasSize.height <= 0) return;

    final cellW = canvasSize.width / _stage.cols;
    final cellH = canvasSize.height / _stage.rows;
    final targetX = (localPos.dx / cellW).floor().clamp(0, _stage.cols - 1);
    final targetY = (localPos.dy / cellH).floor().clamp(0, _stage.rows - 1);

    // Walk step-by-step greedily toward finger without ever crossing a wall.
    for (int guard = 0; guard < 8; guard++) {
      if (_solved || (_player.x == targetX && _player.y == targetY)) break;
      final dx = (targetX - _player.x).sign;
      final dy = (targetY - _player.y).sign;

      bool moved = false;
      if ((targetX - _player.x).abs() >= (targetY - _player.y).abs()) {
        if (dx != 0) moved = _tryStep(dx, 0);
        if (!moved && dy != 0) moved = _tryStep(0, dy);
      } else {
        if (dy != 0) moved = _tryStep(0, dy);
        if (!moved && dx != 0) moved = _tryStep(dx, 0);
      }
      if (!moved) break;
    }
  }

  void _onReachedExit() {
    if (_solved) return;
    _stopwatch.stop();
    _clockTimer?.cancel();
    widget.feedback.success();
    setState(() => _solved = true);

    final elapsedSeconds = (_stopwatch.elapsedMilliseconds / 1000.0).clamp(0.1, 9999.0);
    _finishTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      ResultScreen.completeAndNavigate(
        context: context,
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        gameType: GameType.mazeRunner,
        score: elapsedSeconds,
        details: {
          'Maze': _stage.label,
          'Fog of War': _fogOfWar ? 'ON' : 'OFF',
          'Steps': '$_steps',
          'Time': '${elapsedSeconds.toStringAsFixed(1)} s',
        },
        replayBuilder: (_) => MazeRunnerScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.mazeRunner);
    final elapsedStr = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('NEON MAZE RUNNER'),
          actions: [
            IconButton(
              tooltip: 'New Maze',
              onPressed: () {
                widget.feedback.tap();
                _generateMaze(_stage);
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
                // Stage & Fog of War bar
                Row(
                  children: [
                    for (final st in _MazeStage.values) ...[
                      if (st != _MazeStage.standard) const SizedBox(width: 6),
                      GestureDetector(
                        key: ValueKey('maze_stage_${st.name}'),
                        onTap: () {
                          if (_stage != st) {
                            widget.feedback.selection();
                            _generateMaze(st);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _stage == st
                                ? accent.withValues(alpha: 0.2)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _stage == st ? accent : AppColors.border,
                            ),
                          ),
                          child: Text(
                            st.label,
                            style: AppTypography.mono(
                              fontSize: 11.5,
                              color: _stage == st ? accent : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    GestureDetector(
                      key: const ValueKey('maze_fog_toggle'),
                      onTap: () {
                        widget.feedback.selection();
                        setState(() => _fogOfWar = !_fogOfWar);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _fogOfWar
                              ? AppColors.neonViolet.withValues(alpha: 0.22)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _fogOfWar ? AppColors.neonViolet : AppColors.border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _fogOfWar
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 14,
                              color: _fogOfWar
                                  ? AppColors.neonViolet
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'FOG',
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: _fogOfWar
                                    ? AppColors.neonViolet
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: _stage.cols / _stage.rows,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _solved ? AppColors.neonMint : accent.withValues(alpha: 0.6),
                            width: 2,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final canvasSize = Size(
                              constraints.maxWidth,
                              constraints.maxHeight,
                            );
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanUpdate: (d) =>
                                  _handleDragUpdate(d.localPosition, canvasSize),
                              onPanEnd: (details) {
                                final v = details.velocity.pixelsPerSecond;
                                if (v.distance > 340) {
                                  if (v.dx.abs() > v.dy.abs()) {
                                    _slideToJunction(v.dx > 0 ? 1 : -1, 0);
                                  } else {
                                    _slideToJunction(0, v.dy > 0 ? 1 : -1);
                                  }
                                }
                              },
                              child: CustomPaint(
                                size: canvasSize,
                                painter: _MazePainter(
                                  grid: _grid,
                                  cols: _stage.cols,
                                  rows: _stage.rows,
                                  player: _player,
                                  trail: _trail,
                                  fogOfWar: _fogOfWar,
                                  accent: accent,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Drag finger along corridors or flick-swipe to slide from START to EXIT',
                  textAlign: TextAlign.center,
                  style: AppTypography.mono(
                    fontSize: 11,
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

class _MazePainter extends CustomPainter {
  _MazePainter({
    required this.grid,
    required this.cols,
    required this.rows,
    required this.player,
    required this.trail,
    required this.fogOfWar,
    required this.accent,
  });

  final List<List<_MazeCell>> grid;
  final int cols;
  final int rows;
  final math.Point<int> player;
  final List<math.Point<int>> trail;
  final bool fogOfWar;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / cols;
    final cellH = size.height / rows;

    // Breadcrumb trail
    if (trail.length > 1) {
      final path = Path();
      path.moveTo((trail[0].x + 0.5) * cellW, (trail[0].y + 0.5) * cellH);
      for (int i = 1; i < trail.length; i++) {
        path.lineTo((trail[i].x + 0.5) * cellW, (trail[i].y + 0.5) * cellH);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.neonCyan.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.min(cellW, cellH) * 0.28
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // EXIT portal at bottom-right
    final exitCenter = Offset((cols - 0.5) * cellW, (rows - 0.5) * cellH);
    final exitRadius = math.min(cellW, cellH) * 0.36;
    canvas.drawCircle(
      exitCenter,
      exitRadius * 1.25,
      Paint()..color = AppColors.neonGold.withValues(alpha: 0.26),
    );
    canvas.drawCircle(
      exitCenter,
      exitRadius,
      Paint()..color = AppColors.neonGold,
    );

    // Maze walls
    final wallPaint = Paint()
      ..color = accent.withValues(alpha: 0.85)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < cols; x++) {
        final cell = grid[y][x];
        final x0 = x * cellW;
        final y0 = y * cellH;
        final x1 = x0 + cellW;
        final y1 = y0 + cellH;

        if (cell.top) canvas.drawLine(Offset(x0, y0), Offset(x1, y0), wallPaint);
        if (cell.right) canvas.drawLine(Offset(x1, y0), Offset(x1, y1), wallPaint);
        if (cell.bottom) canvas.drawLine(Offset(x0, y1), Offset(x1, y1), wallPaint);
        if (cell.left) canvas.drawLine(Offset(x0, y0), Offset(x0, y1), wallPaint);
      }
    }

    // Player orb
    final playerCenter = Offset((player.x + 0.5) * cellW, (player.y + 0.5) * cellH);
    final playerRadius = math.min(cellW, cellH) * 0.34;

    if (fogOfWar) {
      final spotlightRadius = math.min(cellW, cellH) * 2.8;
      final maskPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.transparent,
            Colors.transparent,
            AppColors.background.withValues(alpha: 0.96),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(
          Rect.fromCircle(center: playerCenter, radius: spotlightRadius),
        );
      canvas.drawRect(Offset.zero & size, maskPaint);

      // Re-draw subtle EXIT beacon hint through fog
      canvas.drawCircle(
        exitCenter,
        exitRadius * 0.7,
        Paint()..color = AppColors.neonGold.withValues(alpha: 0.55),
      );
    }

    canvas.drawCircle(
      playerCenter,
      playerRadius * 1.35,
      Paint()..color = AppColors.neonCyan.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      playerCenter,
      playerRadius,
      Paint()..color = AppColors.neonCyan,
    );
  }

  @override
  bool shouldRepaint(covariant _MazePainter oldDelegate) => true;
}
