import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../result_screen.dart';

enum _CardGridMode { grid4x4, grid4x5 }

enum _CardPhase { preview, playing, completed }

class _MemoryCardItem {
  _MemoryCardItem({
    required this.id,
    required this.symbolIndex,
    this.faceUp = true,
  });

  final int id;
  final int symbolIndex;
  bool faceUp;
  bool matched = false;
}

class _SymbolSpec {
  const _SymbolSpec(this.name, this.color);

  final String name;
  final Color color;
}

const List<_SymbolSpec> _cardSymbols = [
  _SymbolSpec('Lightning', AppColors.neonGold),
  _SymbolSpec('Diamond', AppColors.neonCyan),
  _SymbolSpec('Hourglass', AppColors.neonOrange),
  _SymbolSpec('Infinity', AppColors.neonViolet),
  _SymbolSpec('Atom', AppColors.neonSky),
  _SymbolSpec('Crown', AppColors.neonRose),
  _SymbolSpec('Target', AppColors.neonMagenta),
  _SymbolSpec('Star', AppColors.neonMint),
  _SymbolSpec('Hexagon', AppColors.neonTeal),
  _SymbolSpec('Wave', AppColors.neonLime),
];

/// Game C: Card Flip Pair Match — 3D Y-axis card flip memory with 10 geometric neon icons.
class CardFlipMemoryScreen extends StatefulWidget {
  const CardFlipMemoryScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<CardFlipMemoryScreen> createState() => _CardFlipMemoryScreenState();
}

class _CardFlipMemoryScreenState extends State<CardFlipMemoryScreen> {
  final Random _rng = Random();
  final Stopwatch _stopwatch = Stopwatch();

  _CardGridMode _mode = _CardGridMode.grid4x4;
  _CardPhase _phase = _CardPhase.preview;
  List<_MemoryCardItem> _cards = [];

  int? _firstIndex;
  int? _secondIndex;
  bool _mismatchHold = false;
  int _moves = 0;
  int _pairsFound = 0;

  Timer? _previewTimer;
  Timer? _mismatchTimer;
  Timer? _clockTimer;
  Timer? _finishTimer;

  int get _cols => 4;
  int get _rows => _mode == _CardGridMode.grid4x4 ? 4 : 5;
  int get _pairCount => (_cols * _rows) ~/ 2;

  @override
  void initState() {
    super.initState();
    _setupRound(_mode);
  }

  @override
  void dispose() {
    _cancelTimers();
    _stopwatch.stop();
    super.dispose();
  }

  void _cancelTimers() {
    _previewTimer?.cancel();
    _mismatchTimer?.cancel();
    _clockTimer?.cancel();
    _finishTimer?.cancel();
  }

