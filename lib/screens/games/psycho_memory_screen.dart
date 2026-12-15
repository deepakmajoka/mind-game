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

enum _LandmarkType {
  junction('JUNCTION'),
  depot('DEPOT'),
  signal('SIGNAL'),
  bridge('BRIDGE'),
  yard('YARD'),
  tower('TOWER'),
  port('PORT'),
  tunnel('TUNNEL');

  const _LandmarkType(this.label);
  final String label;
}

enum _MemoryPhase {
  memorize,
  recall,
  finishing,
}

class _StationPlacement {
  const _StationPlacement({
    required this.gridIndex,
    required this.landmark,
    required this.markerLetter,
  });

  final int gridIndex;
  final _LandmarkType landmark;
  final String markerLetter;
}

/// Railway CBAT Battery 1: Station & Building Memory Test (25s Memorize -> 25s Recall).
class PsychoMemoryScreen extends StatefulWidget {
  const PsychoMemoryScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<PsychoMemoryScreen> createState() => _PsychoMemoryScreenState();
}

class _PsychoMemoryScreenState extends State<PsychoMemoryScreen> {
  static const int _gridSize = 4; // 4x4 railway map
  static const double _phaseSeconds = 25.0;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _tickTimer;
  Timer? _flashTimer;

  _MemoryPhase _phase = _MemoryPhase.memorize;
  double _remainingSeconds = _phaseSeconds;

  late List<_StationPlacement> _stations;
  late Map<int, _StationPlacement> _byGridIndex;
  late List<_StationPlacement> _recallOrder;

  int _recallStep = 0;
  int _correct = 0;
  int _wrong = 0;
  final Set<int> _revealedGridIndices = {};
  int? _flashGridIndex;
  bool? _flashSuccess;

