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

enum _CuttingMode {
  solo('Solo 1→15'),
  twoPlayer('2P Pass & Play');

  const _CuttingMode(this.label);
  final String label;
}

enum _StrokeThickness {
  thin('Thin', 1.8),
  medium('Med', 3.2),
  thick('Thick', 5.0);

  const _StrokeThickness(this.label, this.width);
  final String label;
  final double width;
}

class _LockedEdge {
  const _LockedEdge({
    required this.points,
    required this.color,
  });

  final List<Offset> points;
  final Color color;
}

/// Number Cutting 1–15: scattered non-overlapping nodes with Solo (1→15) and
/// 2-Player Pass & Play (Any Order) modes plus selectable stroke precision.
class NumberConnectScreen extends StatefulWidget {
  const NumberConnectScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<NumberConnectScreen> createState() => _NumberConnectScreenState();
}

class _NumberConnectScreenState extends State<NumberConnectScreen> {
  static const int _totalNodes = 15;
  static const int _maxLives = 3;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _clockTimer;
  Timer? _errorFlashTimer;

  _CuttingMode _mode = _CuttingMode.solo;
  _StrokeThickness _thickness = _StrokeThickness.thin;

  /// Normalized `[0..1]` positions of numbers `1..15` (index `0` = number `1`).
  late List<Offset> _nodes;

  /// Completed cut paths on the board.
  final List<_LockedEdge> _lockedEdges = [];

  /// Active stroke currently being dragged by the player.
  final List<Offset> _activeStroke = [];

  /// Set of node indices (`0..14`) already cut.
  final Set<int> _cutNodes = {};

  // Solo state
  int _soloTarget = 1;
  int? _soloAnchorIdx;
  int _soloLives = _maxLives;
  int _soloCollisions = 0;
  double _elapsedSeconds = 0.0;

  // 2-Player state
  int _currentPlayer = 1; // 1 = Cyan, 2 = Magenta
  int _p1Lives = _maxLives;
  int _p2Lives = _maxLives;
  int _p1Cuts = 0;
  int _p2Cuts = 0;
  int? _twoPlayerStartIdx;
  int? _winner; // 1 or 2
  String _winReason = '';

  bool _isDragging = false;
  bool _errorFlash = false;
  bool _soloGameOver = false;
  bool _finishing = false;
  bool _adShownForRun = false;

