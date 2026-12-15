import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _ArtTheme {
  cyberMandala('Mandala'),
  cosmicWaves('Cosmic'),
  geometricPrism('Prism'),
  sunsetGrid('Synthwave');

  const _ArtTheme(this.label);
  final String label;
}

/// 3x3 & 4x4 Picture Slide Puzzle with procedural neon art and gallery photo support.
class SlidingPuzzleScreen extends StatefulWidget {
  const SlidingPuzzleScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<SlidingPuzzleScreen> createState() => _SlidingPuzzleScreenState();
}

class _SlidingPuzzleScreenState extends State<SlidingPuzzleScreen> {
  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();
  final ImagePicker _picker = ImagePicker();

  Timer? _clockTimer;

  int _gridSize = 3; // 3x3 or 4x4
  _ArtTheme _artTheme = _ArtTheme.cyberMandala;
  ui.Image? _customPhoto;

  /// `board[pos] = tileId`; tile `total - 1` is the empty slot.
  late List<int> _board;
  int _moves = 0;
  double _elapsedSeconds = 0.0;
  bool _hasStartedMoving = false;
  bool _showNumbers = true;
  bool _peekingOriginal = false;
  bool _finishing = false;

  int get _totalTiles => _gridSize * _gridSize;
  int get _emptyTileId => _totalTiles - 1;

  @override
  void initState() {
    super.initState();
    _initSolvableBoard();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _stopwatch.stop();
    _customPhoto?.dispose();
    super.dispose();
  }

  void _initSolvableBoard() {
    _clockTimer?.cancel();
    _stopwatch
      ..stop()
      ..reset();

    final board = List<int>.generate(_totalTiles, (i) => i);
    var emptyPos = _totalTiles - 1;
    var prevPos = -1;
    final scrambleSteps = _gridSize == 3 ? 85 : 180;

    for (var step = 0; step < scrambleSteps; step++) {
      final neighbors = _adjacentPositions(emptyPos)
          .where((p) => p != prevPos)
          .toList();
      final nextPos = neighbors[_random.nextInt(neighbors.length)];
      board[emptyPos] = board[nextPos];
      board[nextPos] = _emptyTileId;
      prevPos = emptyPos;
      emptyPos = nextPos;
    }

    // Guarantee board never starts already solved.
    if (_isSolvedList(board)) {
      final neighbors = _adjacentPositions(emptyPos);
      final swapPos = neighbors.first;
      board[emptyPos] = board[swapPos];
      board[swapPos] = _emptyTileId;
    }

    setState(() {
      _board = board;
      _moves = 0;
      _elapsedSeconds = 0.0;
      _hasStartedMoving = false;
      _finishing = false;
      _peekingOriginal = false;
    });
  }

  List<int> _adjacentPositions(int pos) {
    final row = pos ~/ _gridSize;
    final col = pos % _gridSize;
    final result = <int>[];
    if (row > 0) result.add((row - 1) * _gridSize + col);
    if (row < _gridSize - 1) result.add((row + 1) * _gridSize + col);
    if (col > 0) result.add(row * _gridSize + (col - 1));
    if (col < _gridSize - 1) result.add(row * _gridSize + (col + 1));
    return result;
  }

  bool _isSolvedList(List<int> board) {
    for (var i = 0; i < board.length; i++) {
      if (board[i] != i) return false;
    }
    return true;
  }

