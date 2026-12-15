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

enum _NonogramMark { empty, filled, crossed }

/// New Game 3: Nonogram Picture Cross — 5×5 logical clue deduction grid with 3 lives.
class NonogramScreen extends StatefulWidget {
  const NonogramScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  static const int _gridSize = 5;
  static const int _maxLives = 3;

  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _clockTimer;
  Timer? _errorTimer;
  Timer? _finishTimer;

  late List<bool> _solution;
  late List<_NonogramMark> _board;
  late List<List<int>> _rowClues;
  late List<List<int>> _colClues;

  bool _crossMode = false;
  int _lives = _maxLives;
  int? _errorIndex;
  bool _gameOver = false;
  bool _solved = false;
  bool _adShownForRun = false;

  int get _targetCount => _solution.where((e) => e).length;
  int get _filledCorrectCount => [
        for (int i = 0; i < _board.length; i++)
          if (_solution[i] && _board[i] == _NonogramMark.filled) i,
      ].length;

  @override
  void initState() {
    super.initState();
    _generatePuzzle();
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _clockTimer?.cancel();
    _errorTimer?.cancel();
    _finishTimer?.cancel();
    _stopwatch.stop();
  }

  void _generatePuzzle() {
    _stopTimers();
    _stopwatch.reset();

    // Generate solvable 5×5 pattern with 12..17 filled cells
    final total = _gridSize * _gridSize;
    final fillCount = 12 + _rng.nextInt(6); // 12..17
    final indices = List<int>.generate(total, (i) => i)..shuffle(_rng);
    final sol = List<bool>.filled(total, false);
    for (int i = 0; i < fillCount; i++) {
      sol[indices[i]] = true;
    }

    final rClues = <List<int>>[];
    for (int r = 0; r < _gridSize; r++) {
      final line = [for (int c = 0; c < _gridSize; c++) sol[r * _gridSize + c]];
      rClues.add(_computeClue(line));
    }

    final cClues = <List<int>>[];
    for (int c = 0; c < _gridSize; c++) {
      final line = [for (int r = 0; r < _gridSize; r++) sol[r * _gridSize + c]];
      cClues.add(_computeClue(line));
    }

    setState(() {
      _solution = sol;
      _board = List<_NonogramMark>.filled(total, _NonogramMark.empty);
      _rowClues = rClues;
      _colClues = cClues;
      _crossMode = false;
      _lives = _maxLives;
      _errorIndex = null;
      _gameOver = false;
      _solved = false;
      _adShownForRun = false;
    });
  }

  List<int> _computeClue(List<bool> line) {
    final runs = <int>[];
    int current = 0;
    for (final v in line) {
      if (v) {
        current++;
      } else if (current > 0) {
        runs.add(current);
        current = 0;
      }
    }
    if (current > 0) runs.add(current);
    return runs.isEmpty ? [0] : runs;
  }

