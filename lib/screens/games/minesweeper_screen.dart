import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _MineDifficulty {
  easy6x6(6, 6, '6×6 (6)'),
  standard8x8(8, 10, '8×8 (10)');

  const _MineDifficulty(this.size, this.mineCount, this.label);
  final int size;
  final int mineCount;
  final String label;
}

class _MineCell {
  bool isMine = false;
  bool isRevealed = false;
  bool isFlagged = false;
  int adjacent = 0;
}

/// New Game 2: Minesweeper Logic Grid — 6×6 & 8×8 with safe 1st tap, flood fill, & Flag toggle.
class MinesweeperScreen extends StatefulWidget {
  const MinesweeperScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<MinesweeperScreen> createState() => _MinesweeperScreenState();
}

class _MinesweeperScreenState extends State<MinesweeperScreen> {
  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _clockTimer;
  Timer? _finishTimer;

  _MineDifficulty _difficulty = _MineDifficulty.easy6x6;
  late List<_MineCell> _cells;

  bool _minesGenerated = false;
  bool _flagMode = false;
  bool _hitMine = false;
  bool _solved = false;
  bool _adShownForRun = false;
  int? _explodedIndex;

  int get _size => _difficulty.size;
  int get _totalCells => _size * _size;
  int get _flagCount => _cells.where((c) => c.isFlagged).length;
  int get _revealedSafeCount =>
      _cells.where((c) => c.isRevealed && !c.isMine).length;
  int get _totalSafeCells => _totalCells - _difficulty.mineCount;