  void _ensureClockStarted() {
    if (_hasStartedMoving) return;
    _hasStartedMoving = true;
    _stopwatch
      ..reset()
      ..start();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _finishing) return;
      setState(() {
        _elapsedSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
      });
    });
  }

  void _slideTileAtPos(int tilePos) {
    if (_finishing || _peekingOriginal) return;
    final emptyPos = _board.indexOf(_emptyTileId);
    final tileRow = tilePos ~/ _gridSize;
    final tileCol = tilePos % _gridSize;
    final emptyRow = emptyPos ~/ _gridSize;
    final emptyCol = emptyPos % _gridSize;

    final manhattan = (tileRow - emptyRow).abs() + (tileCol - emptyCol).abs();
    if (manhattan != 1) return;

    _ensureClockStarted();
    widget.feedback.tap();

    setState(() {
      _board[emptyPos] = _board[tilePos];
      _board[tilePos] = _emptyTileId;
      _moves++;
    });

    if (_isSolvedList(_board)) {
      _completePuzzle();
    }
  }

  void _handleTileSwipe(int tilePos, DragEndDetails details) {
    if (_finishing || _peekingOriginal) return;
    final velocity = details.velocity.pixelsPerSecond;
    if (velocity.distance < 80) return;

    final emptyPos = _board.indexOf(_emptyTileId);
    final tileRow = tilePos ~/ _gridSize;
    final tileCol = tilePos % _gridSize;
    final emptyRow = emptyPos ~/ _gridSize;
    final emptyCol = emptyPos % _gridSize;

    if (velocity.dx.abs() > velocity.dy.abs()) {
      final dirCol = velocity.dx > 0 ? 1 : -1;
      if (tileRow == emptyRow && tileCol + dirCol == emptyCol) {
        _slideTileAtPos(tilePos);
      }
    } else {
      final dirRow = velocity.dy > 0 ? 1 : -1;
      if (tileCol == emptyCol && tileRow + dirRow == emptyRow) {
        _slideTileAtPos(tilePos);
      }
    }
  }

  Future<void> _pickGalleryPhoto() async {
    await widget.feedback.tap();
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _customPhoto?.dispose();
        _customPhoto = frame.image;
      });
      _initSolvableBoard();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load photo from gallery.'),
          ),
        );
      }
    }
  }

  Future<void> _completePuzzle() async {
    _finishing = true;
    _stopwatch.stop();
    _clockTimer?.cancel();
    final totalSeconds = math.max(0.1, _stopwatch.elapsedMilliseconds / 1000.0);
    setState(() => _elapsedSeconds = totalSeconds);

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.slidingPuzzle,
      score: totalSeconds,
      details: {
        'Grid': '$_gridSize×$_gridSize',
        'Moves': '$_moves',
        'Time': '${totalSeconds.toStringAsFixed(1)} s',
        'Artwork': _customPhoto != null ? 'Custom Photo' : _artTheme.label,
      },
      replayBuilder: (_) => SlidingPuzzleScreen(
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
      onBeforeExit: () {
        _clockTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('PICTURE PUZZLE')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          child: Column(
            children: [
              _TopStatsRow(
                gridSize: _gridSize,
                moves: _moves,
                elapsedSeconds: _elapsedSeconds,
                onGridSizeChanged: (size) {
                  if (size != _gridSize) {
                    widget.feedback.tap();
                    _gridSize = size;
                    _initSolvableBoard();
                  }
                },
              ),
              const SizedBox(height: 10),
              _ArtworkSelectorRow(
                selectedTheme: _artTheme,
                usingCustomPhoto: _customPhoto != null,
                onSelectTheme: (theme) {
                  widget.feedback.selection();
                  setState(() {
                    _customPhoto?.dispose();
                    _customPhoto = null;
                    _artTheme = theme;
                  });
                  _initSolvableBoard();
                },
                onPickPhoto: _pickGalleryPhoto,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final boardSize = constraints.maxWidth;
                        return Container(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.neonOrange.withValues(alpha: 0.6),
                              width: 2,
                            ),
                          ),
                          padding: const EdgeInsets.all(6),
                          child: _buildPuzzleStack(boardSize - 16),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _BottomControls(
                showNumbers: _showNumbers,
                peeking: _peekingOriginal,
                onToggleNumbers: () {
                  widget.feedback.selection();
                  setState(() => _showNumbers = !_showNumbers);
                },
                onPeekChanged: (active) {
                  if (active) widget.feedback.selection();
                  setState(() => _peekingOriginal = active);
                },
                onShuffle: () {
                  widget.feedback.tap();
                  _initSolvableBoard();
                },
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildPuzzleStack(double innerSize) {
    const gap = 4.0;
    final tileSize = (innerSize - (gap * (_gridSize - 1))) / _gridSize;

    final children = <Widget>[];
    for (var pos = 0; pos < _board.length; pos++) {
      final tileId = _board[pos];
      if (tileId == _emptyTileId) continue;

      final currentRow = pos ~/ _gridSize;
      final currentCol = pos % _gridSize;
      final origRow = tileId ~/ _gridSize;
      final origCol = tileId % _gridSize;

      children.add(
        AnimatedPositioned(
          key: ValueKey<int>(tileId),
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          left: currentCol * (tileSize + gap),
          top: currentRow * (tileSize + gap),
          width: tileSize,
          height: tileSize,
          child: GestureDetector(
            onTap: () => _slideTileAtPos(pos),
            onPanEnd: (details) => _handleTileSwipe(pos, details),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildTileArtwork(origRow, origCol, tileSize),
                  if (_showNumbers)
                    Positioned(
                      top: 5,
                      left: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.neonOrange.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          '${tileId + 1}',
                          style: AppTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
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

    if (_peekingOriginal) {
      children.add(
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _customPhoto != null
                ? CustomPaint(
                    painter: _PhotoSlicePainter(
                      image: _customPhoto!,
                      gridSize: 1,
                      row: 0,
                      col: 0,
                    ),
                  )
                : CustomPaint(
                    painter: _ProceduralArtPainter(theme: _artTheme),
                  ),
          ),
        ),
      );
    }

    return Stack(children: children);
  }

  Widget _buildTileArtwork(int origRow, int origCol, double tileSize) {
    if (_customPhoto != null) {
      return CustomPaint(
        painter: _PhotoSlicePainter(
          image: _customPhoto!,
          gridSize: _gridSize,
          row: origRow,
          col: origCol,
        ),
      );
    }

    return CustomPaint(
      painter: _SlicedProceduralPainter(
        theme: _artTheme,
        gridSize: _gridSize,
        origRow: origRow,
        origCol: origCol,
      ),
    );
  }
}

class _TopStatsRow extends StatelessWidget {
  const _TopStatsRow({
    required this.gridSize,
    required this.moves,
    required this.elapsedSeconds,
    required this.onGridSizeChanged,
  });

  final int gridSize;
  final int moves;
  final double elapsedSeconds;
  final ValueChanged<int> onGridSizeChanged;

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
            children: [3, 4].map((size) {
              final active = size == gridSize;
              return GestureDetector(
                onTap: () => onGridSizeChanged(size),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active ? AppColors.neonOrange : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$size×$size',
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'MOVES $moves',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.neonOrange,
                  ),
                ),
                Text(
                  '${elapsedSeconds.toStringAsFixed(1)}s',
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neonCyan,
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

class _ArtworkSelectorRow extends StatelessWidget {
  const _ArtworkSelectorRow({
    required this.selectedTheme,
    required this.usingCustomPhoto,
    required this.onSelectTheme,
    required this.onPickPhoto,
  });

  final _ArtTheme selectedTheme;
  final bool usingCustomPhoto;
  final ValueChanged<_ArtTheme> onSelectTheme;
  final VoidCallback onPickPhoto;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ..._ArtTheme.values.map((theme) {
            final active = !usingCustomPhoto && selectedTheme == theme;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(theme.label),
                selected: active,
                selectedColor: AppColors.neonOrange.withValues(alpha: 0.24),
                backgroundColor: AppColors.surface,
                side: BorderSide(
                  color: active ? AppColors.neonOrange : AppColors.border,
                ),
                labelStyle: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? AppColors.neonOrange
                      : AppColors.textSecondary,
                ),
                showCheckmark: false,
                onSelected: (_) => onSelectTheme(theme),
              ),
            );
          }),
          ActionChip(
            avatar: Icon(
              Icons.photo_library_rounded,
              size: 16,
              color: usingCustomPhoto
                  ? AppColors.neonCyan
                  : AppColors.textSecondary,
            ),
            label: const Text('Use My Photo'),
            backgroundColor: usingCustomPhoto
                ? AppColors.neonCyan.withValues(alpha: 0.16)
                : AppColors.surface,
            side: BorderSide(
              color: usingCustomPhoto ? AppColors.neonCyan : AppColors.border,
            ),
            labelStyle: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: usingCustomPhoto
                  ? AppColors.neonCyan
                  : AppColors.textSecondary,
            ),
            onPressed: onPickPhoto,
          ),
        ],
      ),
    );
  }
}

class _BottomControls extends StatelessWidget {
  const _BottomControls({
    required this.showNumbers,
    required this.peeking,
    required this.onToggleNumbers,
    required this.onPeekChanged,
    required this.onShuffle,
  });

  final bool showNumbers;
  final bool peeking;
  final VoidCallback onToggleNumbers;
  final ValueChanged<bool> onPeekChanged;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onToggleNumbers,
            icon: Icon(
              showNumbers ? Icons.tag_rounded : Icons.hide_source_rounded,
              size: 18,
            ),
            label: Text(showNumbers ? '# ON' : '# OFF'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTapDown: (_) => onPeekChanged(true),
            onTapUp: (_) => onPeekChanged(false),
            onTapCancel: () => onPeekChanged(false),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: peeking
                    ? AppColors.neonCyan.withValues(alpha: 0.22)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: peeking ? AppColors.neonCyan : AppColors.border,
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.visibility_rounded,
                    size: 18,
                    color: peeking
                        ? AppColors.neonCyan
                        : AppColors.textPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'PEEK',
                    style: AppTypography.display(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: peeking
                          ? AppColors.neonCyan
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onShuffle,
            icon: const Icon(Icons.shuffle_rounded, size: 18),
            label: const Text('SHUFFLE'),
          ),
        ),
      ],
    );
  }
}

