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

enum _SwipeDir { left, right, up, down }

/// New Game 4: 2048 Number Merge — 4×4 sliding exponential merge with 1-step Undo.
class Game2048Screen extends StatefulWidget {
  const Game2048Screen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<Game2048Screen> createState() => _Game2048ScreenState();
}

class _Game2048ScreenState extends State<Game2048Screen> {
  static const int _gridSize = 4;

  final math.Random _rng = math.Random();
  Timer? _finishTimer;

  late List<int> _board; // length 16
  List<int>? _prevBoard;
  int _prevScore = 0;

  int _score = 0;
  bool _reached2048 = false;
  bool _gameOver = false;

  int get _maxTile => _board.reduce(math.max);

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    super.dispose();
  }

  void _startNewGame() {
    _finishTimer?.cancel();
    final board = List<int>.filled(_gridSize * _gridSize, 0);
    _spawnRandomTile(board);
    _spawnRandomTile(board);

    setState(() {
      _board = board;
      _prevBoard = null;
      _prevScore = 0;
      _score = 0;
      _reached2048 = false;
      _gameOver = false;
    });
  }

  void _spawnRandomTile(List<int> board) {
    final empties = [
      for (int i = 0; i < board.length; i++)
        if (board[i] == 0) i,
    ];
    if (empties.isEmpty) return;
    final idx = empties[_rng.nextInt(empties.length)];
    board[idx] = _rng.nextDouble() < 0.9 ? 2 : 4;
  }

  void _undo() {
    if (_prevBoard == null || _gameOver) return;
    widget.feedback.selection();
    setState(() {
      _board = List<int>.from(_prevBoard!);
      _score = _prevScore;
      _prevBoard = null;
    });
  }

  void _handleSwipe(_SwipeDir dir) {
    if (_gameOver) return;

    final nextBoard = List<int>.from(_board);
    int addedScore = 0;
    bool moved = false;

    List<int> slideAndMergeLine(List<int> line) {
      final nonZero = line.where((v) => v != 0).toList();
      final merged = <int>[];
      int i = 0;
      while (i < nonZero.length) {
        if (i + 1 < nonZero.length && nonZero[i] == nonZero[i + 1]) {
          final sum = nonZero[i] * 2;
          merged.add(sum);
          addedScore += sum;
          i += 2;
        } else {
          merged.add(nonZero[i]);
          i += 1;
        }
      }
      while (merged.length < _gridSize) {
        merged.add(0);
      }
      return merged;
    }

    for (int lineIdx = 0; lineIdx < _gridSize; lineIdx++) {
      final indices = switch (dir) {
        _SwipeDir.left => [for (int c = 0; c < _gridSize; c++) lineIdx * _gridSize + c],
        _SwipeDir.right => [for (int c = _gridSize - 1; c >= 0; c--) lineIdx * _gridSize + c],
        _SwipeDir.up => [for (int r = 0; r < _gridSize; r++) r * _gridSize + lineIdx],
        _SwipeDir.down => [for (int r = _gridSize - 1; r >= 0; r--) r * _gridSize + lineIdx],
      };

      final original = [for (final idx in indices) nextBoard[idx]];
      final updated = slideAndMergeLine(original);

      for (int k = 0; k < _gridSize; k++) {
        if (original[k] != updated[k]) moved = true;
        nextBoard[indices[k]] = updated[k];
      }
    }

    if (!moved) return;

    final prevSnapshot = List<int>.from(_board);
    final prevScoreSnapshot = _score;
    _spawnRandomTile(nextBoard);

    final nextScore = _score + addedScore;
    final hit2048 = !_reached2048 && nextBoard.any((v) => v >= 2048);

    if (hit2048) {
      widget.feedback.newBest();
    } else {
      widget.feedback.tap();
    }

    setState(() {
      _prevBoard = prevSnapshot;
      _prevScore = prevScoreSnapshot;
      _board = nextBoard;
      _score = nextScore;
      if (hit2048) _reached2048 = true;
    });

    if (!_hasValidMoves(nextBoard)) {
      _endGame();
    }
  }

  bool _hasValidMoves(List<int> board) {
    if (board.contains(0)) return true;
    for (int r = 0; r < _gridSize; r++) {
      for (int c = 0; c < _gridSize; c++) {
        final v = board[r * _gridSize + c];
        if (c + 1 < _gridSize && board[r * _gridSize + c + 1] == v) return true;
        if (r + 1 < _gridSize && board[(r + 1) * _gridSize + c] == v) return true;
      }
    }
    return false;
  }

  void _endGame() {
    if (_gameOver) return;
    widget.feedback.error();
    setState(() => _gameOver = true);

    _finishTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      ResultScreen.completeAndNavigate(
        context: context,
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        gameType: GameType.game2048,
        score: _score.toDouble(),
        details: {
          'Total Score': '$_score pts',
          'Highest Tile': '$_maxTile',
          '2048 Reached': _reached2048 ? 'YES' : 'NO',
        },
        replayBuilder: (_) => Game2048Screen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      );
    });
  }

  Color _tileColor(int val) {
    return switch (val) {
      0 => AppColors.surfaceElevated,
      2 => const Color(0xFF1E293B),
      4 => const Color(0xFF28354E),
      8 => AppColors.neonCyan,
      16 => AppColors.neonMint,
      32 => AppColors.neonGold,
      64 => AppColors.neonOrange,
      128 => AppColors.neonMagenta,
      256 => AppColors.neonViolet,
      512 => AppColors.neonSky,
      1024 => AppColors.neonRose,
      _ => AppColors.neonLime,
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.game2048);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () => _finishTimer?.cancel(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('2048 MERGE'),
          actions: [
            IconButton(
              key: const ValueKey('g2048_undo_btn'),
              tooltip: 'Undo 1 Step',
              onPressed: _prevBoard != null && !_gameOver ? _undo : null,
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: 'New Game',
              onPressed: () {
                widget.feedback.tap();
                _startNewGame();
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    _ScoreBox(label: 'SCORE', value: '$_score', color: accent),
                    const SizedBox(width: 10),
                    _ScoreBox(
                      label: 'MAX TILE',
                      value: '$_maxTile',
                      color: AppColors.neonCyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('g2048_finish_btn'),
                        onPressed: _score > 0 && !_gameOver ? _endGame : null,
                        child: const Text('FINISH'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: GestureDetector(
                        key: const ValueKey('g2048_board'),
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v.abs() < 60) return;
                          _handleSwipe(v > 0 ? _SwipeDir.right : _SwipeDir.left);
                        },
                        onVerticalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v.abs() < 60) return;
                          _handleSwipe(v > 0 ? _SwipeDir.down : _SwipeDir.up);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _gameOver
                                  ? AppColors.neonMagenta
                                  : accent.withValues(alpha: 0.55),
                              width: 2,
                            ),
                          ),
                          child: GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: 16,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                            itemBuilder: (context, idx) {
                              final val = _board[idx];
                              final bg = _tileColor(val);
                              final darkText = val >= 8;

                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: val == 0
                                        ? AppColors.border.withValues(alpha: 0.45)
                                        : Colors.white.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Center(
                                  child: val == 0
                                      ? const SizedBox.shrink()
                                      : FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: Text(
                                              '$val',
                                              style: AppTypography.mono(
                                                fontSize: val >= 1024 ? 18 : 24,
                                                color: darkText
                                                    ? AppColors.background
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Swipe horizontally or vertically to merge matching tiles toward 2048',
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

class _ScoreBox extends StatelessWidget {
  const _ScoreBox({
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
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: AppTypography.mono(
                fontSize: 10,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              value,
              style: AppTypography.mono(fontSize: 16, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
