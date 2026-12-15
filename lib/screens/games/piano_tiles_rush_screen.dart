import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/piano_sound_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _RushPhase { ready, playing, gameOver }

class _FallingTileRow {
  _FallingTileRow({
    required this.activeLane,
    required this.topFrac,
  });

  final int activeLane;
  double topFrac;
  bool tapped = false;
}

/// Game B: Classic Piano Tiles Reflex Rush — 4-lane 60fps falling neon tiles.
class PianoTilesRushScreen extends StatefulWidget {
  const PianoTilesRushScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<PianoTilesRushScreen> createState() => _PianoTilesRushScreenState();
}

class _PianoTilesRushScreenState extends State<PianoTilesRushScreen>
    with SingleTickerProviderStateMixin {
  static const int _laneCount = 4;
  static const double _tileHeightFrac = 0.24;
  static const double _baseSpeed = 0.44; // Screen heights per second.
  static const double _speedStepPer10 = 0.065;
  static const double _maxSpeed = 1.18;

  static const List<PianoNote> _melodyNotes = [
    PianoNote.c4,
    PianoNote.d4,
    PianoNote.e4,
    PianoNote.g4,
    PianoNote.a4,
    PianoNote.g4,
    PianoNote.e4,
    PianoNote.d4,
    PianoNote.c4,
    PianoNote.e4,
    PianoNote.g4,
    PianoNote.c5,
    PianoNote.b4,
    PianoNote.a4,
    PianoNote.g4,
    PianoNote.e4,
    PianoNote.f4,
    PianoNote.g4,
    PianoNote.a4,
    PianoNote.c5,
    PianoNote.a4,
    PianoNote.g4,
    PianoNote.e4,
    PianoNote.d4,
  ];

  final Random _rng = Random();
  final List<_FallingTileRow> _rows = [];

  late final Ticker _ticker;
  late final PianoSoundService _pianoSound;
  Duration _lastTick = Duration.zero;

  _RushPhase _phase = _RushPhase.ready;
  int _score = 0;
  int _melodyIndex = 0;
  int? _errorLane;
  double? _errorYFrac;
  String _failReason = '';
  Timer? _finishTimer;

  double get _currentSpeed =>
      (_baseSpeed + (_score ~/ 10) * _speedStepPer10).clamp(_baseSpeed, _maxSpeed);

  double get _speedMultiplier => _currentSpeed / _baseSpeed;

  @override
  void initState() {
    super.initState();
    _pianoSound = PianoSoundService(widget.storage);
    _ticker = createTicker(_onTick);
    _seedInitialRows();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _finishTimer?.cancel();
    unawaited(_pianoSound.dispose());
    super.dispose();
  }

  void _seedInitialRows() {
    _rows.clear();
    int prevLane = -1;
    for (int i = 0; i < 6; i++) {
      final lane = _nextLane(prevLane);
      prevLane = lane;
      _rows.add(
        _FallingTileRow(
          activeLane: lane,
          topFrac: 0.42 - (i * _tileHeightFrac),
        ),
      );
    }
  }

  int _nextLane(int prevLane) {
    // Allow occasional repeats like real Piano Tiles, slightly biased to switch lanes.
    if (prevLane >= 0 && _rng.nextDouble() < 0.8) {
      return (prevLane + 1 + _rng.nextInt(_laneCount - 1)) % _laneCount;
    }
    return _rng.nextInt(_laneCount);
  }

  void _startRush() {
    _finishTimer?.cancel();
    _seedInitialRows();
    _lastTick = Duration.zero;
    widget.feedback.tap();
    setState(() {
      _score = 0;
      _melodyIndex = 0;
      _errorLane = null;
      _errorYFrac = null;
      _failReason = '';
      _phase = _RushPhase.playing;
    });
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    if (_phase != _RushPhase.playing || !mounted) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }

    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;

    final speed = _currentSpeed;
    double highestTop = double.infinity;

    for (final row in _rows) {
      row.topFrac += speed * dt;
      if (row.topFrac < highestTop) {
        highestTop = row.topFrac;
      }
    }

    // Spawn new rows smoothly above the top edge.
    while (highestTop > -_tileHeightFrac) {
      final nextTop = highestTop - _tileHeightFrac;
      final prevLane = _rows.isNotEmpty ? _rows.last.activeLane : -1;
      _rows.add(
        _FallingTileRow(
          activeLane: _nextLane(prevLane),
          topFrac: nextTop,
        ),
      );
      highestTop = nextTop;
    }

    // Check if an active untapped tile fell completely past the bottom edge.
    for (final row in _rows) {
      if (!row.tapped && row.topFrac >= 1.0) {
        _triggerGameOver(
          lane: row.activeLane,
          yFrac: 0.88,
          reason: 'MISSED A TILE',
        );
        return;
      }
    }

    // Keep row list compact.
    _rows.removeWhere((row) => row.topFrac > 1.35);

    setState(() {});
  }

  void _handleBoardPointerDown(PointerDownEvent event, Size boardSize) {
    if (_phase != _RushPhase.playing || boardSize.width <= 0 || boardSize.height <= 0) {
      return;
    }

    final lane = ((event.localPosition.dx / boardSize.width) * _laneCount)
        .floor()
        .clamp(0, _laneCount - 1);
    final tapFrac = (event.localPosition.dy / boardSize.height).clamp(0.0, 1.0);

    // Search for an untapped tile under the finger (with slight vertical grace tolerance).
    const double tolerance = 0.035;
    _FallingTileRow? hitRow;
    for (final row in _rows) {
      if (!row.tapped &&
          row.activeLane == lane &&
          tapFrac >= row.topFrac - tolerance &&
          tapFrac <= row.topFrac + _tileHeightFrac + tolerance) {
        hitRow = row;
        break;
      }
    }

    if (hitRow != null) {
      hitRow.tapped = true;
      _score++;
      final note = _melodyNotes[_melodyIndex % _melodyNotes.length];
      _melodyIndex++;
      _pianoSound.playNote(note);
      if (_score % 10 == 0) {
        widget.feedback.success();
      } else {
        widget.feedback.selection();
      }
      setState(() {});
    } else {
      _triggerGameOver(
        lane: lane,
        yFrac: tapFrac,
        reason: 'WRONG LANE',
      );
    }
  }

  void _triggerGameOver({
    required int lane,
    required double yFrac,
    required String reason,
  }) {
    if (_phase == _RushPhase.gameOver) return;
    _ticker.stop();
    widget.feedback.error();
    setState(() {
      _phase = _RushPhase.gameOver;
      _errorLane = lane;
      _errorYFrac = yFrac;
      _failReason = reason;
    });

    _finishTimer?.cancel();
    _finishTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      ResultScreen.completeAndNavigate(
        context: context,
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        gameType: GameType.pianoTilesRush,
        score: _score.toDouble(),
        details: {
          'Tiles Tapped': '$_score',
          'Peak Speed': '${_speedMultiplier.toStringAsFixed(2)}x',
          'Ended By': _failReason,
        },
        replayBuilder: (_) => PianoTilesRushScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.pianoTilesRush);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _ticker.stop();
        _finishTimer?.cancel();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          'PIANO TILES RUSH',
          style: AppTypography.display(fontSize: 18, letterSpacing: 1.1),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Text(
              '$_score TILES • ${_speedMultiplier.toStringAsFixed(1)}x',
              style: AppTypography.mono(fontSize: 12.5, color: accent),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _phase == _RushPhase.gameOver
                        ? const Color(0xFFFF1E42)
                        : AppColors.border,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _phase == _RushPhase.gameOver
                          ? _failReason
                          : _phase == _RushPhase.playing
                              ? 'TAP GLOWING TILES • NO EMPTY LANES'
                              : 'SPEED INCREASES EVERY 10 TILES',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        color: _phase == _RushPhase.gameOver
                            ? const Color(0xFFFF1E42)
                            : AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      'SCORE $_score',
                      style: AppTypography.mono(fontSize: 14, color: accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border, width: 1.5),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final boardSize = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return Stack(
                          children: [
                            Listener(
                              key: const ValueKey('piano_rush_board'),
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (event) =>
                                  _handleBoardPointerDown(event, boardSize),
                              child: CustomPaint(
                                size: boardSize,
                                painter: _PianoTilesPainter(
                                  rows: _rows,
                                  laneCount: _laneCount,
                                  tileHeightFrac: _tileHeightFrac,
                                  errorLane: _errorLane,
                                  errorYFrac: _errorYFrac,
                                  accent: accent,
                                ),
                              ),
                            ),
                            if (_phase == _RushPhase.ready)
                              Container(
                                color: AppColors.background.withValues(alpha: 0.65),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 28),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.queue_music_rounded,
                                          size: 46,
                                          color: accent,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          '4-LANE REFLEX RUSH',
                                          style: AppTypography.display(
                                            fontSize: 20,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Tap every neon tile before it leaves the bottom.\nDo not touch empty lanes!',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.mono(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        SizedBox(
                                          width: 220,
                                          height: 50,
                                          child: ElevatedButton.icon(
                                            key: const ValueKey('piano_rush_start_btn'),
                                            onPressed: _startRush,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: accent,
                                              foregroundColor: AppColors.background,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(14),
                                              ),
                                            ),
                                            icon: const Icon(Icons.play_arrow_rounded),
                                            label: Text(
                                              'START RUSH',
                                              style: AppTypography.display(
                                                fontSize: 15,
                                                color: AppColors.background,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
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

class _PianoTilesPainter extends CustomPainter {
  _PianoTilesPainter({
    required this.rows,
    required this.laneCount,
    required this.tileHeightFrac,
    required this.errorLane,
    required this.errorYFrac,
    required this.accent,
  });

  final List<_FallingTileRow> rows;
  final int laneCount;
  final double tileHeightFrac;
  final int? errorLane;
  final double? errorYFrac;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final laneWidth = size.width / laneCount;
    final tileHeight = size.height * tileHeightFrac;

    // Subtle crimson highlight on error lane.
    if (errorLane != null) {
      final errRect = Rect.fromLTWH(
        errorLane! * laneWidth,
        0,
        laneWidth,
        size.height,
      );
      canvas.drawRect(
        errRect,
        Paint()..color = const Color(0xFFFF1E42).withValues(alpha: 0.24),
      );
      if (errorYFrac != null) {
        final tapRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            errorLane! * laneWidth + 4,
            (errorYFrac! * size.height - tileHeight * 0.4).clamp(0.0, size.height - 20),
            laneWidth - 8,
            tileHeight * 0.8,
          ),
          const Radius.circular(10),
        );
        canvas.drawRRect(
          tapRect,
          Paint()..color = const Color(0xFFFF1E42).withValues(alpha: 0.85),
        );
      }
    }

    // Draw vertical lane dividers.
    final dividerPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    for (int i = 1; i < laneCount; i++) {
      final x = i * laneWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), dividerPaint);
    }

    // Draw falling tiles.
    for (final row in rows) {
      final top = row.topFrac * size.height;
      if (top + tileHeight < 0 || top > size.height) continue;

      final rect = Rect.fromLTWH(
        row.activeLane * laneWidth + 4,
        top + 3,
        laneWidth - 8,
        tileHeight - 6,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));

      if (row.tapped) {
        // Dimmed checked tile.
        canvas.drawRRect(
          rrect,
          Paint()..color = AppColors.neonMint.withValues(alpha: 0.16),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = AppColors.neonMint.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        final cx = rect.center.dx;
        final cy = rect.center.dy;
        final checkPaint = Paint()
          ..color = AppColors.neonMint.withValues(alpha: 0.8)
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        final path = Path()
          ..moveTo(cx - 10, cy)
          ..lineTo(cx - 3, cy + 7)
          ..lineTo(cx + 11, cy - 8);
        canvas.drawPath(path, checkPaint);
      } else {
        // Active glowing neon tile.
        canvas.drawRRect(
          rrect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                accent,
                AppColors.neonMint,
              ],
            ).createShader(rect),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
    }

    // Bottom threshold danger line.
    canvas.drawLine(
      Offset(0, size.height - 2),
      Offset(size.width, size.height - 2),
      Paint()
        ..color = accent.withValues(alpha: 0.5)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _PianoTilesPainter oldDelegate) => true;
}