/// Renders a single sliced square from a user-selected [ui.Image] (center-cropped).
class _PhotoSlicePainter extends CustomPainter {
  const _PhotoSlicePainter({
    required this.image,
    required this.gridSize,
    required this.row,
    required this.col,
  });

  final ui.Image image;
  final int gridSize;
  final int row;
  final int col;

  @override
  void paint(Canvas canvas, Size size) {
    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();
    final squareSide = math.min(imgW, imgH);
    final cropLeft = (imgW - squareSide) / 2;
    final cropTop = (imgH - squareSide) / 2;

    final srcTile = squareSide / gridSize;
    final srcRect = Rect.fromLTWH(
      cropLeft + col * srcTile,
      cropTop + row * srcTile,
      srcTile,
      srcTile,
    );
    final dstRect = Offset.zero & size;

    canvas.drawImageRect(
      image,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _PhotoSlicePainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.gridSize != gridSize ||
        oldDelegate.row != row ||
        oldDelegate.col != col;
  }
}

/// Renders a single tile slice of the procedural artwork by translating the full canvas.
class _SlicedProceduralPainter extends CustomPainter {
  const _SlicedProceduralPainter({
    required this.theme,
    required this.gridSize,
    required this.origRow,
    required this.origCol,
  });

  final _ArtTheme theme;
  final int gridSize;
  final int origRow;
  final int origCol;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-origCol * size.width, -origRow * size.height);
    final fullSize = Size(size.width * gridSize, size.height * gridSize);
    _ProceduralArtPainter(theme: theme).paint(canvas, fullSize);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SlicedProceduralPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.gridSize != gridSize ||
        oldDelegate.origRow != origRow ||
        oldDelegate.origCol != origCol;
  }
}