  void _setupRound(_CardGridMode mode) {
    _cancelTimers();
    _stopwatch
      ..stop()
      ..reset();

    final pairIndices = List<int>.generate(_cardSymbols.length, (i) => i)
      ..shuffle(_rng);
    final chosen = pairIndices.take(mode == _CardGridMode.grid4x4 ? 8 : 10).toList();
    final deck = <int>[...chosen, ...chosen]..shuffle(_rng);

    setState(() {
      _mode = mode;
      _phase = _CardPhase.preview;
      _firstIndex = null;
      _secondIndex = null;
      _mismatchHold = false;
      _moves = 0;
      _pairsFound = 0;
      _cards = List<_MemoryCardItem>.generate(
        deck.length,
        (idx) => _MemoryCardItem(
          id: idx,
          symbolIndex: deck[idx],
          faceUp: true,
        ),
      );
    });

    // Brief 1.5s face-up memorization flash before flipping all cards face-down.
    _previewTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      for (final card in _cards) {
        card.faceUp = false;
      }
      _stopwatch.start();
      _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || _phase != _CardPhase.playing) return;
        setState(() {});
      });
      setState(() => _phase = _CardPhase.playing);
    });
  }

  void _onCardPointerDown(int index) {
    if (_phase != _CardPhase.playing || _mismatchHold) return;
    final card = _cards[index];
    if (card.matched || card.faceUp) return;

    widget.feedback.tap();

    if (_firstIndex == null) {
      setState(() {
        card.faceUp = true;
        _firstIndex = index;
      });
      return;
    }

    final firstIdx = _firstIndex!;
    if (firstIdx == index) return;

    setState(() {
      card.faceUp = true;
      _secondIndex = index;
      _moves++;
    });

    final firstCard = _cards[firstIdx];
    if (firstCard.symbolIndex == card.symbolIndex) {
      firstCard.matched = true;
      card.matched = true;
      _pairsFound++;
      _firstIndex = null;
      _secondIndex = null;

      if (_pairsFound >= _pairCount) {
        _stopwatch.stop();
        _clockTimer?.cancel();
        widget.feedback.success();
        setState(() => _phase = _CardPhase.completed);

        final elapsedSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
        _finishTimer = Timer(const Duration(milliseconds: 650), () {
          if (!mounted) return;
          ResultScreen.completeAndNavigate(
            context: context,
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
            gameType: GameType.cardFlipMemory,
            score: elapsedSeconds,
            details: {
              'Grid': _mode == _CardGridMode.grid4x4 ? '4×4 (8 Pairs)' : '4×5 (10 Pairs)',
              'Pairs Matched': '$_pairsFound / $_pairCount',
              'Total Flips': '$_moves',
              'Time': '${elapsedSeconds.toStringAsFixed(1)} s',
            },
            replayBuilder: (_) => CardFlipMemoryScreen(
              storage: widget.storage,
              feedback: widget.feedback,
              ads: widget.ads,
            ),
          );
        });
      } else {
        widget.feedback.success();
        setState(() {});
      }
    } else {
      _mismatchHold = true;
      widget.feedback.error();
      setState(() {});
      _mismatchTimer = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        setState(() {
          _cards[firstIdx].faceUp = false;
          _cards[index].faceUp = false;
          _firstIndex = null;
          _secondIndex = null;
          _mismatchHold = false;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.cardFlipMemory);
    final elapsedText = (_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          'CARD FLIP MATCH',
          style: AppTypography.display(fontSize: 18, letterSpacing: 1.0),
        ),
        actions: [
          IconButton(
            tooltip: 'Restart Round',
            onPressed: () {
              widget.feedback.tap();
              _setupRound(_mode);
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
              '${elapsedText}s',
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
                  _GridModeChip(
                    key: const ValueKey('card_mode_4x4'),
                    label: '4×4 (8 Pairs)',
                    selected: _mode == _CardGridMode.grid4x4,
                    accent: accent,
                    onTap: () {
                      if (_mode != _CardGridMode.grid4x4) {
                        widget.feedback.selection();
                        _setupRound(_CardGridMode.grid4x4);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _GridModeChip(
                    key: const ValueKey('card_mode_4x5'),
                    label: '4×5 (10 Pairs)',
                    selected: _mode == _CardGridMode.grid4x5,
                    accent: accent,
                    onTap: () {
                      if (_mode != _CardGridMode.grid4x5) {
                        widget.feedback.selection();
                        _setupRound(_CardGridMode.grid4x5);
                      }
                    },
                  ),
                  const Spacer(),
                  Text(
                    _phase == _CardPhase.preview
                        ? 'MEMORIZE!'
                        : '$_pairsFound/$_pairCount • $_moves FLIPS',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: _phase == _CardPhase.preview
                          ? AppColors.neonGold
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Column(
                  children: [
                    for (int r = 0; r < _rows; r++) ...[
                      if (r > 0) const SizedBox(height: 8),
                      Expanded(
                        child: Row(
                          children: [
                            for (int c = 0; c < _cols; c++) ...[
                              if (c > 0) const SizedBox(width: 8),
                              Expanded(
                                child: _buildFlipCard(r * _cols + c, accent),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlipCard(int index, Color accent) {
    final card = _cards[index];
    final bool isShown = card.faceUp || card.matched;
    final bool isMismatch = _mismatchHold &&
        (_firstIndex == index || _secondIndex == index);

    return Listener(
      key: ValueKey('memory_card_$index'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _onCardPointerDown(index),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: isShown ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          final showFront = value >= 0.5;
          final angle = showFront ? (1.0 - value) * pi : value * pi;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0014)
              ..rotateY(angle),
            child: showFront
                ? _CardFrontFace(
                    symbolIndex: card.symbolIndex,
                    matched: card.matched,
                    isMismatch: isMismatch,
                  )
                : _CardBackFace(accent: accent),
          );
        },
      ),
    );
  }
}

class _GridModeChip extends StatelessWidget {
  const _GridModeChip({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : AppColors.border,
          ),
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

class _CardBackFace extends StatelessWidget {
  const _CardBackFace({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.surfaceElevated, AppColors.surface],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.4),
      ),
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.4),
          ),
          child: Center(
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.6),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardFrontFace extends StatelessWidget {
  const _CardFrontFace({
    required this.symbolIndex,
    required this.matched,
    required this.isMismatch,
  });

  final int symbolIndex;
  final bool matched;
  final bool isMismatch;

  @override
  Widget build(BuildContext context) {
    final spec = _cardSymbols[symbolIndex % _cardSymbols.length];
    final borderColor = isMismatch
        ? const Color(0xFFFF1E42)
        : matched
            ? AppColors.neonMint
            : spec.color.withValues(alpha: 0.75);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: matched
            ? AppColors.neonMint.withValues(alpha: 0.14)
            : isMismatch
                ? const Color(0xFFFF1E42).withValues(alpha: 0.18)
                : AppColors.surfaceElevated,
        border: Border.all(
          color: borderColor,
          width: matched || isMismatch ? 2.2 : 1.5,
        ),
      ),
      padding: const EdgeInsets.all(10),
      child: CustomPaint(
        painter: _NeonSymbolPainter(
          symbolIndex: symbolIndex,
          color: isMismatch ? const Color(0xFFFF1E42) : spec.color,
        ),
      ),
    );
  }
}

class _NeonSymbolPainter extends CustomPainter {
  _NeonSymbolPainter({
    required this.symbolIndex,
    required this.color,
  });

  final int symbolIndex;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = min(size.width, size.height) * 0.38;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;

    switch (symbolIndex % 10) {
      case 0: // Lightning
        final p = Path()
          ..moveTo(c.dx + r * 0.18, c.dy - r)
          ..lineTo(c.dx - r * 0.52, c.dy + r * 0.08)
          ..lineTo(c.dx + r * 0.04, c.dy + r * 0.08)
          ..lineTo(c.dx - r * 0.18, c.dy + r)
          ..lineTo(c.dx + r * 0.52, c.dy - r * 0.08)
          ..lineTo(c.dx - r * 0.04, c.dy - r * 0.08)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 1: // Diamond
        final p = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.85, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r * 0.85, c.dy)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 2: // Hourglass
        final p = Path()
          ..moveTo(c.dx - r * 0.72, c.dy - r * 0.85)
          ..lineTo(c.dx + r * 0.72, c.dy - r * 0.85)
          ..lineTo(c.dx - r * 0.72, c.dy + r * 0.85)
          ..lineTo(c.dx + r * 0.72, c.dy + r * 0.85)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 3: // Infinity
        final left = Offset(c.dx - r * 0.44, c.dy);
        final right = Offset(c.dx + r * 0.44, c.dy);
        canvas.drawCircle(left, r * 0.42, fill);
        canvas.drawCircle(right, r * 0.42, fill);
        canvas.drawCircle(left, r * 0.42, stroke);
        canvas.drawCircle(right, r * 0.42, stroke);
      case 4: // Atom
        canvas.drawCircle(c, r * 0.2, Paint()..color = color);
        for (int i = 0; i < 3; i++) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(i * pi / 3);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: r * 1.9, height: r * 0.72),
            stroke,
          );
          canvas.restore();
        }
      case 5: // Crown
        final p = Path()
          ..moveTo(c.dx - r * 0.85, c.dy + r * 0.55)
          ..lineTo(c.dx - r * 0.85, c.dy - r * 0.45)
          ..lineTo(c.dx - r * 0.35, c.dy + r * 0.05)
          ..lineTo(c.dx, c.dy - r * 0.75)
          ..lineTo(c.dx + r * 0.35, c.dy + r * 0.05)
          ..lineTo(c.dx + r * 0.85, c.dy - r * 0.45)
          ..lineTo(c.dx + r * 0.85, c.dy + r * 0.55)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 6: // Target
        canvas.drawCircle(c, r * 0.92, stroke);
        canvas.drawCircle(c, r * 0.52, stroke);
        canvas.drawCircle(c, r * 0.18, Paint()..color = color);
      case 7: // Star
        final p = Path();
        for (int i = 0; i < 10; i++) {
          final radius = i.isEven ? r : r * 0.44;
          final a = -pi / 2 + i * pi / 5;
          final pt = Offset(c.dx + cos(a) * radius, c.dy + sin(a) * radius);
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        p.close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      case 8: // Hexagon
        final p = Path();
        for (int i = 0; i < 6; i++) {
          final a = -pi / 2 + i * pi / 3;
          final pt = Offset(c.dx + cos(a) * r, c.dy + sin(a) * r);
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        p.close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
      default: // Wave
        for (int row = -1; row <= 1; row += 2) {
          final dy = c.dy + row * r * 0.32;
          final p = Path()
            ..moveTo(c.dx - r * 0.9, dy)
            ..quadraticBezierTo(c.dx - r * 0.45, dy - r * 0.5, c.dx, dy)
            ..quadraticBezierTo(c.dx + r * 0.45, dy + r * 0.5, c.dx + r * 0.9, dy);
          canvas.drawPath(p, stroke);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _NeonSymbolPainter oldDelegate) =>
      oldDelegate.symbolIndex != symbolIndex || oldDelegate.color != color;
}
