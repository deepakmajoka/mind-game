import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/sudoku_generator.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

/// Quick 6x6 & Classic 9x9 Sudoku puzzle with pencil notes and 3-mistake limit.
class SudokuGameScreen extends StatefulWidget {
  const SudokuGameScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
    this.initialMode = SudokuMode.quick6x6,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;
  final SudokuMode initialMode;

  @override
  State<SudokuGameScreen> createState() => _SudokuGameScreenState();
}

class _SudokuGameScreenState extends State<SudokuGameScreen> {
  static const int _maxMistakes = 3;

  final Stopwatch _stopwatch = Stopwatch();
  Timer? _clockTimer;
  Timer? _errorFlashTimer;

  late SudokuMode _mode;
  late SudokuPuzzle _puzzle;
  late List<int> _board;
  late List<Set<int>> _notes;

  int? _selectedIndex;
  int? _errorIndex;
  bool _notesMode = false;
  int _mistakes = 0;
  bool _gameOver = false;
  bool _finishing = false;
  double _elapsedSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _startNewPuzzle(_mode);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _errorFlashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startNewPuzzle(SudokuMode mode) {
    _clockTimer?.cancel();
    _errorFlashTimer?.cancel();
    _mode = mode;
    _puzzle = SudokuGenerator.generate(mode);
    _board = List<int>.from(_puzzle.initial);
    _notes = List<Set<int>>.generate(_board.length, (_) => <int>{});
    _selectedIndex = null;
    _errorIndex = null;
    _notesMode = false;
    _mistakes = 0;
    _gameOver = false;
    _finishing = false;
    _elapsedSeconds = 0.0;

    _stopwatch
      ..reset()
      ..start();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || _gameOver || _finishing) return;
      setState(() {
        _elapsedSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
      });
    });

    setState(() {});
  }

  void _selectCell(int index) {
    if (_gameOver || _finishing) return;
    widget.feedback.selection();
    setState(() => _selectedIndex = index);
  }

  void _onDigitTap(int digit) {
    final idx = _selectedIndex;
    if (idx == null || _gameOver || _finishing) return;
    if (_puzzle.initial[idx] != 0) return; // Clue cell is immutable.

    if (_notesMode) {
      if (_board[idx] != 0) return;
      widget.feedback.selection();
      setState(() {
        if (_notes[idx].contains(digit)) {
          _notes[idx].remove(digit);
        } else {
          _notes[idx].add(digit);
        }
      });
      return;
    }

    if (_board[idx] == digit) return;

    if (_puzzle.solution[idx] == digit) {
      widget.feedback.tap();
      setState(() {
        _board[idx] = digit;
        _notes[idx].clear();
        _clearPeerNotes(idx, digit);
      });

      if (_puzzle.isSolved(_board)) {
        _completePuzzle();
      }
    } else {
      widget.feedback.error();
      _errorFlashTimer?.cancel();
      setState(() {
        _mistakes++;
        _errorIndex = idx;
        if (_mistakes >= _maxMistakes) {
          _gameOver = true;
          _stopwatch.stop();
          _clockTimer?.cancel();
        }
      });
      _errorFlashTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted) setState(() => _errorIndex = null);
      });
    }
  }

  void _clearPeerNotes(int idx, int digit) {
    final size = _puzzle.size;
    final row = idx ~/ size;
    final col = idx % size;
    final startRow = (row ~/ _puzzle.boxRows) * _puzzle.boxRows;
    final startCol = (col ~/ _puzzle.boxCols) * _puzzle.boxCols;

    for (var i = 0; i < size; i++) {
      _notes[row * size + i].remove(digit);
      _notes[i * size + col].remove(digit);
    }
    for (var r = 0; r < _puzzle.boxRows; r++) {
      for (var c = 0; c < _puzzle.boxCols; c++) {
        _notes[(startRow + r) * size + (startCol + c)].remove(digit);
      }
    }
  }

  void _onErase() {
    final idx = _selectedIndex;
    if (idx == null || _gameOver || _finishing) return;
    if (_puzzle.initial[idx] != 0) return;

    widget.feedback.selection();
    setState(() {
      _board[idx] = 0;
      _notes[idx].clear();
    });
  }

  Future<void> _completePuzzle() async {
    _finishing = true;
    _stopwatch.stop();
    _clockTimer?.cancel();
    final totalSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
    setState(() => _elapsedSeconds = totalSeconds);

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.sudoku,
      score: totalSeconds,
      details: {
        'Mode': _mode.label,
        'Time': '${totalSeconds.toStringAsFixed(1)} s',
        'Mistakes': '$_mistakes / $_maxMistakes',
        'Grid': '${_puzzle.size}×${_puzzle.size}',
      },
      replayBuilder: (_) => SudokuGameScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        initialMode: _mode,
      ),
    );
  }

  Map<int, int> _digitCounts() {
    final counts = <int, int>{};
    for (final v in _board) {
      if (v != 0) counts[v] = (counts[v] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final counts = _digitCounts();
    final selectedValue =
        _selectedIndex != null ? _board[_selectedIndex!] : 0;

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _clockTimer?.cancel();
        _errorFlashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('SUDOKU')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: Column(
            children: [
              _ModeAndStatsBar(
                mode: _mode,
                elapsedSeconds: _elapsedSeconds,
                mistakes: _mistakes,
                maxMistakes: _maxMistakes,
                onModeChanged: (m) {
                  if (m != _mode) {
                    widget.feedback.tap();
                    _startNewPuzzle(m);
                  }
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        _buildBoard(selectedValue),
                        if (_gameOver) _buildGameOverOverlay(),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _ActionToolbar(
                notesMode: _notesMode,
                onToggleNotes: () {
                  widget.feedback.selection();
                  setState(() => _notesMode = !_notesMode);
                },
                onErase: _onErase,
                onNewBoard: () {
                  widget.feedback.tap();
                  _startNewPuzzle(_mode);
                },
              ),
              const SizedBox(height: 10),
              _buildNumberPad(counts),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildBoard(int selectedValue) {
    final size = _puzzle.size;
    final selectedRow = _selectedIndex != null ? _selectedIndex! ~/ size : -1;
    final selectedCol = _selectedIndex != null ? _selectedIndex! % size : -1;
    final selectedBoxRow =
        selectedRow >= 0 ? selectedRow ~/ _puzzle.boxRows : -1;
    final selectedBoxCol =
        selectedCol >= 0 ? selectedCol ~/ _puzzle.boxCols : -1;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.neonSky.withValues(alpha: 0.75),
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(size, (row) {
          return Expanded(
            child: Row(
              children: List.generate(size, (col) {
                final idx = row * size + col;
                final value = _board[idx];
                final isGiven = _puzzle.initial[idx] != 0;
                final isSelected = _selectedIndex == idx;
                final isError = _errorIndex == idx;
                final isMatchingValue =
                    selectedValue != 0 && value == selectedValue;
                final inSamePeer = row == selectedRow ||
                    col == selectedCol ||
                    (row ~/ _puzzle.boxRows == selectedBoxRow &&
                        col ~/ _puzzle.boxCols == selectedBoxCol);

                Color bg = AppColors.surface;
                if (isError) {
                  bg = AppColors.neonMagenta.withValues(alpha: 0.35);
                } else if (isSelected) {
                  bg = AppColors.neonSky.withValues(alpha: 0.28);
                } else if (isMatchingValue) {
                  bg = AppColors.neonSky.withValues(alpha: 0.14);
                } else if (inSamePeer) {
                  bg = AppColors.surfaceElevated.withValues(alpha: 0.75);
                }

                final rightBorderThick =
                    col < size - 1 && (col + 1) % _puzzle.boxCols == 0;
                final bottomBorderThick =
                    row < size - 1 && (row + 1) % _puzzle.boxRows == 0;

                return Expanded(
                  child: GestureDetector(
                    onTap: () => _selectCell(idx),
                    child: Container(
                      decoration: BoxDecoration(
                        color: bg,
                        border: Border(
                          right: col == size - 1
                              ? BorderSide.none
                              : BorderSide(
                                  color: rightBorderThick
                                      ? AppColors.neonSky.withValues(alpha: 0.65)
                                      : AppColors.border,
                                  width: rightBorderThick ? 1.8 : 0.6,
                                ),
                          bottom: row == size - 1
                              ? BorderSide.none
                              : BorderSide(
                                  color: bottomBorderThick
                                      ? AppColors.neonSky.withValues(alpha: 0.65)
                                      : AppColors.border,
                                  width: bottomBorderThick ? 1.8 : 0.6,
                                ),
                        ),
                      ),
                      child: Center(
                        child: value != 0
                            ? Text(
                                '$value',
                                style: AppTypography.mono(
                                  fontSize: size == 6 ? 24 : 18,
                                  fontWeight: isGiven
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  color: isGiven
                                      ? AppColors.textPrimary
                                      : AppColors.neonSky,
                                ),
                              )
                            : _notes[idx].isNotEmpty
                                ? _NotesCell(
                                    size: size,
                                    notes: _notes[idx],
                                  )
                                : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.neonMagenta, width: 2),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 52,
            color: AppColors.neonMagenta,
          ),
          const SizedBox(height: 12),
          Text(
            '3 MISTAKES REACHED',
            style: AppTypography.display(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.neonMagenta,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Resetting gives you a fresh valid puzzle.',
            textAlign: TextAlign.center,
            style: AppTypography.display(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () {
              widget.feedback.tap();
              _startNewPuzzle(_mode);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neonSky,
              foregroundColor: AppColors.background,
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('NEW PUZZLE'),
          ),
        ],
      ),
    );
  }

  Widget _buildNumberPad(Map<int, int> counts) {
    final size = _puzzle.size;
    return Row(
      children: List.generate(size, (i) {
        final digit = i + 1;
        final isCompleted = (counts[digit] ?? 0) >= size;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == size - 1 ? 0 : 6),
            child: Material(
              color: isCompleted
                  ? AppColors.surface
                  : AppColors.surfaceElevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isCompleted
                      ? AppColors.border.withValues(alpha: 0.4)
                      : AppColors.neonSky.withValues(alpha: 0.45),
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: isCompleted ? null : () => _onDigitTap(digit),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      '$digit',
                      style: AppTypography.mono(
                        fontSize: size == 6 ? 20 : 18,
                        fontWeight: FontWeight.w800,
                        color: isCompleted
                            ? AppColors.textMuted
                            : AppColors.neonSky,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _ModeAndStatsBar extends StatelessWidget {
  const _ModeAndStatsBar({
    required this.mode,
    required this.elapsedSeconds,
    required this.mistakes,
    required this.maxMistakes,
    required this.onModeChanged,
  });

  final SudokuMode mode;
  final double elapsedSeconds;
  final int mistakes;
  final int maxMistakes;
  final ValueChanged<SudokuMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: SudokuMode.values.map((m) {
              final active = m == mode;
              return GestureDetector(
                onTap: () => onModeChanged(m),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active ? AppColors.neonSky : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    m == SudokuMode.quick6x6 ? '6×6' : '9×9',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: active
                          ? AppColors.background
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${elapsedSeconds.toStringAsFixed(1)}s',
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neonCyan,
                  ),
                ),
                Text(
                  'ERR $mistakes/$maxMistakes',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: mistakes > 0
                        ? AppColors.neonMagenta
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionToolbar extends StatelessWidget {
  const _ActionToolbar({
    required this.notesMode,
    required this.onToggleNotes,
    required this.onErase,
    required this.onNewBoard,
  });

  final bool notesMode;
  final VoidCallback onToggleNotes;
  final VoidCallback onErase;
  final VoidCallback onNewBoard;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ToolButton(
            icon: Icons.edit_note_rounded,
            label: notesMode ? 'NOTES: ON' : 'NOTES: OFF',
            active: notesMode,
            onTap: onToggleNotes,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolButton(
            icon: Icons.backspace_outlined,
            label: 'ERASE',
            onTap: onErase,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ToolButton(
            icon: Icons.shuffle_rounded,
            label: 'NEW BOARD',
            onTap: onNewBoard,
          ),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.neonGold : AppColors.textSecondary;
    return Material(
      color: active
          ? AppColors.neonGold.withValues(alpha: 0.16)
          : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: active ? AppColors.neonGold : AppColors.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotesCell extends StatelessWidget {
  const _NotesCell({required this.size, required this.notes});

  final int size;
  final Set<int> notes;

  @override
  Widget build(BuildContext context) {
    final cols = 3;
    final rows = size == 6 ? 2 : 3;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Column(
        children: List.generate(rows, (r) {
          return Expanded(
            child: Row(
              children: List.generate(cols, (c) {
                final digit = r * cols + c + 1;
                final visible = notes.contains(digit);
                return Expanded(
                  child: Center(
                    child: visible
                        ? Text(
                            '$digit',
                            style: AppTypography.mono(
                              fontSize: size == 6 ? 10 : 8.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.neonGold,
                              height: 1.0,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }
}
