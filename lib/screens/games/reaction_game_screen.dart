import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _ReactionPhase {
  idle,
  waiting,
  ready,
  tooEarly,
  roundComplete,
  finishing,
}

/// 5-trial visual reflex test measuring tap latency in milliseconds.
class ReactionGameScreen extends StatefulWidget {
  const ReactionGameScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<ReactionGameScreen> createState() => _ReactionGameScreenState();
}

class _ReactionGameScreenState extends State<ReactionGameScreen> {
  static const int _totalRounds = 5;

  final Random _random = Random();
  final Stopwatch _stopwatch = Stopwatch();
  final List<int> _roundTimesMs = [];

  Timer? _delayTimer;
  _ReactionPhase _phase = _ReactionPhase.idle;
  int? _lastRoundMs;
  int _falseStarts = 0;

  @override
  void dispose() {
    _delayTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startWaiting() {
    _delayTimer?.cancel();
    _stopwatch.reset();
    widget.feedback.tap();

    setState(() {
      _phase = _ReactionPhase.waiting;
      _lastRoundMs = null;
    });

    final delayMs = 1500 + _random.nextInt(2800);
    _delayTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      _stopwatch
        ..reset()
        ..start();
      widget.feedback.selection();
      setState(() => _phase = _ReactionPhase.ready);
    });
  }

  void _handlePointerDown() {
    switch (_phase) {
      case _ReactionPhase.idle:
      case _ReactionPhase.tooEarly:
      case _ReactionPhase.roundComplete:
        _startWaiting();
      case _ReactionPhase.waiting:
        _delayTimer?.cancel();
        _falseStarts++;
        widget.feedback.error();
        setState(() => _phase = _ReactionPhase.tooEarly);
      case _ReactionPhase.ready:
        _stopwatch.stop();
        final elapsedMs = max(1, _stopwatch.elapsedMilliseconds);
        _roundTimesMs.add(elapsedMs);
        widget.feedback.success();

        if (_roundTimesMs.length >= _totalRounds) {
          setState(() {
            _lastRoundMs = elapsedMs;
            _phase = _ReactionPhase.finishing;
          });
          _finishSession();
        } else {
          setState(() {
            _lastRoundMs = elapsedMs;
            _phase = _ReactionPhase.roundComplete;
          });
        }
      case _ReactionPhase.finishing:
        break;
    }
  }

  Future<void> _finishSession() async {
    final sum = _roundTimesMs.fold<int>(0, (acc, v) => acc + v);
    final avgMs = sum / _roundTimesMs.length;
    final fastest = _roundTimesMs.reduce(min);
    final slowest = _roundTimesMs.reduce(max);

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.reaction,
      score: avgMs,
      details: {
        'Fastest': '$fastest ms',
        'Slowest': '$slowest ms',
        'Trials': '${_roundTimesMs.length}/$_totalRounds',
        'False Starts': '$_falseStarts',
      },
      replayBuilder: (_) => ReactionGameScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  Color _surfaceColor() {
    switch (_phase) {
      case _ReactionPhase.idle:
      case _ReactionPhase.roundComplete:
        return AppColors.surface;
      case _ReactionPhase.waiting:
        return const Color(0xFF2B1221);
      case _ReactionPhase.tooEarly:
        return const Color(0xFF3A101E);
      case _ReactionPhase.ready:
        return AppColors.neonMint;
      case _ReactionPhase.finishing:
        return AppColors.surfaceElevated;
    }
  }

  Color _borderColor() {
    switch (_phase) {
      case _ReactionPhase.idle:
      case _ReactionPhase.roundComplete:
        return AppColors.neonCyan.withValues(alpha: 0.45);
      case _ReactionPhase.waiting:
        return AppColors.neonMagenta.withValues(alpha: 0.7);
      case _ReactionPhase.tooEarly:
        return AppColors.neonMagenta;
      case _ReactionPhase.ready:
        return AppColors.neonMint;
      case _ReactionPhase.finishing:
        return AppColors.neonCyan;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReady = _phase == _ReactionPhase.ready;
    final foreground = isReady ? AppColors.background : AppColors.textPrimary;
    final subForeground =
        isReady ? AppColors.background.withValues(alpha: 0.8) : AppColors.textSecondary;

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _delayTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('REACTION TIME'),
        ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              _TrialProgressBar(
                total: _totalRounds,
                times: _roundTimesMs,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => _handlePointerDown(),
                  child: AnimatedContainer(
                    duration: isReady
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: _surfaceColor(),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: _borderColor(), width: 2),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _iconForPhase(),
                          size: 64,
                          color: isReady
                              ? AppColors.background
                              : _accentForPhase(),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          _headlineForPhase(),
                          textAlign: TextAlign.center,
                          style: _phase == _ReactionPhase.roundComplete ||
                                  _phase == _ReactionPhase.finishing
                              ? AppTypography.mono(
                                  fontSize: 48,
                                  fontWeight: FontWeight.w800,
                                  color: foreground,
                                )
                              : AppTypography.display(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: foreground,
                                  letterSpacing: 0.5,
                                ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _subtitleForPhase(),
                          textAlign: TextAlign.center,
                          style: AppTypography.display(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: subForeground,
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

  IconData _iconForPhase() {
    switch (_phase) {
      case _ReactionPhase.idle:
        return Icons.bolt_rounded;
      case _ReactionPhase.waiting:
        return Icons.hourglass_top_rounded;
      case _ReactionPhase.ready:
        return Icons.touch_app_rounded;
      case _ReactionPhase.tooEarly:
        return Icons.warning_amber_rounded;
      case _ReactionPhase.roundComplete:
      case _ReactionPhase.finishing:
        return Icons.speed_rounded;
    }
  }

  Color _accentForPhase() {
    switch (_phase) {
      case _ReactionPhase.idle:
      case _ReactionPhase.roundComplete:
      case _ReactionPhase.finishing:
        return AppColors.neonCyan;
      case _ReactionPhase.waiting:
      case _ReactionPhase.tooEarly:
        return AppColors.neonMagenta;
      case _ReactionPhase.ready:
        return AppColors.background;
    }
  }

  String _headlineForPhase() {
    switch (_phase) {
      case _ReactionPhase.idle:
        return 'TAP TO START';
      case _ReactionPhase.waiting:
        return 'WAIT FOR GREEN...';
      case _ReactionPhase.ready:
        return 'TAP NOW!';
      case _ReactionPhase.tooEarly:
        return 'TOO EARLY!';
      case _ReactionPhase.roundComplete:
      case _ReactionPhase.finishing:
        return '${_lastRoundMs ?? 0} ms';
    }
  }

  String _subtitleForPhase() {
    switch (_phase) {
      case _ReactionPhase.idle:
        return 'Complete 5 reflex trials. Tap the instant the panel turns neon green.';
      case _ReactionPhase.waiting:
        return 'Hold steady — do not tap before the signal.';
      case _ReactionPhase.ready:
        return 'React as fast as possible!';
      case _ReactionPhase.tooEarly:
        return 'False start! Tap anywhere to retry this trial.';
      case _ReactionPhase.roundComplete:
        return 'Trial ${_roundTimesMs.length} of $_totalRounds complete. Tap for next trial.';
      case _ReactionPhase.finishing:
        return 'Computing your neural reflex score...';
    }
  }
}

class _TrialProgressBar extends StatelessWidget {
  const _TrialProgressBar({
    required this.total,
    required this.times,
  });

  final int total;
  final List<int> times;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(total, (index) {
        final hasResult = index < times.length;
        final isCurrent = index == times.length;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: index == total - 1 ? 0 : 8),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: hasResult
                  ? AppColors.neonCyan.withValues(alpha: 0.14)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasResult
                    ? AppColors.neonCyan
                    : isCurrent
                        ? AppColors.neonCyan.withValues(alpha: 0.45)
                        : AppColors.border,
              ),
            ),
            child: Text(
              hasResult ? '${times[index]}ms' : '#${index + 1}',
              textAlign: TextAlign.center,
              style: AppTypography.mono(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: hasResult
                    ? AppColors.neonCyan
                    : isCurrent
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
              ),
            ),
          ),
        );
      }),
    );
  }
}
