import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/piano_sound_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _SnakeDir { up, down, left, right }

class _OrbRule {
  const _OrbRule(this.label, this.color, this.note);

  final String label;
  final Color color;
  final PianoNote note;
}

const List<_OrbRule> _targetRules = [
  _OrbRule('GREEN', AppColors.neonMint, PianoNote.c4),
  _OrbRule('CYAN', AppColors.neonCyan, PianoNote.e4),
  _OrbRule('GOLD', AppColors.neonGold, PianoNote.g4),
  _OrbRule('VIOLET', AppColors.neonViolet, PianoNote.c5),
];

const _OrbRule _distractorRule = _OrbRule('RED', AppColors.neonMagenta, PianoNote.d4);

/// New Game 1: Neon Mind Snake — 20×20 arcade grid with switching target color rules.
class NeonSnakeScreen extends StatefulWidget {
  const NeonSnakeScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<NeonSnakeScreen> createState() => _NeonSnakeScreenState();
}

class _NeonSnakeScreenState extends State<NeonSnakeScreen> {
  static const int _gridSize = 20;
  static const int _baseTickMs = 175;
  static const int _minTickMs = 88;

  final math.Random _rng = math.Random();
  late final PianoSoundService _pianoSound;

  Timer? _tickTimer;
  Timer? _finishTimer;

  bool _started = false;
  bool _finishing = false;
  bool _crashFlash = false;

  List<math.Point<int>> _snake = [];
  _SnakeDir _dir = _SnakeDir.right;
  _SnakeDir _queuedDir = _SnakeDir.right;

  math.Point<int> _targetOrb = const math.Point(14, 10);
  math.Point<int> _distractorOrb = const math.Point(14, 6);
  int _ruleIndex = 0;
  int _score = 0;

  int get _currentTickMs =>
      (_baseTickMs - (_score * 4)).clamp(_minTickMs, _baseTickMs);

  _OrbRule get _activeRule => _targetRules[_ruleIndex % _targetRules.length];

  @override
  void initState() {
    super.initState();
    _pianoSound = PianoSoundService(widget.storage);
    _resetBoard();
  }

  @override
  void dispose() {
    _stopTimers();
    unawaited(_pianoSound.dispose());
    super.dispose();
  }

  void _stopTimers() {
    _tickTimer?.cancel();
    _finishTimer?.cancel();
  }

  void _resetBoard() {
    _snake = const [
      math.Point(8, 10),
      math.Point(7, 10),
      math.Point(6, 10),
      math.Point(5, 10),
    ];
    _dir = _SnakeDir.right;
    _queuedDir = _SnakeDir.right;
    _ruleIndex = 0;
    _score = 0;
    _crashFlash = false;
    _finishing = false;
    _spawnOrbs();
  }

  void _spawnOrbs() {
    final occupied = _snake.toSet();
    final free = <math.Point<int>>[];
    for (int y = 0; y < _gridSize; y++) {
      for (int x = 0; x < _gridSize; x++) {
        final pt = math.Point(x, y);
        if (!occupied.contains(pt)) free.add(pt);
      }
    }
    free.shuffle(_rng);
    _targetOrb = free.isNotEmpty ? free[0] : const math.Point(0, 0);
    _distractorOrb = free.length > 1 ? free[1] : const math.Point(19, 19);
  }

  void _startGame() {
    _stopTimers();
    widget.feedback.tap();
    setState(() {
      _resetBoard();
      _started = true;
    });
    _scheduleNextTick();
  }

  void _scheduleNextTick() {
    _tickTimer?.cancel();
    _tickTimer = Timer(Duration(milliseconds: _currentTickMs), () {
      if (!mounted || !_started || _finishing) return;
      _step();
    });
  }

  void _setDirection(_SnakeDir next) {
    if (!_started || _finishing) return;
    final opposite = (_dir == _SnakeDir.up && next == _SnakeDir.down) ||
        (_dir == _SnakeDir.down && next == _SnakeDir.up) ||
        (_dir == _SnakeDir.left && next == _SnakeDir.right) ||
        (_dir == _SnakeDir.right && next == _SnakeDir.left);
    if (!opposite) {
      if (_queuedDir != next) {
        widget.feedback.tap();
      }
      _queuedDir = next;
    }
  }

