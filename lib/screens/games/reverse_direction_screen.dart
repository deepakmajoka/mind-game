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

enum _ArrowDir {
  up('UP', Icons.arrow_upward_rounded),
  down('DOWN', Icons.arrow_downward_rounded),
  left('LEFT', Icons.arrow_back_rounded),
  right('RIGHT', Icons.arrow_forward_rounded);

  const _ArrowDir(this.label, this.icon);
  final String label;
  final IconData icon;

  _ArrowDir get opposite => switch (this) {
        _ArrowDir.up => _ArrowDir.down,
        _ArrowDir.down => _ArrowDir.up,
        _ArrowDir.left => _ArrowDir.right,
        _ArrowDir.right => _ArrowDir.left,
      };
}

/// New Game 5: Reverse Direction Reflex — 45s Stroop-style SAME (Green) vs OPPOSITE (Red) blitz.
class ReverseDirectionScreen extends StatefulWidget {
  const ReverseDirectionScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<ReverseDirectionScreen> createState() => _ReverseDirectionScreenState();
}

class _ReverseDirectionScreenState extends State<ReverseDirectionScreen> {
  static const double _roundDurationSeconds = 45.0;

  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _flashTimer;

  bool _started = false;
  bool _finishing = false;

  _ArrowDir _arrowDir = _ArrowDir.up;
  bool _isOpposite = false; // false = Green SAME, true = Red OPPOSITE

  int _score = 0;
  int _correct = 0;
  int _wrong = 0;
  double _remainingSeconds = _roundDurationSeconds;
  bool? _lastFeedback;

  @override
  void initState() {
    super.initState();
    _nextPrompt();
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _tickTimer?.cancel();
    _flashTimer?.cancel();
    _stopwatch.stop();
  }

  void _nextPrompt() {
    _arrowDir = _ArrowDir.values[_rng.nextInt(_ArrowDir.values.length)];
    _isOpposite = _rng.nextBool();
  }

  void _startRound() {
    _stopTimers();
    widget.feedback.tap();
    _score = 0;
    _correct = 0;
    _wrong = 0;
    _remainingSeconds = _roundDurationSeconds;
    _lastFeedback = null;
    _nextPrompt();

    _stopwatch
      ..reset()
      ..start();

    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _finishing) return;
      final remaining =
          _roundDurationSeconds - (_stopwatch.elapsedMilliseconds / 1000.0);
      if (remaining <= 0) {
        _finishRound();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  void _onDirectionDown(_ArrowDir tapped) {
    if (!_started || _finishing) return;

    final expected = _isOpposite ? _arrowDir.opposite : _arrowDir;
    final hit = tapped == expected;

    if (hit) {
      _score++;
      _correct++;
      widget.feedback.tap();
    } else {
      _score = math.max(0, _score - 1);
      _wrong++;
      widget.feedback.error();
    }

    _flashTimer?.cancel();
    setState(() {
      _lastFeedback = hit;
      _nextPrompt();
    });

    _flashTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _lastFeedback = null);
    });
  }

  Future<void> _finishRound() async {
    if (_finishing) return;
    _finishing = true;
    _stopTimers();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.reverseDirection,
      score: _score.toDouble(),
      details: {
        'Net Score': '$_score pts',
        'Correct Taps': '$_correct',
        'Wrong Taps': '$_wrong',
        'Duration': '45.0 s',
      },
      replayBuilder: (_) => ReverseDirectionScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.reverseDirection);
    final progress = (_remainingSeconds / _roundDurationSeconds).clamp(0.0, 1.0);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('REVERSE REFLEX'),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
              ),
              child: Text(
                '${_remainingSeconds.toStringAsFixed(1)}s',
                style: AppTypography.mono(
                  fontSize: 13,
                  color: _remainingSeconds <= 8 ? AppColors.neonMagenta : accent,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: _started
                ? _buildActiveBlitz(progress)
                : _buildStartView(accent),
          ),
        ),
      ),
    );
  }

  Widget _buildStartView(Color accent) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: accent.withValues(alpha: 0.5), width: 1.6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_horiz_rounded, size: 54, color: accent),
            const SizedBox(height: 12),
            Text(
              '45s REVERSE DIRECTION REFLEX',
              textAlign: TextAlign.center,
              style: AppTypography.display(fontSize: 21),
            ),
            const SizedBox(height: 10),
            Text(
              'GREEN "SAME" FRAME → Tap the arrow direction.\n'
              'RED "OPPOSITE" FRAME → Tap the exact OPPOSITE direction!\n'
              '+1 correct • −1 wrong tap',
              textAlign: TextAlign.center,
              style: AppTypography.display(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                key: const ValueKey('reverse_start_btn'),
                onPressed: _startRound,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: AppColors.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  'START BLITZ',
                  style: AppTypography.display(
                    fontSize: 16,
                    color: AppColors.background,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveBlitz(double progress) {
    final frameColor =
        _isOpposite ? const Color(0xFFFF1E42) : AppColors.neonMint;
    final ruleTitle = _isOpposite ? 'OPPOSITE' : 'SAME';

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SCORE: $_score PTS',
              style: AppTypography.mono(fontSize: 13.5, color: AppColors.neonMint),
            ),
            Text(
              '$_correct HIT • $_wrong ERR',
              style: AppTypography.mono(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(
              _remainingSeconds <= 8 ? AppColors.neonMagenta : frameColor,
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Central Prompt Card
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            width: double.infinity,
            decoration: BoxDecoration(
              color: _lastFeedback == true
                  ? AppColors.neonMint.withValues(alpha: 0.14)
                  : _lastFeedback == false
                      ? const Color(0xFFFF1E42).withValues(alpha: 0.18)
                      : AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: frameColor, width: 3.0),
              boxShadow: [
                BoxShadow(
                  color: frameColor.withValues(alpha: 0.25),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: frameColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: frameColor),
                  ),
                  child: Text(
                    ruleTitle,
                    style: AppTypography.mono(
                      fontSize: 15,
                      color: frameColor,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Icon(
                  _arrowDir.icon,
                  size: 86,
                  color: frameColor,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // 4 Large Zero-Latency Directional Buttons (2x2 Grid for max tap comfort)
        SizedBox(
          height: 136,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _DirActionBtn(
                      key: const ValueKey('rev_btn_up'),
                      dir: _ArrowDir.up,
                      onDown: _onDirectionDown,
                    ),
                    const SizedBox(width: 10),
                    _DirActionBtn(
                      key: const ValueKey('rev_btn_down'),
                      dir: _ArrowDir.down,
                      onDown: _onDirectionDown,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Row(
                  children: [
                    _DirActionBtn(
                      key: const ValueKey('rev_btn_left'),
                      dir: _ArrowDir.left,
                      onDown: _onDirectionDown,
                    ),
                    const SizedBox(width: 10),
                    _DirActionBtn(
                      key: const ValueKey('rev_btn_right'),
                      dir: _ArrowDir.right,
                      onDown: _onDirectionDown,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DirActionBtn extends StatelessWidget {
  const _DirActionBtn({
    super.key,
    required this.dir,
    required this.onDown,
  });

  final _ArrowDir dir;
  final ValueChanged<_ArrowDir> onDown;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onDown(dir),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.neonCyan.withValues(alpha: 0.45),
              width: 1.6,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(dir.icon, size: 28, color: AppColors.neonCyan),
              const SizedBox(width: 8),
              Text(
                dir.label,
                style: AppTypography.mono(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