  @override
  void initState() {
    super.initState();
    _resetBoard(_difficulty);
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

  void _resetBoard(_MineDifficulty diff) {
    _stopTimers();
    _stopwatch.reset();

    setState(() {
      _difficulty = diff;
      _cells = List.generate(diff.size * diff.size, (_) => _MineCell());
      _minesGenerated = false;
      _flagMode = false;
      _hitMine = false;
      _solved = false;
      _adShownForRun = false;
      _explodedIndex = null;
    });
  }

  void _placeMinesSafeFirstTap(int safeIndex) {
    final candidates = <int>[
      for (int i = 0; i < _totalCells; i++)
        if (i != safeIndex) i,
    ]..shuffle(_rng);

    for (int i = 0; i < _difficulty.mineCount; i++) {
      _cells[candidates[i]].isMine = true;
    }

    for (int r = 0; r < _size; r++) {
      for (int c = 0; c < _size; c++) {
        final idx = r * _size + c;
        if (_cells[idx].isMine) continue;
        int count = 0;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 && nr < _size && nc >= 0 && nc < _size) {
              if (_cells[nr * _size + nc].isMine) count++;
            }
          }
        }
        _cells[idx].adjacent = count;
      }
    }

    _minesGenerated = true;
    _stopwatch.start();
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _solved || _hitMine) return;
      setState(() {});
    });
  }

  void _onCellTap(int index) {
    if (_solved || _hitMine) return;
    if (_flagMode) {
      _toggleFlag(index);
      return;
    }
    _digCell(index);
  }

  void _toggleFlag(int index) {
    if (_solved || _hitMine) return;
    final cell = _cells[index];
    if (cell.isRevealed) return;
    widget.feedback.selection();
    setState(() {
      cell.isFlagged = !cell.isFlagged;
    });
  }

  void _digCell(int index) {
    final cell = _cells[index];
    if (cell.isRevealed || cell.isFlagged) return;

    if (!_minesGenerated) {
      _placeMinesSafeFirstTap(index);
    }

    if (cell.isMine) {
      _stopwatch.stop();
      _clockTimer?.cancel();
      widget.feedback.error();
      for (final c in _cells) {
        if (c.isMine) c.isRevealed = true;
      }
      setState(() {
        _hitMine = true;
        _explodedIndex = index;
      });
      if (!_adShownForRun) {
        _adShownForRun = true;
        unawaited(widget.ads.showInterstitialAd());
      }
      return;
    }

    widget.feedback.tap();
    // Flood-fill reveal for empty 0-neighbor regions
    final queue = Queue<int>()..add(index);
    final visited = <int>{index};

    while (queue.isNotEmpty) {
      final curr = queue.removeFirst();
      final currCell = _cells[curr];
      currCell.isRevealed = true;
      currCell.isFlagged = false;

      if (currCell.adjacent == 0) {
        final r = curr ~/ _size;
        final c = curr % _size;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 && nr < _size && nc >= 0 && nc < _size) {
              final nextIdx = nr * _size + nc;
              if (!visited.contains(nextIdx) &&
                  !_cells[nextIdx].isMine &&
                  !_cells[nextIdx].isRevealed) {
                visited.add(nextIdx);
                queue.add(nextIdx);
              }
            }
          }
        }
      }
    }

    setState(() {});

    if (_revealedSafeCount >= _totalSafeCells) {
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
          gameType: GameType.minesweeper,
          score: elapsedSeconds,
          details: {
            'Grid': _difficulty.label,
            'Mines Cleared': '${_difficulty.mineCount}',
            'Time': '${elapsedSeconds.toStringAsFixed(1)} s',
          },
          replayBuilder: (_) => MinesweeperScreen(
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
          ),
        );
      });
    }
  }

  Color _numberColor(int count) {
    return switch (count) {
      1 => AppColors.neonCyan,
      2 => AppColors.neonMint,
      3 => AppColors.neonMagenta,
      4 => AppColors.neonViolet,
      5 => AppColors.neonGold,
      _ => AppColors.neonOrange,
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.minesweeper);
    final elapsedStr = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);

    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('MINESWEEPER GRID'),
          actions: [
            IconButton(
              tooltip: 'New Grid',
              onPressed: () {
                widget.feedback.tap();
                _resetBoard(_difficulty);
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
                    for (final diff in _MineDifficulty.values) ...[
                      if (diff != _MineDifficulty.easy6x6) const SizedBox(width: 6),
                      GestureDetector(
                        key: ValueKey('mine_diff_${diff.size}'),
                        onTap: () {
                          if (_difficulty != diff) {
                            widget.feedback.selection();
                            _resetBoard(diff);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _difficulty == diff
                                ? accent.withValues(alpha: 0.2)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _difficulty == diff ? accent : AppColors.border,
                            ),
                          ),
                          child: Text(
                            diff.label,
                            style: AppTypography.mono(
                              fontSize: 11.5,
                              color: _difficulty == diff
                                  ? accent
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      'FLAGS: $_flagCount / ${_difficulty.mineCount}',
                      style: AppTypography.mono(fontSize: 12, color: accent),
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
                          GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _totalCells,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: _size,
                              crossAxisSpacing: 5,
                              mainAxisSpacing: 5,
                            ),
                            itemBuilder: (context, idx) {
                              final cell = _cells[idx];
                              final exploded = _explodedIndex == idx;

                              return GestureDetector(
                                key: ValueKey('mine_cell_$idx'),
                                onTap: () => _onCellTap(idx),
                                onLongPress: () => _toggleFlag(idx),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: cell.isRevealed
                                        ? (exploded
                                            ? AppColors.neonMagenta.withValues(alpha: 0.4)
                                            : cell.isMine
                                                ? AppColors.surfaceElevated
                                                : AppColors.background)
                                        : AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: cell.isFlagged
                                          ? AppColors.neonGold
                                          : cell.isRevealed
                                              ? (cell.isMine
                                                  ? AppColors.neonMagenta
                                                  : AppColors.border.withValues(alpha: 0.5))
                                              : AppColors.border,
                                      width: cell.isFlagged || exploded ? 1.8 : 1.0,
                                    ),
                                  ),
                                  child: Center(
                                    child: cell.isRevealed
                                        ? (cell.isMine
                                            ? const Icon(
                                                Icons.brightness_7_rounded,
                                                size: 18,
                                                color: AppColors.neonMagenta,
                                              )
                                            : cell.adjacent > 0
                                                ? Text(
                                                    '${cell.adjacent}',
                                                    style: AppTypography.mono(
                                                      fontSize: _size == 6 ? 18 : 14,
                                                      color: _numberColor(cell.adjacent),
                                                    ),
                                                  )
                                                : const SizedBox.shrink())
                                        : cell.isFlagged
                                            ? const Icon(
                                                Icons.flag_rounded,
                                                size: 18,
                                                color: AppColors.neonGold,
                                              )
                                            : const SizedBox.shrink(),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (_hitMine)
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.background.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      size: 44,
                                      color: AppColors.neonMagenta,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'BOOM! MINE TRIGGERED',
                                      style: AppTypography.display(
                                        fontSize: 20,
                                        color: AppColors.neonMagenta,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    ElevatedButton.icon(
                                      onPressed: () => _resetBoard(_difficulty),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: accent,
                                        foregroundColor: AppColors.background,
                                      ),
                                      icon: const Icon(Icons.replay_rounded),
                                      label: const Text('RETRY GRID'),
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
                // Dig / Flag Mode Toggle Pill
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const ValueKey('mine_mode_dig'),
                        onPressed: () {
                          widget.feedback.selection();
                          setState(() => _flagMode = false);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !_flagMode
                              ? AppColors.neonCyan
                              : AppColors.surfaceElevated,
                          foregroundColor: !_flagMode
                              ? AppColors.background
                              : AppColors.textSecondary,
                        ),
                        icon: const Icon(Icons.touch_app_rounded, size: 18),
                        label: const Text('DIG MODE'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const ValueKey('mine_mode_flag'),
                        onPressed: () {
                          widget.feedback.selection();
                          setState(() => _flagMode = true);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _flagMode
                              ? AppColors.neonGold
                              : AppColors.surfaceElevated,
                          foregroundColor: _flagMode
                              ? AppColors.background
                              : AppColors.textSecondary,
                        ),
                        icon: const Icon(Icons.flag_rounded, size: 18),
                        label: const Text('FLAG MODE'),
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
}