  void _step() {
    _dir = _queuedDir;
    final head = _snake.first;
    final nextHead = switch (_dir) {
      _SnakeDir.up => math.Point(head.x, head.y - 1),
      _SnakeDir.down => math.Point(head.x, head.y + 1),
      _SnakeDir.left => math.Point(head.x - 1, head.y),
      _SnakeDir.right => math.Point(head.x + 1, head.y),
    };

    // Check wall collision
    if (nextHead.x < 0 ||
        nextHead.x >= _gridSize ||
        nextHead.y < 0 ||
        nextHead.y >= _gridSize) {
      _triggerCrash('HIT WALL');
      return;
    }

    // Check distractor orb collision
    if (nextHead == _distractorOrb) {
      _triggerCrash('ATE DISTRACTOR');
      return;
    }

    final eatingTarget = nextHead == _targetOrb;
    final bodyToCheck =
        eatingTarget ? _snake : _snake.sublist(0, _snake.length - 1);
    if (bodyToCheck.contains(nextHead)) {
      _triggerCrash('SELF COLLISION');
      return;
    }

    final updated = <math.Point<int>>[nextHead, ..._snake];
    if (!eatingTarget) {
      updated.removeLast();
    }

    setState(() {
      _snake = updated;
      if (eatingTarget) {
        _score++;
        _pianoSound.playNote(_activeRule.note);
        if (_score % 5 == 0) {
          _ruleIndex = (_ruleIndex + 1) % _targetRules.length;
          widget.feedback.success();
        } else {
          widget.feedback.tap();
        }
        _spawnOrbs();
      }
    });

    _scheduleNextTick();
  }

  void _triggerCrash(String reason) {
    if (_finishing) return;
    _tickTimer?.cancel();
    widget.feedback.error();
    setState(() {
      _finishing = true;
      _crashFlash = true;
    });

    _finishTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      ResultScreen.completeAndNavigate(
        context: context,
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
        gameType: GameType.neonSnake,
        score: _score.toDouble(),
        details: {
          'Target Orbs Eaten': '$_score',
          'Rule Shifts': '${_score ~/ 5}',
          'Ended By': reason,
        },
        replayBuilder: (_) => NeonSnakeScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final rule = _activeRule;

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('NEON MIND SNAKE'),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: rule.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: rule.color.withValues(alpha: 0.55)),
              ),
              child: Text(
                'ORBS: $_score',
                style: AppTypography.mono(fontSize: 13, color: rule.color),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: Column(
              children: [
                // Cognitive Rule Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _crashFlash
                          ? AppColors.neonMagenta
                          : rule.color.withValues(alpha: 0.65),
                      width: 1.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      _RuleBadge(
                        dotColor: rule.color,
                        text: 'EAT ${rule.label} ORB',
                        highlight: true,
                      ),
                      const Spacer(),
                      _RuleBadge(
                        dotColor: _distractorRule.color,
                        text: 'AVOID ${_distractorRule.label}',
                        highlight: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _crashFlash
                                ? AppColors.neonMagenta
                                : rule.color.withValues(alpha: 0.6),
                            width: 2,
                          ),
                        ),
                        child: Stack(
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanUpdate: (details) {
                                final dx = details.delta.dx;
                                final dy = details.delta.dy;
                                if (dx.abs() < 3 && dy.abs() < 3) return;
                                if (dx.abs() > dy.abs()) {
                                  _setDirection(
                                    dx > 0 ? _SnakeDir.right : _SnakeDir.left,
                                  );
                                } else {
                                  _setDirection(
                                    dy > 0 ? _SnakeDir.down : _SnakeDir.up,
                                  );
                                }
                              },
                              child: SizedBox.expand(
                                child: CustomPaint(
                                  painter: _SnakeBoardPainter(
                                    gridSize: _gridSize,
                                    snake: _snake,
                                    targetOrb: _targetOrb,
                                    targetColor: rule.color,
                                    distractorOrb: _distractorOrb,
                                    distractorColor: _distractorRule.color,
                                    crashFlash: _crashFlash,
                                  ),
                                ),
                              ),
                            ),
                            if (!_started)
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.background.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Center(
                                  child: ElevatedButton.icon(
                                    key: const ValueKey('snake_start_btn'),
                                    onPressed: _startGame,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.neonLime,
                                      foregroundColor: AppColors.background,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: Text(
                                      'START SNAKE',
                                      style: AppTypography.display(
                                        fontSize: 15,
                                        color: AppColors.background,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Ergonomic 72×72 Electric Neon Green arcade D-Pad
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _DPadBtn(
                      key: const ValueKey('snake_dpad_up'),
                      icon: Icons.keyboard_arrow_up_rounded,
                      onTap: () => _setDirection(_SnakeDir.up),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _DPadBtn(
                          key: const ValueKey('snake_dpad_left'),
                          icon: Icons.keyboard_arrow_left_rounded,
                          onTap: () => _setDirection(_SnakeDir.left),
                        ),
                        const SizedBox(width: 10),
                        _DPadBtn(
                          key: const ValueKey('snake_dpad_down'),
                          icon: Icons.keyboard_arrow_down_rounded,
                          onTap: () => _setDirection(_SnakeDir.down),
                        ),
                        const SizedBox(width: 10),
                        _DPadBtn(
                          key: const ValueKey('snake_dpad_right'),
                          icon: Icons.keyboard_arrow_right_rounded,
                          onTap: () => _setDirection(_SnakeDir.right),
                        ),
                      ],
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

class _RuleBadge extends StatelessWidget {
  const _RuleBadge({
    required this.dotColor,
    required this.text,
    required this.highlight,
  });

  final Color dotColor;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: dotColor,
            boxShadow: [
              BoxShadow(color: dotColor.withValues(alpha: 0.7), blurRadius: 8),
            ],
          ),
        ),
        const SizedBox(width: 7),
        Text(
          text,
          style: AppTypography.mono(
            fontSize: highlight ? 12.5 : 11.5,
            color: highlight ? dotColor : AppColors.neonMagenta,
          ),
        ),
      ],
    );
  }
}

class _DPadBtn extends StatelessWidget {
  const _DPadBtn({
    super.key,
    required this.icon,
    required this.onTap,
  });

  static const Color _neonGreen = Color(0xFF00E676);

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: const Color(0x2600E676),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _neonGreen, width: 2.0),
          boxShadow: [
            BoxShadow(
              color: _neonGreen.withValues(alpha: 0.28),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Icon(icon, size: 38, color: _neonGreen),
      ),
    );
  }
}