  @override
  void initState() {
    super.initState();
    _setupRound();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _flashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _setupRound() {
    final allCells = List<int>.generate(_gridSize * _gridSize, (i) => i)
      ..shuffle(_random);
    final chosenCells = allCells.take(_LandmarkType.values.length).toList()
      ..sort(); // Natural top-left to bottom-right ordering for markers A..H.

    final landmarks = List<_LandmarkType>.from(_LandmarkType.values)
      ..shuffle(_random);

    _stations = List.generate(landmarks.length, (i) {
      return _StationPlacement(
        gridIndex: chosenCells[i],
        landmark: landmarks[i],
        markerLetter: String.fromCharCode(65 + i),
      );
    });
    _byGridIndex = {for (final s in _stations) s.gridIndex: s};
    _recallOrder = List<_StationPlacement>.from(_stations)..shuffle(_random);

    _phase = _MemoryPhase.memorize;
    _startPhaseTimer(_phaseSeconds, _beginRecallPhase);
  }

  void _startPhaseTimer(double seconds, VoidCallback onTimeout) {
    _tickTimer?.cancel();
    _stopwatch
      ..reset()
      ..start();
    _remainingSeconds = seconds;

    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _phase == _MemoryPhase.finishing) return;
      final remaining = seconds - (_stopwatch.elapsedMilliseconds / 1000.0);
      if (remaining <= 0) {
        _tickTimer?.cancel();
        onTimeout();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });
  }

  void _beginRecallPhase() {
    if (_phase != _MemoryPhase.memorize || !mounted) return;
    widget.feedback.selection();
    setState(() {
      _phase = _MemoryPhase.recall;
      _recallStep = 0;
    });
    _startPhaseTimer(_phaseSeconds, _finishTest);
  }

  void _onMarkerTap(int gridIndex) {
    if (_phase != _MemoryPhase.recall) return;
    final tapped = _byGridIndex[gridIndex];
    if (tapped == null) return;

    final target = _recallOrder[_recallStep];
    final isCorrect = tapped.gridIndex == target.gridIndex;

    if (isCorrect) {
      _correct++;
      widget.feedback.tap();
    } else {
      _wrong++;
      widget.feedback.error();
    }

    _flashTimer?.cancel();
    setState(() {
      _revealedGridIndices.add(target.gridIndex);
      _flashGridIndex = gridIndex;
      _flashSuccess = isCorrect;
    });

    if (_recallStep + 1 >= _recallOrder.length) {
      _phase = _MemoryPhase.finishing;
      _tickTimer?.cancel();
      _flashTimer = Timer(const Duration(milliseconds: 350), _finishTest);
    } else {
      _flashTimer = Timer(const Duration(milliseconds: 280), () {
        if (!mounted) return;
        setState(() {
          _recallStep++;
          _flashGridIndex = null;
          _flashSuccess = null;
        });
      });
    }
  }

  Future<void> _finishTest() async {
    _tickTimer?.cancel();
    _stopwatch.stop();
    _phase = _MemoryPhase.finishing;

    final total = _stations.length;
    final accuracy = (_correct / total * 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.psychoMemory,
      score: _correct.toDouble(),
      details: {
        'Correct': '$_correct / $total',
        'Accuracy': '$accuracy%',
        'Wrong': '$_wrong',
        'Battery': 'CBAT #1',
      },
      replayBuilder: (_) => PsychoMemoryScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_remainingSeconds / _phaseSeconds).clamp(0.0, 1.0);
    final isMemorize = _phase == _MemoryPhase.memorize;

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _tickTimer?.cancel();
        _flashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('STATION MEMORY')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: Column(
            children: [
              _PhaseBanner(
                isMemorize: isMemorize,
                remainingSeconds: _remainingSeconds,
                promptText: isMemorize
                    ? 'MEMORIZE ALL 8 LANDMARKS'
                    : _recallStep < _recallOrder.length
                        ? 'TAP LOCATION OF: ${_recallOrder[_recallStep].landmark.label}'
                        : 'COMPLETE!',
                stepText: isMemorize
                    ? 'MAP STUDY'
                    : '${_recallStep + 1}/${_recallOrder.length}',
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: AppColors.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isMemorize ? AppColors.neonCyan : AppColors.neonGold,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.neonCyan.withValues(alpha: 0.45),
                          width: 2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _RailwayMapGridPainter(
                                gridSize: _gridSize,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: GridView.builder(
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _gridSize * _gridSize,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: _gridSize,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemBuilder: (context, index) {
                                final station = _byGridIndex[index];
                                if (station == null) {
                                  return const SizedBox.shrink();
                                }
                                return _buildStationCell(station);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (isMemorize)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _beginRecallPhase,
                    icon: const Icon(Icons.fast_forward_rounded),
                    label: const Text('READY — START RECALL'),
                  ),
                )
              else
                Text(
                  'Score: $_correct/${_stations.length} correct • Tap the marker matching the prompted station.',
                  textAlign: TextAlign.center,
                  style: AppTypography.display(
                    fontSize: 13,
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

  Widget _buildStationCell(_StationPlacement station) {
    final isMemorize = _phase == _MemoryPhase.memorize;
    final isRevealed = _revealedGridIndices.contains(station.gridIndex);
    final isFlashed = _flashGridIndex == station.gridIndex;

    Color borderColor = AppColors.neonCyan.withValues(alpha: 0.55);
    Color bgColor = AppColors.surfaceElevated.withValues(alpha: 0.92);
    if (isFlashed) {
      borderColor =
          (_flashSuccess ?? false) ? AppColors.neonMint : AppColors.neonMagenta;
      bgColor = borderColor.withValues(alpha: 0.25);
    } else if (!isMemorize && isRevealed) {
      borderColor = AppColors.neonMint.withValues(alpha: 0.55);
    }

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: isMemorize ? null : () => _onMarkerTap(station.gridIndex),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: isMemorize || isRevealed
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: SizedBox.expand(
                        child: CustomPaint(
                          painter: _LandmarkPainter(
                            type: station.landmark,
                            color: isRevealed && !isMemorize
                                ? AppColors.neonMint
                                : AppColors.neonCyan,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        station.landmark.label,
                        style: AppTypography.mono(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                )
              : Center(
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.neonGold.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.neonGold.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        station.markerLetter,
                        style: AppTypography.mono(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.neonGold,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _PhaseBanner extends StatelessWidget {
  const _PhaseBanner({
    required this.isMemorize,
    required this.remainingSeconds,
    required this.promptText,
    required this.stepText,
  });

  final bool isMemorize;
  final double remainingSeconds;
  final String promptText;
  final String stepText;

  @override
  Widget build(BuildContext context) {
    final accent = isMemorize ? AppColors.neonCyan : AppColors.neonGold;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stepText,
                  style: AppTypography.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: accent,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  promptText,
                  style: AppTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${remainingSeconds.toStringAsFixed(1)}s',
            style: AppTypography.mono(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: remainingSeconds <= 5 ? AppColors.neonMagenta : accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _RailwayMapGridPainter extends CustomPainter {
  const _RailwayMapGridPainter({required this.gridSize});

  final int gridSize;

  @override
  void paint(Canvas canvas, Size size) {
    final trackPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.65)
      ..strokeWidth = 2.0;

    final sleeperPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.4)
      ..strokeWidth = 1.2;

    for (var i = 1; i < gridSize; i++) {
      final pos = (size.width / gridSize) * i;
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), trackPaint);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), trackPaint);
    }

    // Diagonal rail line across the map for railway aesthetic.
    canvas.drawLine(
      Offset(0, size.height * 0.25),
      Offset(size.width, size.height * 0.75),
      sleeperPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.25, 0),
      Offset(size.width * 0.75, size.height),
      sleeperPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RailwayMapGridPainter oldDelegate) => false;
}

class _LandmarkPainter extends CustomPainter {
  const _LandmarkPainter({required this.type, required this.color});

  final _LandmarkType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.38;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    switch (type) {
      case _LandmarkType.junction:
        canvas.drawLine(c - Offset(r, 0), c + Offset(r, 0), stroke);
        canvas.drawLine(c, c + Offset(r * 0.85, -r * 0.75), stroke);
        canvas.drawCircle(c, r * 0.25, Paint()..color = color);
      case _LandmarkType.depot:
        final rect = Rect.fromCenter(center: c + Offset(0, r * 0.15), width: r * 1.5, height: r * 1.0);
        canvas.drawRect(rect, fill);
        canvas.drawRect(rect, stroke);
        final roof = Path()
          ..moveTo(c.dx - r * 0.9, c.dy - r * 0.35)
          ..lineTo(c.dx, c.dy - r * 0.85)
          ..lineTo(c.dx + r * 0.9, c.dy - r * 0.35);
        canvas.drawPath(roof, stroke);
      case _LandmarkType.signal:
        canvas.drawLine(c + Offset(0, r), c - Offset(0, r), stroke);
        canvas.drawCircle(c - Offset(0, r * 0.5), r * 0.32, fill);
        canvas.drawCircle(c - Offset(0, r * 0.5), r * 0.32, stroke);
        canvas.drawCircle(c + Offset(0, r * 0.1), r * 0.24, stroke);
      case _LandmarkType.bridge:
        canvas.drawLine(c - Offset(r, r * 0.2), c + Offset(r, -r * 0.2), stroke);
        canvas.drawArc(
          Rect.fromCenter(center: c + Offset(0, r * 0.4), width: r * 1.6, height: r * 1.1),
          math.pi,
          math.pi,
          false,
          stroke,
        );
      case _LandmarkType.yard:
        for (var i = -1; i <= 1; i++) {
          final y = c.dy + i * r * 0.45;
          canvas.drawLine(Offset(c.dx - r, y), Offset(c.dx + r, y), stroke);
        }
        canvas.drawLine(Offset(c.dx - r * 0.4, c.dy - r * 0.7), Offset(c.dx + r * 0.4, c.dy + r * 0.7), stroke);
      case _LandmarkType.tower:
        final p = Path()
          ..moveTo(c.dx - r * 0.45, c.dy + r)
          ..lineTo(c.dx - r * 0.2, c.dy - r * 0.7)
          ..lineTo(c.dx + r * 0.2, c.dy - r * 0.7)
          ..lineTo(c.dx + r * 0.45, c.dy + r)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        canvas.drawCircle(c - Offset(0, r * 0.85), r * 0.18, Paint()..color = color);
      case _LandmarkType.port:
        canvas.drawLine(c - Offset(0, r * 0.8), c + Offset(0, r * 0.7), stroke);
        canvas.drawArc(
          Rect.fromCenter(center: c + Offset(0, r * 0.2), width: r * 1.4, height: r * 1.0),
          0.15,
          math.pi - 0.3,
          false,
          stroke,
        );
        canvas.drawLine(c - Offset(r * 0.5, r * 0.35), c + Offset(r * 0.5, -r * 0.35), stroke);
      case _LandmarkType.tunnel:
        final arch = Path()
          ..moveTo(c.dx - r * 0.75, c.dy + r * 0.7)
          ..lineTo(c.dx - r * 0.75, c.dy - r * 0.1)
          ..arcToPoint(
            Offset(c.dx + r * 0.75, c.dy - r * 0.1),
            radius: Radius.circular(r * 0.75),
          )
          ..lineTo(c.dx + r * 0.75, c.dy + r * 0.7)
          ..close();
        canvas.drawPath(arch, fill);
        canvas.drawPath(arch, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _LandmarkPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