  @override
  void initState() {
    super.initState();
    _resetGame(_mode);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _errorFlashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _resetGame(_CuttingMode mode) {
    _clockTimer?.cancel();
    _errorFlashTimer?.cancel();
    _stopwatch
      ..stop()
      ..reset();

    _mode = mode;
    _nodes = _generateScatteredNodes(_random);
    _lockedEdges.clear();
    _activeStroke.clear();
    _cutNodes.clear();

    setState(() {
      _soloTarget = 1;
      _soloAnchorIdx = null;
      _soloLives = _maxLives;
      _soloCollisions = 0;
      _elapsedSeconds = 0.0;

      _currentPlayer = 1;
      _p1Lives = _maxLives;
      _p2Lives = _maxLives;
      _p1Cuts = 0;
      _p2Cuts = 0;
      _twoPlayerStartIdx = null;
      _winner = null;
      _winReason = '';

      _isDragging = false;
      _errorFlash = false;
      _soloGameOver = false;
      _finishing = false;
      _adShownForRun = false;
    });
  }

  /// Scatters 15 nodes randomly across the canvas with guaranteed spacing so
  /// fingers and precision lines can navigate between them.
  static List<Offset> _generateScatteredNodes(math.Random rng) {
    final placed = <Offset>[];
    var minDistance = 0.168;
    var attempts = 0;

    while (placed.length < _totalNodes) {
      attempts++;
      if (attempts > 1200 && minDistance > 0.135) {
        minDistance -= 0.008;
        attempts = 0;
      }

      final candidate = Offset(
        0.09 + rng.nextDouble() * 0.82,
        0.09 + rng.nextDouble() * 0.82,
      );

      final tooClose = placed.any(
        (existing) => (existing - candidate).distance < minDistance,
      );
      if (!tooClose) {
        placed.add(candidate);
      }
    }

    // Shuffle node labels so 1..15 are non-predictably distributed.
    placed.shuffle(rng);
    return placed;
  }

  void _ensureSoloClockStarted() {
    if (_mode != _CuttingMode.solo || _stopwatch.isRunning) return;
    _stopwatch.start();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 24), (_) {
      if (!mounted || _soloGameOver || _finishing) return;
      setState(() {
        _elapsedSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
      });
    });
  }

  double _nodeRadiusPx(Size size) => math.min(size.width, size.height) * 0.05;

  Offset _scale(Offset norm, Size size) =>
      Offset(norm.dx * size.width, norm.dy * size.height);

  Offset _toNormalized(Offset local, Size size) {
    return Offset(
      (local.dx / size.width).clamp(0.0, 1.0),
      (local.dy / size.height).clamp(0.0, 1.0),
    );
  }

  Color get _activeStrokeColor {
    if (_mode == _CuttingMode.solo) return AppColors.neonCyan;
    return _currentPlayer == 1 ? AppColors.neonCyan : AppColors.neonMagenta;
  }

  int get _soloAnchorLabel => (_soloAnchorIdx ?? 0) + 1;

  void _onPanStart(DragStartDetails details, Size size) {
    if (_soloGameOver || _winner != null || _finishing) return;

    final hitRadius = _nodeRadiusPx(size) * 1.45;

    if (_mode == _CuttingMode.solo) {
      if (_soloAnchorIdx == null) {
        final node1Px = _scale(_nodes[0], size);
        if ((details.localPosition - node1Px).distance <= hitRadius) {
          _ensureSoloClockStarted();
          widget.feedback.tap();
          setState(() {
            _cutNodes.add(0);
            _soloAnchorIdx = 0;
            _soloTarget = 2;
            _isDragging = true;
            _activeStroke
              ..clear()
              ..add(_nodes[0]);
          });
        }
        return;
      }

      final anchorPx = _scale(_nodes[_soloAnchorIdx!], size);
      if ((details.localPosition - anchorPx).distance <= hitRadius) {
        widget.feedback.selection();
        setState(() {
          _isDragging = true;
          _activeStroke
            ..clear()
            ..add(_nodes[_soloAnchorIdx!]);
        });
      }
      return;
    }

    // 2-Player Pass & Play Mode (Any Order)
    final uncutRemaining = _totalNodes - _cutNodes.length;
    for (var i = 0; i < _totalNodes; i++) {
      final canStartHere = uncutRemaining == 1
          ? _cutNodes.contains(i)
          : !_cutNodes.contains(i);
      if (!canStartHere) continue;

      final nodePx = _scale(_nodes[i], size);
      if ((details.localPosition - nodePx).distance <= hitRadius) {
        widget.feedback.selection();
        setState(() {
          _twoPlayerStartIdx = i;
          _isDragging = true;
          _activeStroke
            ..clear()
            ..add(_nodes[i]);
        });
        return;
      }
    }
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (!_isDragging ||
        _soloGameOver ||
        _winner != null ||
        _finishing ||
        _activeStroke.isEmpty) {
      return;
    }

    final localPx = Offset(
      details.localPosition.dx.clamp(0.0, size.width),
      details.localPosition.dy.clamp(0.0, size.height),
    );
    final lastPx = _scale(_activeStroke.last, size);
    if ((localPx - lastPx).distance < 4.0) return;

    final nextNorm = _toNormalized(localPx, size);
    final prevNorm = _activeStroke.last;
    final nodeRadius = _nodeRadiusPx(size);
    final hitRadius = nodeRadius * 1.15;

    final anchorIdx =
        _mode == _CuttingMode.solo ? _soloAnchorIdx : _twoPlayerStartIdx;

    // 1. Check line intersection / stroke-width proximity against existing lines.
    if (_checkLineCollision(prevNorm, nextNorm, size, nodeRadius, anchorIdx)) {
      _handlePenalty();
      return;
    }

    if (_mode == _CuttingMode.solo) {
      // 2a. Solo: reject touching any wrong unvisited/earlier node.
      final targetIdx = _soloTarget - 1;
      for (var i = 0; i < _totalNodes; i++) {
        if (i == _soloAnchorIdx || i == targetIdx) continue;
        final nodePx = _scale(_nodes[i], size);
        if ((localPx - nodePx).distance <= nodeRadius * 0.92) {
          _handlePenalty();
          return;
        }
      }

      // 3a. Solo: check reaching sequential target node.
      final targetNorm = _nodes[targetIdx];
      final targetPx = _scale(targetNorm, size);
      if ((localPx - targetPx).distance <= hitRadius) {
        _activeStroke.add(targetNorm);
        _lockedEdges.add(
          _LockedEdge(
            points: List<Offset>.from(_activeStroke),
            color: AppColors.neonMint,
          ),
        );
        _activeStroke
          ..clear()
          ..add(targetNorm);

        widget.feedback.tap();
        setState(() {
          _cutNodes.add(targetIdx);
          _soloAnchorIdx = targetIdx;
          _soloTarget++;
        });

        if (_soloTarget > _totalNodes) {
          _completeSoloRun();
        }
        return;
      }

      setState(() => _activeStroke.add(nextNorm));
      return;
    }

    // 2b. 2-Player Mode: reject hitting an already-cut node (unless it's our start anchor).
    for (var i = 0; i < _totalNodes; i++) {
      if (i == _twoPlayerStartIdx) continue;
      final nodePx = _scale(_nodes[i], size);
      if ((localPx - nodePx).distance > hitRadius) continue;

      if (_cutNodes.contains(i)) {
        _handlePenalty();
        return;
      }

      // 3b. 2-Player: hit any un-cut node -> complete turn cut!
      final targetNorm = _nodes[i];
      _activeStroke.add(targetNorm);
      final playerColor =
          _currentPlayer == 1 ? AppColors.neonCyan : AppColors.neonMagenta;

      _lockedEdges.add(
        _LockedEdge(
          points: List<Offset>.from(_activeStroke),
          color: playerColor,
        ),
      );
      _activeStroke.clear();

      final startIdx = _twoPlayerStartIdx!;
      var addedCuts = 0;
      if (!_cutNodes.contains(startIdx)) {
        _cutNodes.add(startIdx);
        addedCuts++;
      }
      if (!_cutNodes.contains(i)) {
        _cutNodes.add(i);
        addedCuts++;
      }

      widget.feedback.tap();
      setState(() {
        if (_currentPlayer == 1) {
          _p1Cuts += addedCuts;
        } else {
          _p2Cuts += addedCuts;
        }
        _twoPlayerStartIdx = null;
        _isDragging = false;

        if (_cutNodes.length >= _totalNodes) {
          _winner = _p1Cuts > _p2Cuts ? 1 : 2;
          _winReason = 'All 15 numbers cut! $_p1Cuts vs $_p2Cuts';
          widget.feedback.success();
        } else {
          _currentPlayer = _currentPlayer == 1 ? 2 : 1;
        }
      });
      return;
    }

    setState(() => _activeStroke.add(nextNorm));
  }

  void _onPanEnd(DragEndDetails details) {
    if (!_isDragging) return;
    setState(() {
      _isDragging = false;
      _twoPlayerStartIdx = null;
      _activeStroke.clear();
    });
  }

  bool _checkLineCollision(
    Offset segA,
    Offset segB,
    Size size,
    double nodeRadius,
    int? anchorIdx,
  ) {
    final aPx = _scale(segA, size);
    final bPx = _scale(segB, size);
    final thicknessThreshold = _thickness.width * 0.9;

    // Self-intersection against earlier segments of the active stroke.
    if (_activeStroke.length >= 3) {
      for (var i = 0; i < _activeStroke.length - 2; i++) {
        final q1 = _scale(_activeStroke[i], size);
        final q2 = _scale(_activeStroke[i + 1], size);
        if (_segmentsCollide(aPx, bPx, q1, q2, thicknessThreshold)) {
          return true;
        }
      }
    }

    // Intersection against all previously locked lines on the canvas.
    final anchorNorm = anchorIdx != null ? _nodes[anchorIdx] : null;
    final anchorPx = anchorNorm != null ? _scale(anchorNorm, size) : null;

    for (final edge in _lockedEdges) {
      final poly = edge.points;
      final touchesAnchorNode = anchorNorm != null &&
          (poly.first == anchorNorm || poly.last == anchorNorm);

      for (var i = 0; i < poly.length - 1; i++) {
        final q1 = _scale(poly[i], size);
        final q2 = _scale(poly[i + 1], size);

        // Exempt the immediate joint connected to the anchor node when launching.
        if (touchesAnchorNode &&
            anchorPx != null &&
            (aPx - anchorPx).distance <= nodeRadius * 1.25 &&
            ((q1 - anchorPx).distance <= nodeRadius * 1.25 ||
                (q2 - anchorPx).distance <= nodeRadius * 1.25)) {
          continue;
        }

        if (_segmentsCollide(aPx, bPx, q1, q2, thicknessThreshold)) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _segmentsCollide(
    Offset p1,
    Offset p2,
    Offset q1,
    Offset q2,
    double threshold,
  ) {
    if (_segmentsIntersect(p1, p2, q1, q2)) return true;
    return _segmentDistance(p1, p2, q1, q2) <= threshold;
  }

  static bool _segmentsIntersect(Offset p1, Offset p2, Offset q1, Offset q2) {
    final d1 = _ccw(q1, q2, p1);
    final d2 = _ccw(q1, q2, p2);
    final d3 = _ccw(p1, p2, q1);
    final d4 = _ccw(p1, p2, q2);

    if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
      return true;
    }
    if (d1 == 0 && _onSegment(q1, p1, q2)) return true;
    if (d2 == 0 && _onSegment(q1, p2, q2)) return true;
    if (d3 == 0 && _onSegment(p1, q1, p2)) return true;
    if (d4 == 0 && _onSegment(p1, q2, p2)) return true;
    return false;
  }

  static double _ccw(Offset a, Offset b, Offset c) {
    return (c.dy - a.dy) * (b.dx - a.dx) - (b.dy - a.dy) * (c.dx - a.dx);
  }

  static bool _onSegment(Offset a, Offset p, Offset b) {
    return p.dx <= math.max(a.dx, b.dx) &&
        p.dx >= math.min(a.dx, b.dx) &&
        p.dy <= math.max(a.dy, b.dy) &&
        p.dy >= math.min(a.dy, b.dy);
  }

  static double _segmentDistance(Offset p1, Offset p2, Offset q1, Offset q2) {
    return math.min(
      math.min(_pointToSegmentDist(p1, q1, q2), _pointToSegmentDist(p2, q1, q2)),
      math.min(_pointToSegmentDist(q1, p1, p2), _pointToSegmentDist(q2, p1, p2)),
    );
  }

  static double _pointToSegmentDist(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq == 0) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
        .clamp(0.0, 1.0);
    final proj = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - proj).distance;
  }

  void _handlePenalty() {
    widget.feedback.error();
    _errorFlashTimer?.cancel();

    setState(() {
      _isDragging = false;
      _errorFlash = true;
      _activeStroke.clear();
      _twoPlayerStartIdx = null;

      if (_mode == _CuttingMode.solo) {
        _soloCollisions++;
        _soloLives--;
        if (_soloLives <= 0) {
          _soloGameOver = true;
          _stopwatch.stop();
          _clockTimer?.cancel();
        }
      } else {
        if (_currentPlayer == 1) {
          _p1Lives--;
          if (_p1Lives <= 0) {
            _winner = 2;
            _winReason = 'Player 1 ran out of lives!';
          } else {
            _currentPlayer = 2;
          }
        } else {
          _p2Lives--;
          if (_p2Lives <= 0) {
            _winner = 1;
            _winReason = 'Player 2 ran out of lives!';
          } else {
            _currentPlayer = 1;
          }
        }
      }
    });

    if ((_soloGameOver || _winner != null) && !_adShownForRun) {
      _adShownForRun = true;
      unawaited(widget.ads.showInterstitialAd());
    }

    _errorFlashTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _errorFlash = false);
    });
  }

  Future<void> _completeSoloRun() async {
    if (_finishing || _adShownForRun) return;
    _finishing = true;
    _adShownForRun = true;
    _isDragging = false;
    _stopwatch.stop();
    _clockTimer?.cancel();

    final totalSeconds = math.max(0.1, _stopwatch.elapsedMilliseconds / 1000.0);
    setState(() => _elapsedSeconds = totalSeconds);

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.numberConnect,
      score: totalSeconds,
      details: {
        'Mode': 'Solo 1→15',
        'Line Width': '${_thickness.label} (${_thickness.width}px)',
        'Lives Left': '$_soloLives / $_maxLives',
        'Collisions': '$_soloCollisions',
      },
      replayBuilder: (_) => NumberConnectScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameExitGuard(
      ads: widget.ads,
      isAdShownForRun: () => _adShownForRun,
      onMarkAdShown: () => _adShownForRun = true,
      onBeforeExit: () {
        _clockTimer?.cancel();
        _errorFlashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(
        title: const Text('NUMBER CUTTING 1–15'),
        actions: [
          IconButton(
            tooltip: 'New Scattered Board',
            onPressed: () {
              widget.feedback.tap();
              _resetGame(_mode);
            },
            icon: const Icon(Icons.shuffle_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Column(
            children: [
              _ModeAndThicknessBar(
                mode: _mode,
                thickness: _thickness,
                onModeChanged: (m) {
                  if (m != _mode) {
                    widget.feedback.tap();
                    _resetGame(m);
                  }
                },
                onThicknessChanged: (t) {
                  if (t != _thickness) {
                    widget.feedback.selection();
                    setState(() => _thickness = t);
                  }
                },
              ),
              const SizedBox(height: 8),
              _mode == _CuttingMode.solo
                  ? _SoloHudBar(
                      nextTarget: math.min(_totalNodes, _soloTarget),
                      cutCount: _cutNodes.length,
                      elapsedSeconds: _elapsedSeconds,
                      lives: _soloLives,
                    )
                  : _TwoPlayerHudBar(
                      currentPlayer: _currentPlayer,
                      p1Lives: _p1Lives,
                      p2Lives: _p2Lives,
                      p1Cuts: _p1Cuts,
                      p2Cuts: _p2Cuts,
                    ),
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final canvasSize = Size(
                      constraints.maxWidth,
                      constraints.maxHeight,
                    );
                    return Stack(
                      children: [
                        Container(
                          width: canvasSize.width,
                          height: canvasSize.height,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: _errorFlash
                                  ? AppColors.neonMagenta
                                  : _mode == _CuttingMode.twoPlayer
                                      ? (_currentPlayer == 1
                                          ? AppColors.neonCyan
                                          : AppColors.neonMagenta)
                                      : AppColors.neonTeal.withValues(alpha: 0.5),
                              width: 2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: (d) => _onPanStart(d, canvasSize),
                              onPanUpdate: (d) => _onPanUpdate(d, canvasSize),
                              onPanEnd: _onPanEnd,
                              child: CustomPaint(
                                size: canvasSize,
                                painter: _CuttingCanvasPainter(
                                  nodes: _nodes,
                                  lockedEdges: _lockedEdges,
                                  activeStroke: _activeStroke,
                                  activeColor: _activeStrokeColor,
                                  strokeWidth: _thickness.width,
                                  cutNodes: _cutNodes,
                                  soloMode: _mode == _CuttingMode.solo,
                                  soloTarget: _soloTarget,
                                  errorFlash: _errorFlash,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_soloGameOver) _buildSoloGameOverOverlay(),
                        if (_winner != null) _buildWinnerOverlay(),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _footerInstruction(),
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 12,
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

  String _footerInstruction() {
    if (_mode == _CuttingMode.solo) {
      return _soloAnchorIdx == null
          ? 'Touch 1 and drag continuously to cut 1 → 15 without crossing lines.'
          : 'Drag from $_soloAnchorLabel to $_soloTarget without crossing any line.';
    }
    final remaining = _totalNodes - _cutNodes.length;
    if (remaining == 1) {
      return 'P$_currentPlayer: 1 number left! Drag from any cut number to the final node.';
    }
    return 'Player $_currentPlayer turn: Drag between ANY 2 un-cut numbers without crossing lines.';
  }

  Widget _buildSoloGameOverOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.neonMagenta, width: 2),
      ),
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 52,
              color: AppColors.neonMagenta,
            ),
            const SizedBox(height: 12),
            Text(
              'Line Crossed! Out of Lives',
              textAlign: TextAlign.center,
              style: AppTypography.display(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.neonMagenta,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Cut ${_cutNodes.length} / $_totalNodes numbers.',
              style: AppTypography.mono(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                widget.feedback.tap();
                _resetGame(_CuttingMode.solo);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neonTeal,
                foregroundColor: AppColors.background,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('TRY NEW BOARD'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWinnerOverlay() {
    final winColor =
        _winner == 1 ? AppColors.neonCyan : AppColors.neonMagenta;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: winColor, width: 2),
      ),
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.emoji_events_rounded, size: 56, color: winColor),
            const SizedBox(height: 12),
            Text(
              'PLAYER $_winner WINS!',
              style: AppTypography.display(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: winColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _winReason,
              textAlign: TextAlign.center,
              style: AppTypography.mono(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                widget.feedback.tap();
                _resetGame(_CuttingMode.twoPlayer);
              },
              style: FilledButton.styleFrom(
                backgroundColor: winColor,
                foregroundColor: AppColors.background,
              ),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('REMATCH'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeAndThicknessBar extends StatelessWidget {
  const _ModeAndThicknessBar({
    required this.mode,
    required this.thickness,
    required this.onModeChanged,
    required this.onThicknessChanged,
  });

  final _CuttingMode mode;
  final _StrokeThickness thickness;
  final ValueChanged<_CuttingMode> onModeChanged;
  final ValueChanged<_StrokeThickness> onThicknessChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: _CuttingMode.values.map((m) {
                final active = m == mode;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => onModeChanged(m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: active ? AppColors.neonTeal : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        m.label,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: active
                              ? AppColors.background
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: _StrokeThickness.values.map((t) {
              final active = t == thickness;
              return GestureDetector(
                onTap: () => onThicknessChanged(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.neonCyan.withValues(alpha: 0.22)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    t.label,
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: active
                          ? AppColors.neonCyan
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SoloHudBar extends StatelessWidget {
  const _SoloHudBar({
    required this.nextTarget,
    required this.cutCount,
    required this.elapsedSeconds,
    required this.lives,
  });

  final int nextTarget;
  final int cutCount;
  final double elapsedSeconds;
  final int lives;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            cutCount >= 15 ? 'DONE!' : 'NEXT: $nextTarget',
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.neonTeal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              '${elapsedSeconds.toStringAsFixed(2)} s',
              textAlign: TextAlign.center,
              style: AppTypography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.neonCyan,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _HeartsPill(lives: lives, color: AppColors.neonMagenta),
      ],
    );
  }
}

class _TwoPlayerHudBar extends StatelessWidget {
  const _TwoPlayerHudBar({
    required this.currentPlayer,
    required this.p1Lives,
    required this.p2Lives,
    required this.p1Cuts,
    required this.p2Cuts,
  });

  final int currentPlayer;
  final int p1Lives;
  final int p2Lives;
  final int p1Cuts;
  final int p2Cuts;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _PlayerStatusCard(
            label: 'P1',
            cuts: p1Cuts,
            lives: p1Lives,
            active: currentPlayer == 1,
            color: AppColors.neonCyan,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _PlayerStatusCard(
            label: 'P2',
            cuts: p2Cuts,
            lives: p2Lives,
            active: currentPlayer == 2,
            color: AppColors.neonMagenta,
          ),
        ),
      ],
    );
  }
}

class _PlayerStatusCard extends StatelessWidget {
  const _PlayerStatusCard({
    required this.label,
    required this.cuts,
    required this.lives,
    required this.active,
    required this.color,
  });

  final String label;
  final int cuts;
  final int lives;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.14) : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? color : AppColors.border,
          width: active ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label: $cuts',
            style: AppTypography.mono(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              return Icon(
                i < lives
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 14,
                color: i < lives ? color : AppColors.textMuted,
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _HeartsPill extends StatelessWidget {
  const _HeartsPill({required this.lives, required this.color});

  final int lives;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (index) {
          final active = index < lives;
          return Padding(
            padding: EdgeInsets.only(left: index == 0 ? 0 : 4),
            child: Icon(
              active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 16,
              color: active ? color : AppColors.textMuted,
            ),
          );
        }),
      ),
    );
  }
}

class _CuttingCanvasPainter extends CustomPainter {
  const _CuttingCanvasPainter({
    required this.nodes,
    required this.lockedEdges,
    required this.activeStroke,
    required this.activeColor,
    required this.strokeWidth,
    required this.cutNodes,
    required this.soloMode,
    required this.soloTarget,
    required this.errorFlash,
  });

  final List<Offset> nodes;
  final List<_LockedEdge> lockedEdges;
  final List<Offset> activeStroke;
  final Color activeColor;
  final double strokeWidth;
  final Set<int> cutNodes;
  final bool soloMode;
  final int soloTarget;
  final bool errorFlash;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = AppColors.border.withValues(alpha: 0.3);
    const step = 28.0;
    for (var x = step; x < size.width; x += step) {
      for (var y = step; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }

    for (final edge in lockedEdges) {
      if (edge.points.length < 2) continue;
      final path = _buildPath(edge.points, size);
      final color = errorFlash ? AppColors.neonMagenta : edge.color;
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 4.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    if (activeStroke.length >= 2) {
      final path = _buildPath(activeStroke, size);
      final color = errorFlash ? AppColors.neonMagenta : activeColor;
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 5.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final radius = math.min(size.width, size.height) * 0.05;
    for (var i = 0; i < nodes.length; i++) {
      final number = i + 1;
      final center = Offset(nodes[i].dx * size.width, nodes[i].dy * size.height);
      final isCut = cutNodes.contains(i);
      final isNextSolo = soloMode && number == soloTarget && !isCut;

      final fillColor = isCut
          ? const Color(0xFF102A22)
          : isNextSolo
              ? const Color(0xFF0E2B3A)
              : AppColors.surfaceElevated;

      final borderColor = isCut
          ? AppColors.neonMint
          : isNextSolo
              ? AppColors.neonCyan
              : AppColors.border;

      if (isNextSolo) {
        canvas.drawCircle(
          center,
          radius + 5,
          Paint()..color = AppColors.neonCyan.withValues(alpha: 0.22),
        );
      }

      canvas.drawCircle(center, radius, Paint()..color = fillColor);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = isNextSolo ? 2.2 : 1.5,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: '$number',
          style: AppTypography.mono(
            fontSize: radius * 0.72,
            fontWeight: FontWeight.w800,
            color: isCut
                ? AppColors.neonMint.withValues(alpha: 0.7)
                : isNextSolo
                    ? AppColors.neonCyan
                    : AppColors.textPrimary,
          ).copyWith(
            decoration: isCut ? TextDecoration.lineThrough : null,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        center - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }
  }

  Path _buildPath(List<Offset> normalizedPoints, Size size) {
    final path = Path()
      ..moveTo(
        normalizedPoints.first.dx * size.width,
        normalizedPoints.first.dy * size.height,
      );
    for (var i = 1; i < normalizedPoints.length; i++) {
      path.lineTo(
        normalizedPoints[i].dx * size.width,
        normalizedPoints[i].dy * size.height,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _CuttingCanvasPainter oldDelegate) => true;
}
