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

enum _MathMode {
  randomMix('Random Mix'),
  addSub('Add & Sub (+ / −)'),
  multiply('Multiply (×)'),
  roots('Roots (√ / ∛)');

  const _MathMode(this.label);
  final String label;
}

class _MathQuestion {
  const _MathQuestion({
    required this.prompt,
    required this.answer,
    required this.options,
  });

  final String prompt;
  final int answer;
  final List<int> options;
}

/// 60-second progressive Speed Mental Math Blitz with 4 modes & 4 difficulty tiers.
class MentalMathScreen extends StatefulWidget {
  const MentalMathScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<MentalMathScreen> createState() => _MentalMathScreenState();
}

class _MentalMathScreenState extends State<MentalMathScreen> {
  static const double _blitzDurationSeconds = 60.0;
  static const double _wrongTimePenalty = 2.0;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _flashTimer;

  _MathMode _mode = _MathMode.randomMix;
  bool _started = false;
  bool _finishing = false;

  late _MathQuestion _question;
  int _score = 0;
  int _correct = 0;
  int _wrong = 0;
  int _streak = 0;
  int _bestStreak = 0;
  int _maxTierReached = 1;
  double _penaltySeconds = 0.0;
  double _remainingSeconds = _blitzDurationSeconds;
  bool? _lastWasCorrect;

  int get _currentTier => math.min(4, 1 + (_correct ~/ 4));
  int get _comboMultiplier => math.min(4, 1 + (_streak ~/ 3));

  @override
  void initState() {
    super.initState();
    _question = _generateQuestion(1);
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _flashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startBlitz() {
    widget.feedback.tap();
    _stopwatch
      ..reset()
      ..start();

    _score = 0;
    _correct = 0;
    _wrong = 0;
    _streak = 0;
    _bestStreak = 0;
    _maxTierReached = 1;
    _penaltySeconds = 0.0;
    _remainingSeconds = _blitzDurationSeconds;
    _question = _generateQuestion(1);

    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _finishing) return;
      final elapsed = (_stopwatch.elapsedMilliseconds / 1000.0) + _penaltySeconds;
      final remaining = _blitzDurationSeconds - elapsed;
      if (remaining <= 0) {
        _finishBlitz();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  _MathQuestion _generateQuestion(int tier) {
    final opCategory = switch (_mode) {
      _MathMode.randomMix => _random.nextInt(3), // 0=addSub, 1=mul, 2=roots
      _MathMode.addSub => 0,
      _MathMode.multiply => 1,
      _MathMode.roots => 2,
    };

    String prompt;
    int answer;

    if (opCategory == 0) {
      (prompt, answer) = _buildAddSub(tier);
    } else if (opCategory == 1) {
      (prompt, answer) = _buildMultiply(tier);
    } else {
      (prompt, answer) = _buildRoots(tier);
    }

    final options = _buildDistractors(answer, tier);
    return _MathQuestion(prompt: prompt, answer: answer, options: options);
  }

  (String, int) _buildAddSub(int tier) {
    final isAdd = _random.nextBool();
    switch (tier) {
      case 1:
        if (isAdd) {
          final a = 4 + _random.nextInt(18);
          final b = 3 + _random.nextInt(16);
          return ('$a + $b', a + b);
        } else {
          final b = 3 + _random.nextInt(14);
          final a = b + 2 + _random.nextInt(16);
          return ('$a − $b', a - b);
        }
      case 2:
        if (isAdd) {
          final a = 24 + _random.nextInt(65);
          final b = 17 + _random.nextInt(62);
          return ('$a + $b', a + b);
        } else {
          final b = 18 + _random.nextInt(49);
          final a = b + 15 + _random.nextInt(55);
          return ('$a − $b', a - b);
        }
      case 3:
        if (isAdd) {
          final a = 115 + _random.nextInt(340);
          final b = 68 + _random.nextInt(260);
          return ('$a + $b', a + b);
        } else {
          final b = 75 + _random.nextInt(210);
          final a = b + 85 + _random.nextInt(290);
          return ('$a − $b', a - b);
        }
      default:
        final a = 45 + _random.nextInt(120);
        final b = 32 + _random.nextInt(95);
        final c = 18 + _random.nextInt(65);
        return ('($a + $b) − $c', (a + b) - c);
    }
  }

  (String, int) _buildMultiply(int tier) {
    switch (tier) {
      case 1:
        final a = 2 + _random.nextInt(11);
        final b = 2 + _random.nextInt(11);
        return ('$a × $b', a * b);
      case 2:
        final a = 13 + _random.nextInt(7);
        final b = 4 + _random.nextInt(6);
        return ('$a × $b', a * b);
      case 3:
        final a = 12 + _random.nextInt(18);
        final b = 11 + _random.nextInt(9);
        return ('$a × $b', a * b);
      default:
        final a = 13 + _random.nextInt(12);
        final b = 3 + _random.nextInt(6);
        final c = 7 + _random.nextInt(23);
        if (_random.nextBool()) {
          return ('($a × $b) + $c', (a * b) + c);
        }
        return ('($a × $b) − $c', (a * b) - c);
    }
  }

  (String, int) _buildRoots(int tier) {
    switch (tier) {
      case 1:
        final n = 2 + _random.nextInt(11); // 2..12 -> up to 144
        return ('√${n * n}', n);
      case 2:
        final n = 13 + _random.nextInt(8); // 13..20 -> up to 400
        return ('√${n * n}', n);
      case 3:
        if (_random.nextInt(3) == 0) {
          final c = 2 + _random.nextInt(6); // cube roots 8..343
          return ('∛${c * c * c}', c);
        }
        final n = 21 + _random.nextInt(10); // 21..30 -> up to 900
        return ('√${n * n}', n);
      default:
        if (_random.nextBool()) {
          final n = 31 + _random.nextInt(6); // 31..36 -> 961..1296
          return ('√${n * n}', n);
        }
        final n = 14 + _random.nextInt(12); // √196..√625 + k
        final add = 6 + _random.nextInt(19);
        return ('√${n * n} + $add', n + add);
    }
  }

  List<int> _buildDistractors(int answer, int tier) {
    final set = <int>{answer};
    final deltas = tier >= 3
        ? [-20, -10, -2, -1, 1, 2, 10, 20, -12, 12]
        : [-10, -4, -2, -1, 1, 2, 4, 10, 8, -8];

    var guard = 0;
    while (set.length < 4 && guard < 80) {
      guard++;
      final delta = deltas[_random.nextInt(deltas.length)];
      final candidate = answer + delta;
      if (candidate >= 0 && candidate != answer) {
        set.add(candidate);
      }
    }
    var fallback = 1;
    while (set.length < 4) {
      final candidate = answer + fallback;
      if (!set.contains(candidate)) set.add(candidate);
      fallback++;
    }

    final list = set.toList()..shuffle(_random);
    return list;
  }

  void _onAnswerTap(int selected) {
    if (!_started || _finishing) return;

    _flashTimer?.cancel();
    final isCorrect = selected == _question.answer;

    if (isCorrect) {
      _correct++;
      _streak++;
      if (_streak > _bestStreak) _bestStreak = _streak;
      final tier = _currentTier;
      if (tier > _maxTierReached) _maxTierReached = tier;
      _score += _comboMultiplier;
      widget.feedback.tap();
    } else {
      _wrong++;
      _streak = 0;
      _penaltySeconds += _wrongTimePenalty;
      widget.feedback.error();
    }

    final nextTier = _currentTier;
    setState(() {
      _lastWasCorrect = isCorrect;
      _question = _generateQuestion(nextTier);
    });

    _flashTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _lastWasCorrect = null);
    });

