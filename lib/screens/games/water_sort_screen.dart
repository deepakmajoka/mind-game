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

const List<Color> _waterPalette = [
  AppColors.neonCyan,
  AppColors.neonMagenta,
  AppColors.neonGold,
  AppColors.neonMint,
  AppColors.neonViolet,
];

class _PourMove {
  const _PourMove(this.from, this.to, this.count);

  final int from;
  final int to;
  final int count;
}

/// New Game 3: Color Water Sort — procedural 5–7 glass test tube liquid sorting puzzle.
class WaterSortScreen extends StatefulWidget {
  const WaterSortScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<WaterSortScreen> createState() => _WaterSortScreenState();
}

class _WaterSortScreenState extends State<WaterSortScreen> {
  static const int _tubeCapacity = 4;

  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _clockTimer;
  Timer? _finishTimer;

  int _colorCount = 4; // 4 colors + 2 empty = 6 tubes (or 5 colors + 2 empty = 7 tubes)
  late List<List<int>> _initialTubes;
  late List<List<int>> _tubes;
  final List<_PourMove> _undoStack = [];

  int? _selectedTube;
  int _moves = 0;
  bool _solved = false;

  int get _totalTubes => _colorCount + 2;

  @override
  void initState() {
    super.initState();
    _generateNewPuzzle(_colorCount);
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

  void _generateNewPuzzle(int colors) {
    _stopTimers();
    _stopwatch.reset();

    List<List<int>> generated = [];
    for (int attempt = 0; attempt < 20; attempt++) {
      final pool = <int>[];
      for (int c = 0; c < colors; c++) {
        for (int k = 0; k < _tubeCapacity; k++) {
          pool.add(c);
        }
      }
      pool.shuffle(_rng);

      generated = [
        for (int t = 0; t < colors; t++)
          pool.sublist(t * _tubeCapacity, (t + 1) * _tubeCapacity),
        <int>[],
        <int>[],
      ];

      final hasPreSolved = generated.any(
        (t) => t.length == _tubeCapacity && t.every((c) => c == t.first),
      );
      if (!hasPreSolved) break;
    }

    setState(() {
      _colorCount = colors;
      _initialTubes = [for (final t in generated) List<int>.from(t)];
      _tubes = [for (final t in generated) List<int>.from(t)];
      _undoStack.clear();
      _selectedTube = null;
      _moves = 0;
      _solved = false;
    });
  }

  void _restartCurrentLevel() {
    _stopTimers();
    _stopwatch.reset();
    widget.feedback.tap();
    setState(() {
      _tubes = [for (final t in _initialTubes) List<int>.from(t)];
      _undoStack.clear();
      _selectedTube = null;
      _moves = 0;
      _solved = false;
    });
  }

  void _undoMove() {
    if (_solved || _undoStack.isEmpty) return;
    final last = _undoStack.removeLast();
    widget.feedback.selection();
    setState(() {
      for (int i = 0; i < last.count; i++) {
        _tubes[last.from].add(_tubes[last.to].removeLast());
      }
      _selectedTube = null;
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

  void _onTubeTap(int index) {
    if (_solved) return;

    if (_selectedTube == null) {
      if (_tubes[index].isEmpty) return;
      widget.feedback.selection();
      setState(() => _selectedTube = index);
      return;
    }

    final from = _selectedTube!;
    if (from == index) {
      widget.feedback.selection();
      setState(() => _selectedTube = null);
      return;
    }

    final source = _tubes[from];
    final dest = _tubes[index];

    if (source.isEmpty ||
        dest.length >= _tubeCapacity ||
        (dest.isNotEmpty && dest.last != source.last)) {
      widget.feedback.error();
      setState(() => _selectedTube = null);
      return;
    }

    // Pour all matching top segments while destination has capacity.
    final pouringColor = source.last;
    int poured = 0;
    while (source.isNotEmpty &&
        source.last == pouringColor &&
        dest.length < _tubeCapacity) {
      dest.add(source.removeLast());
      poured++;
    }

    _ensureClockStarted();
    widget.feedback.tap();
    setState(() {
      _undoStack.add(_PourMove(from, index, poured));
      _selectedTube = null;
      _moves++;
    });

    if (_isPuzzleSolved()) {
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
          gameType: GameType.waterSort,
          score: elapsedSeconds,
          details: {
            'Tubes': '$_totalTubes ($_colorCount Colors)',
            'Moves': '$_moves',
            'Time': '${elapsedSeconds.toStringAsFixed(1)} s',
          },
          replayBuilder: (_) => WaterSortScreen(
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
          ),
        );
      });
    }
  }

  bool _isPuzzleSolved() {
    for (final tube in _tubes) {
      if (tube.isEmpty) continue;
      if (tube.length != _tubeCapacity) return false;
      final c = tube.first;
      if (!tube.every((item) => item == c)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.waterSort);
    final elapsedStr = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('COLOR WATER SORT'),
          actions: [
            IconButton(
              tooltip: 'New Puzzle',
              onPressed: () {
                widget.feedback.tap();
                _generateNewPuzzle(_colorCount);
              },
              icon: const Icon(Icons.shuffle_rounded),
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
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final c in [3, 4, 5]) ...[
                      if (c > 3) const SizedBox(width: 6),
                      GestureDetector(
                        key: ValueKey('water_mode_$c'),
                        onTap: () {
                          if (_colorCount != c) {
                            widget.feedback.selection();
                            _generateNewPuzzle(c);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _colorCount == c
                                ? accent.withValues(alpha: 0.2)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _colorCount == c ? accent : AppColors.border,
                            ),
                          ),
                          child: Text(
                            '${c + 2} Tubes',
                            style: AppTypography.mono(
                              fontSize: 11.5,
                              color: _colorCount == c
                                  ? accent
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      'MOVES: $_moves',
                      style: AppTypography.mono(fontSize: 12.5, color: accent),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxTubeH = math.min(200.0, constraints.maxHeight * 0.72);
                        final tubeW = math.min(
                          56.0,
                          (constraints.maxWidth - (_totalTubes - 1) * 10) / _totalTubes,
                        );
                        return Wrap(
                          alignment: WrapAlignment.center,
                          runAlignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 14,
                          children: [
                            for (int i = 0; i < _tubes.length; i++)
                              _GlassTubeWidget(
                                key: ValueKey('water_tube_$i'),
                                width: tubeW.clamp(40.0, 56.0),
                                height: maxTubeH.clamp(120.0, 200.0),
                                capacity: _tubeCapacity,
                                layers: _tubes[i],
                                selected: _selectedTube == i,
                                completed: _tubes[i].length == _tubeCapacity &&
                                    _tubes[i].every((c) => c == _tubes[i].first),
                                onTap: () => _onTubeTap(i),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('water_undo_btn'),
                        onPressed: _undoStack.isEmpty || _solved ? null : _undoMove,
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: const Text('UNDO'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('water_restart_btn'),
                        onPressed: _restartCurrentLevel,
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: const Text('RESTART'),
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

class _GlassTubeWidget extends StatelessWidget {
  const _GlassTubeWidget({
    super.key,
    required this.width,
    required this.height,
    required this.capacity,
    required this.layers,
    required this.selected,
    required this.completed,
    required this.onTap,
  });

  final double width;
  final double height;
  final int capacity;
  final List<int> layers;
  final bool selected;
  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = completed
        ? AppColors.neonMint
        : selected
            ? AppColors.neonCyan
            : AppColors.border;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, selected ? -12 : 0, 0),
        width: width,
        height: height,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(8),
            topRight: Radius.circular(8),
            bottomLeft: Radius.circular(24),
            bottomRight: Radius.circular(24),
          ),
          border: Border.all(
            color: borderColor,
            width: selected || completed ? 2.4 : 1.6,
          ),
          boxShadow: [
            if (selected || completed)
              BoxShadow(
                color: borderColor.withValues(alpha: 0.35),
                blurRadius: 12,
              ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (int slot = capacity - 1; slot >= 0; slot--)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: slot < layers.length
                          ? _waterPalette[layers[slot] % _waterPalette.length]
                          : Colors.transparent,
                      borderRadius: slot == 0
                          ? const BorderRadius.only(
                              bottomLeft: Radius.circular(18),
                              bottomRight: Radius.circular(18),
                              topLeft: Radius.circular(4),
                              topRight: Radius.circular(4),
                            )
                          : BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
