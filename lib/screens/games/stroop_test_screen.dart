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

class _StroopColor {
  const _StroopColor(this.label, this.color);

  final String label;
  final Color color;
}

/// 30-second Stroop color-word cognitive interference sprint.
class StroopTestScreen extends StatefulWidget {
  const StroopTestScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<StroopTestScreen> createState() => _StroopTestScreenState();
}

class _StroopTestScreenState extends State<StroopTestScreen> {
  static const int _durationSeconds = 30;
  static const List<_StroopColor> _palette = [
    _StroopColor('CYAN', AppColors.neonCyan),
    _StroopColor('MAGENTA', AppColors.neonMagenta),
    _StroopColor('LIME', AppColors.neonMint),
    _StroopColor('GOLD', AppColors.neonGold),
  ];

  final Random _random = Random();
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _tickTimer;
  Timer? _flashTimer;

  bool _started = false;
  bool _finishing = false;

  int _wordIndex = 0;
  int _inkIndex = 1;
  int _score = 0;
  int _correct = 0;
  int _wrong = 0;
  int _streak = 0;
  int _bestStreak = 0;
  double _remainingSeconds = _durationSeconds.toDouble();
  bool? _lastWasCorrect;

  @override
  void initState() {
    super.initState();
    _nextPrompt();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _flashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startSprint() {
    widget.feedback.tap();
    _stopwatch
      ..reset()
      ..start();

    _tickTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _finishing) return;
      final remaining =
          _durationSeconds - (_stopwatch.elapsedMilliseconds / 1000.0);
      if (remaining <= 0) {
        _endSprint();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    _nextPrompt();
    setState(() {
      _started = true;
      _remainingSeconds = _durationSeconds.toDouble();
    });
  }

  void _nextPrompt() {
    var nextWord = _random.nextInt(_palette.length);
    var nextInk = _random.nextInt(_palette.length);

    // 75% incongruent trials to maximize Stroop interference.
    if (_random.nextDouble() < 0.75 && nextInk == nextWord) {
      nextInk = (nextWord + 1 + _random.nextInt(_palette.length - 1)) %
          _palette.length;
    }

    // Avoid repeating the exact same stimulus twice consecutively.
    if (nextWord == _wordIndex && nextInk == _inkIndex) {
      nextInk = (nextInk + 1) % _palette.length;
    }

    _wordIndex = nextWord;
    _inkIndex = nextInk;
  }

  void _onAnswer(int selectedIndex) {
    if (!_started || _finishing) return;

    final isCorrect = selectedIndex == _inkIndex;
    _flashTimer?.cancel();

    if (isCorrect) {
      _correct++;
      _streak++;
      if (_streak > _bestStreak) _bestStreak = _streak;
      final bonus = min(_streak, 10) * 10;
      _score += 100 + bonus;
      widget.feedback.tap();
    } else {
      _wrong++;
      _streak = 0;
      _score = max(0, _score - 50);
      widget.feedback.error();
    }

    setState(() {
      _lastWasCorrect = isCorrect;
      _nextPrompt();
    });

    _flashTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _lastWasCorrect = null);
    });
  }

  Future<void> _endSprint() async {
    if (_finishing) return;
    _finishing = true;
    _stopwatch.stop();
    _tickTimer?.cancel();

    setState(() => _remainingSeconds = 0.0);

    final totalAttempts = _correct + _wrong;
    final accuracy =
        totalAttempts == 0 ? 0 : (_correct / totalAttempts * 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.stroop,
      score: _score.toDouble(),
      details: {
        'Correct': '$_correct / $totalAttempts',
        'Accuracy': '$accuracy%',
        'Best Streak': 'x$_bestStreak',
        'Mistakes': '$_wrong',
      },
      replayBuilder: (_) => StroopTestScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final word = _palette[_wordIndex];
    final ink = _palette[_inkIndex];
    final progress = (_remainingSeconds / _durationSeconds).clamp(0.0, 1.0);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _tickTimer?.cancel();
        _flashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('STROOP FOCUS')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: _started
              ? Column(
                  children: [
                    Row(
                      children: [
                        _StatChip(
                          label: 'TIME',
                          value: '${_remainingSeconds.toStringAsFixed(1)}s',
                          color: _remainingSeconds <= 5
                              ? AppColors.neonMagenta
                              : AppColors.neonCyan,
                        ),
                        const SizedBox(width: 10),
                        _StatChip(
                          label: 'SCORE',
                          value: '$_score',
                          color: AppColors.neonMint,
                        ),
                        const SizedBox(width: 10),
                        _StatChip(
                          label: 'STREAK',
                          value: 'x$_streak',
                          color: AppColors.neonGold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: AppColors.surfaceElevated,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _remainingSeconds <= 5
                              ? AppColors.neonMagenta
                              : AppColors.neonCyan,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: _lastWasCorrect == null
                                ? AppColors.border
                                : _lastWasCorrect!
                                    ? AppColors.neonMint
                                    : AppColors.neonMagenta,
                            width: 2,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'TAP THE INK COLOR',
                                  style: AppTypography.mono(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  word.label,
                                  style: AppTypography.display(
                                    fontSize: 54,
                                    fontWeight: FontWeight.w900,
                                    color: ink.color,
                                    letterSpacing: 3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 156,
                      child: Column(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: _buildColorOption(0)),
                                const SizedBox(width: 12),
                                Expanded(child: _buildColorOption(1)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: _buildColorOption(2)),
                                const SizedBox(width: 12),
                                Expanded(child: _buildColorOption(3)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : _buildStartScreen(),
        ),
      ),
    ),
    );
  }

  Widget _buildColorOption(int index) {
    final option = _palette[index];
    return Material(
      color: option.color.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: option.color.withValues(alpha: 0.75),
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _onAnswer(index),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: option.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                option.label,
                style: AppTypography.mono(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: option.color,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStartScreen() {
    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: AppColors.neonMagenta.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.palette_rounded,
              size: 56,
              color: AppColors.neonMagenta,
            ),
            const SizedBox(height: 16),
            Text(
              '30s Chroma Clash',
              style: AppTypography.display(
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Ignore the written word and tap the button matching the INK COLOR as fast as possible.',
              textAlign: TextAlign.center,
              style: AppTypography.display(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'MAGENTA',
                    style: AppTypography.display(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.neonCyan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Tap CYAN',
                    style: AppTypography.mono(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neonCyan,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _startSprint,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.neonMagenta,
                  foregroundColor: AppColors.textPrimary,
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('START 30s SPRINT'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: AppTypography.mono(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