/// Zero-asset high-contrast procedural neon artworks rendered via CustomPainter.
class _ProceduralArtPainter extends CustomPainter {
  const _ProceduralArtPainter({required this.theme});

  final _ArtTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    switch (theme) {
      case _ArtTheme.cyberMandala:
        _paintMandala(canvas, size);
      case _ArtTheme.cosmicWaves:
        _paintCosmicWaves(canvas, size);
      case _ArtTheme.geometricPrism:
        _paintGeometricPrism(canvas, size);
      case _ArtTheme.sunsetGrid:
        _paintSunsetGrid(canvas, size);
    }
  }

  void _paintMandala(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1F1147), Color(0xFF090E1C)],
        ).createShader(rect),
    );

    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide * 0.46;
    final palette = [
      AppColors.neonCyan,
      AppColors.neonViolet,
      AppColors.neonMint,
      AppColors.neonMagenta,
      AppColors.neonGold,
    ];

    for (var ring = 5; ring >= 1; ring--) {
      final r = maxR * (ring / 5.0);
      final color = palette[ring % palette.length];
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = color.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * 0.012,
      );
    }

    const petals = 12;
    for (var i = 0; i < petals; i++) {
      final angle = (2 * math.pi * i) / petals;
      final p1 = center + Offset(math.cos(angle), math.sin(angle)) * maxR * 0.2;
      final p2 = center + Offset(math.cos(angle), math.sin(angle)) * maxR;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = (i.isEven ? AppColors.neonCyan : AppColors.neonGold)
          ..strokeWidth = size.shortestSide * 0.014
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        p2,
        size.shortestSide * 0.032,
        Paint()..color = i.isEven ? AppColors.neonMagenta : AppColors.neonMint,
      );
    }

    canvas.drawCircle(
      center,
      size.shortestSide * 0.08,
      Paint()..color = AppColors.neonGold,
    );
  }

  void _paintCosmicWaves(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A192F), Color(0xFF1A103D), Color(0xFF082032)],
        ).createShader(rect),
    );

    final colors = [
      AppColors.neonCyan,
      AppColors.neonMint,
      AppColors.neonViolet,
      AppColors.neonSky,
      AppColors.neonMagenta,
    ];

    for (var layer = 0; layer < 5; layer++) {
      final path = Path();
      final baseY = size.height * (0.18 + layer * 0.16);
      final amp = size.height * 0.08;
      path.moveTo(0, size.height);
      path.lineTo(0, baseY);
      for (var x = 0.0; x <= size.width; x += size.width / 24) {
        final t = (x / size.width) * math.pi * 2 + layer * 0.85;
        final y = baseY + math.sin(t) * amp;
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.close();

      canvas.drawPath(
        path,
        Paint()..color = colors[layer].withValues(alpha: 0.34),
      );

      final strokePath = Path();
      for (var x = 0.0; x <= size.width; x += size.width / 24) {
        final t = (x / size.width) * math.pi * 2 + layer * 0.85;
        final y = baseY + math.sin(t) * amp;
        if (x == 0) {
          strokePath.moveTo(x, y);
        } else {
          strokePath.lineTo(x, y);
        }
      }
      canvas.drawPath(
        strokePath,
        Paint()
          ..color = colors[layer]
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * 0.015,
      );
    }

    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.22),
      size.shortestSide * 0.11,
      Paint()..color = AppColors.neonGold,
    );
  }

  void _paintGeometricPrism(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF0D1324));

    final w = size.width;
    final h = size.height;
    final facets = <(List<Offset>, Color)>[
      ([Offset(0, 0), Offset(w * 0.5, 0), Offset(w * 0.32, h * 0.42)], AppColors.neonCyan),
      ([Offset(w * 0.5, 0), Offset(w, 0), Offset(w * 0.68, h * 0.38)], AppColors.neonViolet),
      ([Offset(0, 0), Offset(w * 0.32, h * 0.42), Offset(0, h * 0.62)], AppColors.neonBlue),
      ([Offset(w * 0.5, 0), Offset(w * 0.68, h * 0.38), Offset(w * 0.32, h * 0.42)], AppColors.neonGold),
      ([Offset(w, 0), Offset(w, h * 0.58), Offset(w * 0.68, h * 0.38)], AppColors.neonMagenta),
      ([Offset(0, h * 0.62), Offset(w * 0.32, h * 0.42), Offset(w * 0.5, h * 0.7)], AppColors.neonMint),
      ([Offset(w * 0.32, h * 0.42), Offset(w * 0.68, h * 0.38), Offset(w * 0.5, h * 0.7)], AppColors.neonOrange),
      ([Offset(w * 0.68, h * 0.38), Offset(w, h * 0.58), Offset(w * 0.5, h * 0.7)], AppColors.neonSky),
      ([Offset(0, h * 0.62), Offset(w * 0.5, h * 0.7), Offset(w * 0.28, h)], AppColors.neonViolet),
      ([Offset(w * 0.5, h * 0.7), Offset(w, h * 0.58), Offset(w * 0.75, h)], AppColors.neonCyan),
      ([Offset(0, h * 0.62), Offset(w * 0.28, h), Offset(0, h)], AppColors.neonGold),
      ([Offset(w * 0.28, h), Offset(w * 0.5, h * 0.7), Offset(w * 0.75, h)], AppColors.neonMagenta),
      ([Offset(w * 0.75, h), Offset(w, h * 0.58), Offset(w, h)], AppColors.neonMint),
    ];

    for (final (pts, color) in facets) {
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.75));
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF0B0F19)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * 0.012,
      );
    }
  }

  void _paintSunsetGrid(Canvas canvas, Size size) {
    final horizon = size.height * 0.56;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, horizon),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14092E), Color(0xFF541357), Color(0xFFFF2E63)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizon)),
    );

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, horizon));
    final sunCenter = Offset(size.width / 2, horizon * 0.72);
    final sunRadius = size.shortestSide * 0.24;
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.neonGold, AppColors.neonOrange, AppColors.neonMagenta],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: sunRadius)),
    );
    for (var i = 0; i < 4; i++) {
      final stripeY = horizon * 0.65 + i * (sunRadius * 0.22);
      canvas.drawRect(
        Rect.fromLTWH(0, stripeY, size.width, size.height * 0.018),
        Paint()..color = const Color(0xFF3E0F47),
      );
    }
    canvas.restore();

    canvas.drawRect(
      Rect.fromLTWH(0, horizon, size.width, size.height - horizon),
      Paint()..color = const Color(0xFF0A0F24),
    );

    final gridPaint = Paint()
      ..color = AppColors.neonCyan
      ..strokeWidth = size.shortestSide * 0.008;

    for (var i = -5; i <= 5; i++) {
      final topX = size.width / 2 + i * (size.width * 0.06);
      final bottomX = size.width / 2 + i * (size.width * 0.22);
      canvas.drawLine(
        Offset(topX, horizon),
        Offset(bottomX, size.height),
        gridPaint,
      );
    }

    for (var r = 0; r < 6; r++) {
      final t = (r / 5.0);
      final y = horizon + (size.height - horizon) * (t * t);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    canvas.drawLine(
      Offset(0, horizon),
      Offset(size.width, horizon),
      Paint()
        ..color = AppColors.neonMagenta
        ..strokeWidth = size.shortestSide * 0.015,
    );
  }

  @override
  bool shouldRepaint(covariant _ProceduralArtPainter oldDelegate) {
    return oldDelegate.theme != theme;
  }
}