class _SnakeBoardPainter extends CustomPainter {
  _SnakeBoardPainter({
    required this.gridSize,
    required this.snake,
    required this.targetOrb,
    required this.targetColor,
    required this.distractorOrb,
    required this.distractorColor,
    required this.crashFlash,
  });

  final int gridSize;
  final List<math.Point<int>> snake;
  final math.Point<int> targetOrb;
  final Color targetColor;
  final math.Point<int> distractorOrb;
  final Color distractorColor;
  final bool crashFlash;

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / gridSize;
    final cellH = size.height / gridSize;

    // Subtle grid lines
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (int i = 1; i < gridSize; i++) {
      final x = i * cellW;
      final y = i * cellH;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Target Orb
    final tCenter = Offset(
      (targetOrb.x + 0.5) * cellW,
      (targetOrb.y + 0.5) * cellH,
    );
    canvas.drawCircle(
      tCenter,
      cellW * 0.44,
      Paint()..color = targetColor.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      tCenter,
      cellW * 0.34,
      Paint()..color = targetColor,
    );

    // Distractor Orb with subtle X mark
    final dCenter = Offset(
      (distractorOrb.x + 0.5) * cellW,
      (distractorOrb.y + 0.5) * cellH,
    );
    canvas.drawCircle(
      dCenter,
      cellW * 0.34,
      Paint()..color = distractorColor,
    );
    final crossPaint = Paint()
      ..color = AppColors.background
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final r = cellW * 0.16;
    canvas.drawLine(dCenter + Offset(-r, -r), dCenter + Offset(r, r), crossPaint);
    canvas.drawLine(dCenter + Offset(r, -r), dCenter + Offset(-r, r), crossPaint);

    // Snake segments
    final snakeColor = crashFlash ? AppColors.neonMagenta : targetColor;
    for (int i = snake.length - 1; i >= 0; i--) {
      final seg = snake[i];
      final isHead = i == 0;
      final rect = Rect.fromLTWH(
        seg.x * cellW + 1.5,
        seg.y * cellH + 1.5,
        cellW - 3.0,
        cellH - 3.0,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(isHead ? 6 : 4)),
        Paint()
          ..color = isHead
              ? snakeColor
              : snakeColor.withValues(alpha: math.max(0.38, 0.9 - i * 0.04)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SnakeBoardPainter oldDelegate) => true;
}