    final remaining = _blitzDurationSeconds -
        (_stopwatch.elapsedMilliseconds / 1000.0) -
        _penaltySeconds;
    if (remaining <= 0) {
      _finishBlitz();
    }
  }

  Future<void> _finishBlitz() async {
    if (_finishing) return;
    _finishing = true;
    _stopwatch.stop();
    _tickTimer?.cancel();

    setState(() => _remainingSeconds = 0.0);

    final total = _correct + _wrong;
    final accuracy = total == 0 ? 0 : (_correct / total * 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.mentalMath,
      score: _score.toDouble(),
      details: {
        'Mode': _mode.label,
        'Correct': '$_correct / $total ($accuracy%)',
        'Max Tier': 'Tier $_maxTierReached',
        'Best Streak': 'x$_bestStreak',
      },
      replayBuilder: (_) => MentalMathScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_remainingSeconds / _blitzDurationSeconds).clamp(0.0, 1.0);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _tickTimer?.cancel();
        _flashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('SPEED MATH BLITZ')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: _started ? _buildActiveBlitz(progress) : _buildStartView(),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveBlitz(double progress) {
    return Column(
      children: [
        Row(
          children: [
            _MetricBox(
              label: 'TIME',
              value: '${_remainingSeconds.toStringAsFixed(1)}s',
              color: _remainingSeconds <= 8
                  ? AppColors.neonMagenta
                  : AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _MetricBox(
              label: 'SCORE',
              value: '$_score',
              color: AppColors.neonLime,
            ),
            const SizedBox(width: 8),
            _MetricBox(
              label: 'TIER $_currentTier',
              value: 'x$_comboMultiplier',
              color: AppColors.neonGold,
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: AppColors.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(
              _remainingSeconds <= 8
                  ? AppColors.neonMagenta
                  : AppColors.neonLime,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _lastWasCorrect == null
                    ? AppColors.neonLime.withValues(alpha: 0.45)
                    : _lastWasCorrect!
                        ? AppColors.neonMint
                        : AppColors.neonMagenta,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'STREAK $_streak  •  ${_mode.label.toUpperCase()}',
                    style: AppTypography.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _question.prompt,
                    style: AppTypography.mono(
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 152,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: _buildOptionButton(_question.options[0])),
                    const SizedBox(width: 12),
                    Expanded(child: _buildOptionButton(_question.options[1])),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: _buildOptionButton(_question.options[2])),
                    const SizedBox(width: 12),
                    Expanded(child: _buildOptionButton(_question.options[3])),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionButton(int value) {
    return Material(
      color: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppColors.neonLime.withValues(alpha: 0.55),
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _onAnswerTap(value),
        child: Center(
          child: Text(
            '$value',
            style: AppTypography.mono(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppColors.neonLime,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStartView() {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.neonLime.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calculate_rounded,
                size: 54,
                color: AppColors.neonLime,
              ),
              const SizedBox(height: 14),
              Text(
                '60s Mental Math Blitz',
                style: AppTypography.display(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Difficulty automatically scales from Tier 1 to Expert every 4 correct answers. Wrong answers cost −2s.',
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: _MathMode.values.map((m) {
                  final active = m == _mode;
                  return ChoiceChip(
                    label: Text(m.label),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: AppColors.neonLime.withValues(alpha: 0.22),
                    backgroundColor: AppColors.background,
                    side: BorderSide(
                      color: active ? AppColors.neonLime : AppColors.border,
                    ),
                    labelStyle: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color:
                          active ? AppColors.neonLime : AppColors.textSecondary,
                    ),
                    onSelected: (_) {
                      widget.feedback.selection();
                      setState(() => _mode = m);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startBlitz,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neonLime,
                    foregroundColor: AppColors.background,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 60s BLITZ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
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
                fontSize: 16,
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
