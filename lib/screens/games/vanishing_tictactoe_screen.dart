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

enum _XoMode { vsAi, twoPlayer }

const List<List<int>> _winLines = [
  [0, 1, 2],
  [3, 4, 5],
  [6, 7, 8],
  [0, 3, 6],
  [1, 4, 7],
  [2, 5, 8],
  [0, 4, 8],
  [2, 4, 6],
];

/// New Game 1: Vanishing Tic-Tac-Toe — 3-piece zero-draw cap with fading oldest mark.
class VanishingTicTacToeScreen extends StatefulWidget {
  const VanishingTicTacToeScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<VanishingTicTacToeScreen> createState() =>
      _VanishingTicTacToeScreenState();
}

class _VanishingTicTacToeScreenState extends State<VanishingTicTacToeScreen>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();
  late final AnimationController _pulseController;

  Timer? _clockTimer;
  Timer? _aiTimer;
  Timer? _finishTimer;

  _XoMode _mode = _XoMode.vsAi;
  final List<int> _xQueue = [];
  final List<int> _oQueue = [];
  bool _isXTurn = true;
  int _moves = 0;

  String? _winner; // 'X' or 'O'
  List<int>? _winningLine;
  bool _finishing = false;
  bool _adShownForRun = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _clockTimer?.cancel();
    _aiTimer?.cancel();
    _finishTimer?.cancel();
    _stopwatch.stop();
  }

  void _syncPulseAnimation() {
    final hasVanishing = _winner == null &&
        ((_isXTurn && _xQueue.length >= 3) || (!_isXTurn && _oQueue.length >= 3));
    if (hasVanishing) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  void _resetBoard(_XoMode mode) {
    _stopTimers();
    _stopwatch.reset();

    setState(() {
      _mode = mode;
      _xQueue.clear();
      _oQueue.clear();
      _isXTurn = true;
      _moves = 0;
      _winner = null;
      _winningLine = null;
      _finishing = false;
      _adShownForRun = false;
      _syncPulseAnimation();
    });
  }

  void _ensureClockStarted() {
    if (_stopwatch.isRunning) return;
    _stopwatch.start();
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _winner != null || _finishing) return;
      setState(() {});
    });
  }

  bool _isEmptyCell(int idx) => !_xQueue.contains(idx) && !_oQueue.contains(idx);

  List<int>? _findWinningLine(List<int> marks) {
    final set = marks.toSet();
    for (final line in _winLines) {
      if (set.contains(line[0]) && set.contains(line[1]) && set.contains(line[2])) {
        return line;
      }
    }
    return null;
  }

  void _onCellTap(int cell) {
    if (_winner != null || _finishing || !_isEmptyCell(cell)) return;
    if (_mode == _XoMode.vsAi && !_isXTurn) return;

    _placeMark(cell, isX: _isXTurn);
  }

  void _placeMark(int cell, {required bool isX}) {
    _ensureClockStarted();
    widget.feedback.tap();

    final queue = isX ? _xQueue : _oQueue;
    if (queue.length >= 3) {
      queue.removeAt(0);
    }
    queue.add(cell);
    _moves++;

    final winLine = _findWinningLine(queue);
    if (winLine != null) {
      _stopwatch.stop();
      _clockTimer?.cancel();
      final winChar = isX ? 'X' : 'O';
      setState(() {
        _winner = winChar;
        _winningLine = winLine;
      });

      if (_mode == _XoMode.vsAi && winChar == 'X') {
        widget.feedback.success();
        _finishing = true;
        final elapsedSeconds = (_stopwatch.elapsedMilliseconds / 1000.0).clamp(0.1, 9999.0);
        _finishTimer = Timer(const Duration(milliseconds: 580), () {
          if (!mounted || _adShownForRun) return;
          _adShownForRun = true;
          ResultScreen.completeAndNavigate(
            context: context,
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
            gameType: GameType.vanishingTicTacToe,
            score: elapsedSeconds,
            details: {
              'Mode': 'Vs Smart AI',
              'Moves': '$_moves',
              'Win Time': '${elapsedSeconds.toStringAsFixed(1)} s',
            },
            replayBuilder: (_) => VanishingTicTacToeScreen(
              storage: widget.storage,
              feedback: widget.feedback,
              ads: widget.ads,
            ),
          );
        });
      } else {
        if (_mode == _XoMode.vsAi) {
          widget.feedback.error();
        } else {
          widget.feedback.success();
        }
        if (!_adShownForRun) {
          _adShownForRun = true;
          unawaited(widget.ads.showInterstitialAd());
        }
      }
      return;
    }

    setState(() {
      _isXTurn = !isX;
      _syncPulseAnimation();
    });

    if (_mode == _XoMode.vsAi && !_isXTurn) {
      _aiTimer?.cancel();
      _aiTimer = Timer(const Duration(milliseconds: 420), () {
        if (!mounted || _winner != null || _isXTurn) return;
        final aiMove = _pickSmartAiMove();
        _placeMark(aiMove, isX: false);
      });
    }
  }

  int _pickSmartAiMove() {
    final empties = [for (int i = 0; i < 9; i++) if (_isEmptyCell(i)) i];
    if (empties.isEmpty) return 0;

    List<int> nextMarksAfter(List<int> current, int move) {
      final copy = List<int>.from(current);
      if (copy.length >= 3) copy.removeAt(0);
      copy.add(move);
      return copy;
    }

    // 1. Immediate winning move for O (AI)
    for (final move in empties) {
      if (_findWinningLine(nextMarksAfter(_oQueue, move)) != null) {
        return move;
      }
    }

    // 2. Block immediate winning move for X (Human)
    for (final move in empties) {
      if (_findWinningLine(nextMarksAfter(_xQueue, move)) != null) {
        return move;
      }
    }

    // 3. Center preference, then corners, then random
    if (empties.contains(4)) return 4;
    const corners = [0, 2, 6, 8];
    final openCorners = corners.where(empties.contains).toList();
    if (openCorners.isNotEmpty) {
      return openCorners[_rng.nextInt(openCorners.length)];
    }
    return empties[_rng.nextInt(empties.length)];
  }

  @override
  Widget build(BuildContext context) {
    final elapsedStr = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);
    final int? vanishingCell = _winner == null
        ? (_isXTurn
            ? (_xQueue.length >= 3 ? _xQueue.first : null)
            : (_oQueue.length >= 3 ? _oQueue.first : null))
        : null;

    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('VANISHING XO'),
          actions: [
            IconButton(
              tooltip: 'Reset Board',
              onPressed: () {
                widget.feedback.tap();
                _resetBoard(_mode);
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
            Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.neonCyan.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.neonCyan.withValues(alpha: 0.45)),
              ),
              child: Text(
                '${elapsedStr}s',
                style: AppTypography.mono(fontSize: 13, color: AppColors.neonCyan),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Column(
              children: [
                // Mode Toggle
                Row(
                  children: [
                    _ModeChip(
                      key: const ValueKey('xo_mode_ai'),
                      label: 'Vs Smart AI',
                      selected: _mode == _XoMode.vsAi,
                      accent: AppColors.neonCyan,
                      onTap: () {
                        if (_mode != _XoMode.vsAi) {
                          widget.feedback.selection();
                          _resetBoard(_XoMode.vsAi);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _ModeChip(
                      key: const ValueKey('xo_mode_2p'),
                      label: '2P Pass & Play',
                      selected: _mode == _XoMode.twoPlayer,
                      accent: AppColors.neonMagenta,
                      onTap: () {
                        if (_mode != _XoMode.twoPlayer) {
                          widget.feedback.selection();
                          _resetBoard(_XoMode.twoPlayer);
                        }
                      },
                    ),
                    const Spacer(),
                    Text(
                      _winner != null
                          ? 'WINNER: $_winner'
                          : _isXTurn
                              ? 'TURN: X'
                              : _mode == _XoMode.vsAi
                                  ? 'AI THINKING...'
                                  : 'TURN: O',
                      style: AppTypography.mono(
                        fontSize: 12.5,
                        color: (_winner == 'X' || (_winner == null && _isXTurn))
                            ? AppColors.neonCyan
                            : AppColors.neonMagenta,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    vanishingCell != null
                        ? 'MAX 3 MARKS EACH • PULSING MARK VANISHES ON NEXT MOVE'
                        : '3-PIECE RULE: YOUR 4TH MARK REMOVES YOUR OLDEST MARK (NO DRAWS!)',
                    textAlign: TextAlign.center,
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: vanishingCell != null
                          ? AppColors.neonGold
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        children: [
                          GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: 9,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                            ),
                            itemBuilder: (context, idx) {
                              final isX = _xQueue.contains(idx);
                              final isO = _oQueue.contains(idx);
                              final isWinCell = _winningLine?.contains(idx) ?? false;
                              final isAboutToVanish = vanishingCell == idx;
                              final color = isX
                                  ? AppColors.neonCyan
                                  : AppColors.neonMagenta;

                              return Listener(
                                key: ValueKey('xo_cell_$idx'),
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (_) => _onCellTap(idx),
                                child: AnimatedBuilder(
                                  animation: _pulseController,
                                  builder: (context, _) {
                                    final opacity = isAboutToVanish
                                        ? 0.42 + 0.36 * (1 - _pulseController.value)
                                        : 1.0;
                                    return Container(
                                      decoration: BoxDecoration(
                                        color: isWinCell
                                            ? color.withValues(alpha: 0.22)
                                            : AppColors.surface,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: isWinCell
                                              ? color
                                              : isAboutToVanish
                                                  ? AppColors.neonGold
                                                  : (isX || isO)
                                                      ? color.withValues(alpha: 0.65)
                                                      : AppColors.border,
                                          width: isWinCell || isAboutToVanish ? 2.4 : 1.5,
                                        ),
                                      ),
                                      child: Center(
                                        child: (isX || isO)
                                            ? Opacity(
                                                opacity: opacity,
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      isX ? 'X' : 'O',
                                                      style: AppTypography.mono(
                                                        fontSize: 42,
                                                        color: color,
                                                      ),
                                                    ),
                                                    if (isAboutToVanish)
                                                      Text(
                                                        'FADING',
                                                        style: AppTypography.mono(
                                                          fontSize: 9,
                                                          color: AppColors.neonGold,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                          if (_winner != null &&
                              !(_mode == _XoMode.vsAi && _winner == 'X'))
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.background.withValues(alpha: 0.86),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _mode == _XoMode.vsAi
                                          ? Icons.smart_toy_rounded
                                          : Icons.emoji_events_rounded,
                                      size: 48,
                                      color: _winner == 'X'
                                          ? AppColors.neonCyan
                                          : AppColors.neonMagenta,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      _mode == _XoMode.vsAi
                                          ? 'AI WINS THIS ROUND'
                                          : 'PLAYER $_winner WINS!',
                                      style: AppTypography.display(fontSize: 22),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      onPressed: () => _resetBoard(_mode),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.neonCyan,
                                        foregroundColor: AppColors.background,
                                      ),
                                      icon: const Icon(Icons.replay_rounded),
                                      label: const Text('PLAY AGAIN'),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? accent : AppColors.border),
        ),
        child: Text(
          label,
          style: AppTypography.mono(
            fontSize: 11.5,
            color: selected ? accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