  void _ensureClockStarted() {
    if (_stopwatch.isRunning) return;
    _stopwatch.start();
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _solved || _gameOver) return;
      setState(() {});
    });
  }

  void _onCellTap(int idx) {
    if (_solved || _gameOver) return;
    if (_board[idx] == _NonogramMark.filled) return;

    _ensureClockStarted();

    if (_crossMode) {
      widget.feedback.selection();
      setState(() {
        _board[idx] = _board[idx] == _NonogramMark.crossed
            ? _NonogramMark.empty
            : _NonogramMark.crossed;
      });
      return;
    }

    if (_solution[idx]) {
      widget.feedback.tap();
      setState(() {
        _board[idx] = _NonogramMark.filled;
      });

      if (_filledCorrectCount >= _targetCount) {
        _stopwatch.stop();
        _clockTimer?.cancel();
        widget.feedback.success();
        setState(() => _solved = true);

        final elapsedSeconds = (_stopwatch.elapsedMilliseconds / 1000.0).clamp(0.1, 9999.0);
        _finishTimer = Timer(const Duration(milliseconds: 520), () {
          if (!mounted || _adShownForRun) return;
          _adShownForRun = true;
          ResultScreen.completeAndNavigate(
            context: context,
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
            gameType: GameType.nonogram,
            score: elapsedSeconds,
            details: {
              'Grid': '5×5 Nonogram',
              'Cells Filled': '$_targetCount',
              'Lives Left': '$_lives / $_maxLives',
              'Time': '${elapsedSeconds.toStringAsFixed(1)} s',
            },
            replayBuilder: (_) => NonogramScreen(
              storage: widget.storage,
              feedback: widget.feedback,
              ads: widget.ads,
            ),
          );
        });
      }
    } else {
      widget.feedback.error();
      _errorTimer?.cancel();
      setState(() {
        _board[idx] = _NonogramMark.crossed;
        _errorIndex = idx;
        _lives = (_lives - 1).clamp(0, _maxLives);
        if (_lives <= 0) {
          _gameOver = true;
          _stopwatch.stop();
          _clockTimer?.cancel();
        }
      });

      if (_gameOver && !_adShownForRun) {
        _adShownForRun = true;
        unawaited(widget.ads.showInterstitialAd());
      } else if (!_gameOver) {
        _errorTimer = Timer(const Duration(milliseconds: 420), () {
          if (mounted) setState(() => _errorIndex = null);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.nonogram);
    final elapsedStr = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);

    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('NONOGRAM CROSS'),
          actions: [
            IconButton(
              tooltip: 'New Puzzle',
              onPressed: () {
                widget.feedback.tap();
                _generatePuzzle();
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
                Row(
                  children: [
                    for (int i = 0; i < _maxLives; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          i < _lives
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: i < _lives
                              ? AppColors.neonMagenta
                              : AppColors.textMuted,
                        ),
                      ),
                    const Spacer(),
                    Text(
                      'FILLED: $_filledCorrectCount / $_targetCount',
                      style: AppTypography.mono(fontSize: 12.5, color: accent),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        children: [
                          _buildNonogramMatrix(accent),
                          if (_gameOver)
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.background.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.close_rounded,
                                      size: 46,
                                      color: AppColors.neonMagenta,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'OUT OF LIVES!',
                                      style: AppTypography.display(
                                        fontSize: 22,
                                        color: AppColors.neonMagenta,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    ElevatedButton.icon(
                                      onPressed: _generatePuzzle,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: accent,
                                        foregroundColor: AppColors.background,
                                      ),
                                      icon: const Icon(Icons.replay_rounded),
                                      label: const Text('NEW PUZZLE'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const ValueKey('nono_mode_fill'),
                        onPressed: () {
                          widget.feedback.selection();
                          setState(() => _crossMode = false);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !_crossMode
                              ? AppColors.neonCyan
                              : AppColors.surfaceElevated,
                          foregroundColor: !_crossMode
                              ? AppColors.background
                              : AppColors.textSecondary,
                        ),
                        icon: const Icon(Icons.square_rounded, size: 17),
                        label: const Text('FILL (■)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const ValueKey('nono_mode_cross'),
                        onPressed: () {
                          widget.feedback.selection();
                          setState(() => _crossMode = true);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _crossMode
                              ? AppColors.neonGold
                              : AppColors.surfaceElevated,
                          foregroundColor: _crossMode
                              ? AppColors.background
                              : AppColors.textSecondary,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('CROSS (×)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNonogramMatrix(Color accent) {
    return Column(
      children: [
        // Top row: blank corner + 5 column clue headers
        Expanded(
          flex: 2,
          child: Row(
            children: [
              const Expanded(flex: 2, child: SizedBox.shrink()),
              for (int c = 0; c < _gridSize; c++) ...[
                const SizedBox(width: 4),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        for (final n in _colClues[c])
                          Text(
                            '$n',
                            style: AppTypography.mono(
                              fontSize: 11,
                              color: AppColors.textPrimary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        // 5 Matrix Rows (row clue + 5 grid cells)
        for (int r = 0; r < _gridSize; r++) ...[
          if (r > 0) const SizedBox(height: 4),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _rowClues[r].join(' '),
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                for (int c = 0; c < _gridSize; c++) ...[
                  const SizedBox(width: 4),
                  Expanded(
                    flex: 2,
                    child: _buildCell(r * _gridSize + c, accent),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCell(int idx, Color accent) {
    final mark = _board[idx];
    final isError = _errorIndex == idx;

    return Listener(
      key: ValueKey('nono_cell_$idx'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _onCellTap(idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: isError
              ? AppColors.neonMagenta.withValues(alpha: 0.35)
              : mark == _NonogramMark.filled
                  ? AppColors.neonCyan
                  : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isError
                ? AppColors.neonMagenta
                : mark == _NonogramMark.filled
                    ? Colors.white.withValues(alpha: 0.7)
                    : AppColors.border,
            width: mark == _NonogramMark.filled || isError ? 1.8 : 1.0,
          ),
        ),
        child: mark == _NonogramMark.crossed
            ? const Center(
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              )
            : null,
      ),
    );
  }
}
