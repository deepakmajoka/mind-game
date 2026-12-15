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

enum _DirectionQuestionKind {
  alphabetTable,
  watchDial,
}

class _DirectionQuestion {
  const _DirectionQuestion({
    required this.kind,
    required this.prompt,
    required this.answer,
    required this.options,
    this.table,
    this.clockTopLabel,
  });

  final _DirectionQuestionKind kind;
  final String prompt;
  final String answer;
  final List<String> options;
  final List<List<String>>? table;
  final String? clockTopLabel;
}

/// Railway CBAT Battery 2: Following Directions — 5x5 Alphabet Table & Watch Clock Dial (45s).
class PsychoDirectionsScreen extends StatefulWidget {
  const PsychoDirectionsScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<PsychoDirectionsScreen> createState() => _PsychoDirectionsScreenState();
}

class _PsychoDirectionsScreenState extends State<PsychoDirectionsScreen> {
  static const double _durationSeconds = 45.0;
  static const List<String> _letters = ['A', 'B', 'C', 'D', 'E'];

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _flashTimer;

  bool _started = false;
  bool _finishing = false;
  int _questionCount = 0;
  int _correct = 0;
  int _wrong = 0;
  double _remainingSeconds = _durationSeconds;
  bool? _lastWasCorrect;

  late _DirectionQuestion _question;

  @override
  void initState() {
    super.initState();
    _question = _buildQuestion(0);
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _flashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startRound() {
    widget.feedback.tap();
    _questionCount = 0;
    _correct = 0;
    _wrong = 0;
    _remainingSeconds = _durationSeconds;
    _question = _buildQuestion(0);

    _stopwatch
      ..reset()
      ..start();
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!mounted || _finishing) return;
      final remaining =
          _durationSeconds - (_stopwatch.elapsedMilliseconds / 1000.0);
      if (remaining <= 0) {
        _finishRound();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  _DirectionQuestion _buildQuestion(int index) {
    if (index.isEven) {
      return _buildTableQuestion();
    }
    return _buildWatchQuestion();
  }

  _DirectionQuestion _buildTableQuestion() {
    final perm = List<String>.from(_letters)..shuffle(_random);
    final table = List.generate(5, (r) {
      return List.generate(5, (c) => perm[(r + c) % 5]);
    });

    final rule = _random.nextInt(3);
    late String prompt;
    late String answer;

    if (rule == 0) {
      final r = _random.nextInt(5);
      final c = _random.nextInt(5);
      prompt = 'Letter at Row ${r + 1}, Column ${c + 1}?';
      answer = table[r][c];
    } else if (rule == 1) {
      // Relative to a unique letter inside a specific row.
      final r = _random.nextInt(5);
      final goRight = _random.nextBool();
      final c = goRight ? _random.nextInt(4) : 1 + _random.nextInt(4);
      final targetCol = goRight ? c + 1 : c - 1;
      final anchor = table[r][c];
      prompt =
          'Letter immediately ${goRight ? 'RIGHT' : 'LEFT'} of "$anchor" in Row ${r + 1}?';
      answer = table[r][targetCol];
    } else {
      // Multi-step movement inside the 5x5 table.
      final r = _random.nextInt(3);
      final c = _random.nextInt(3);
      final down = _random.nextBool();
      final steps = 1 + _random.nextInt(2);
      if (down) {
        prompt = '$steps ${steps == 1 ? 'step' : 'steps'} BELOW Row ${r + 1}, Col ${c + 1}?';
        answer = table[r + steps][c];
      } else {
        prompt = '$steps ${steps == 1 ? 'step' : 'steps'} RIGHT of Row ${r + 1}, Col ${c + 1}?';
        answer = table[r][c + steps];
      }
    }

    final distractors = _letters.where((l) => l != answer).toList()
      ..shuffle(_random);
    final options = [answer, ...distractors.take(3)]..shuffle(_random);

    return _DirectionQuestion(
      kind: _DirectionQuestionKind.alphabetTable,
      prompt: prompt,
      answer: answer,
      options: options,
      table: table,
    );
  }

  _DirectionQuestion _buildWatchQuestion() {
    const compassDirs = ['North', 'East', 'South', 'West'];
    const dirToSlot = {'North': 0, 'East': 3, 'South': 6, 'West': 9};

    final rule = _random.nextInt(3);
    late String prompt;
    late int answerNum;

    if (rule == 0) {
      final refDir = compassDirs[_random.nextInt(4)];
      final targetCandidates =
          compassDirs.where((d) => d != refDir).toList();
      final targetDir = targetCandidates[_random.nextInt(targetCandidates.length)];
      final slot = (dirToSlot[targetDir]! - dirToSlot[refDir]! + 12) % 12;
      answerNum = slot == 0 ? 12 : slot;
      prompt = 'If 12 points $refDir, which number points $targetDir?';
    } else if (rule == 1) {
      final start = 1 + _random.nextInt(12);
      final steps = 2 + _random.nextInt(5);
      final cw = _random.nextBool();
      answerNum = cw
          ? ((start - 1 + steps) % 12) + 1
          : ((start - 1 - steps + 12) % 12) + 1;
      prompt =
          '$steps steps ${cw ? 'CLOCKWISE' : 'COUNTER-CLOCKWISE'} from $start?';
    } else {
      final start = 1 + _random.nextInt(12);
      answerNum = ((start - 1 + 6) % 12) + 1;
      prompt = 'Which number is directly OPPOSITE $start on the dial?';
    }

    final answer = '$answerNum';
    final set = <int>{answerNum};
    while (set.length < 4) {
      set.add(1 + _random.nextInt(12));
    }
    final options = set.map((e) => '$e').toList()..shuffle(_random);

    return _DirectionQuestion(
      kind: _DirectionQuestionKind.watchDial,
      prompt: prompt,
      answer: answer,
      options: options,
      clockTopLabel: 'N',
    );
  }

  void _onSelectOption(String selected) {
    if (!_started || _finishing) return;

    final isCorrect = selected == _question.answer;
    if (isCorrect) {
      _correct++;
      widget.feedback.tap();
    } else {
      _wrong++;
      widget.feedback.error();
    }

    _flashTimer?.cancel();
    _questionCount++;
    setState(() {
      _lastWasCorrect = isCorrect;
      _question = _buildQuestion(_questionCount);
    });
    _flashTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _lastWasCorrect = null);
    });
  }

  Future<void> _finishRound() async {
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
      gameType: GameType.psychoDirections,
      score: _correct.toDouble(),
      details: {
        'Correct': '$_correct / $total',
        'Accuracy': '$accuracy%',
        'Wrong': '$_wrong',
        'Battery': 'CBAT #2',
      },
      replayBuilder: (_) => PsychoDirectionsScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_remainingSeconds / _durationSeconds).clamp(0.0, 1.0);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _tickTimer?.cancel();
        _flashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('DIRECTIONS & WATCH')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: _started ? _buildActiveTest(progress) : _buildStartView(),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveTest(double progress) {
    return Column(
      children: [
        Row(
          children: [
            _MetricChip(
              label: 'TIME',
              value: '${_remainingSeconds.toStringAsFixed(1)}s',
              color: _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonCyan,
            ),
            const SizedBox(width: 8),
            _MetricChip(
              label: 'SCORE',
              value: '$_correct',
              color: AppColors.neonGold,
            ),
            const SizedBox(width: 8),
            _MetricChip(
              label: 'TYPE',
              value: _question.kind == _DirectionQuestionKind.alphabetTable
                  ? 'TABLE'
                  : 'WATCH',
              color: AppColors.neonMint,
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
              _remainingSeconds <= 7
                  ? AppColors.neonMagenta
                  : AppColors.neonGold,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _lastWasCorrect == null
                    ? AppColors.neonGold.withValues(alpha: 0.45)
                    : _lastWasCorrect!
                        ? AppColors.neonMint
                        : AppColors.neonMagenta,
                width: 2,
              ),
            ),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: _question.kind == _DirectionQuestionKind.alphabetTable
                        ? _AlphabetTableView(table: _question.table!)
                        : AspectRatio(
                            aspectRatio: 1,
                            child: CustomPaint(
                              painter: const _WatchDialPainter(),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _question.prompt,
                  textAlign: TextAlign.center,
                  style: AppTypography.display(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 124,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: _buildOption(_question.options[0])),
                    const SizedBox(width: 10),
                    Expanded(child: _buildOption(_question.options[1])),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: _buildOption(_question.options[2])),
                    const SizedBox(width: 10),
                    Expanded(child: _buildOption(_question.options[3])),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOption(String label) {
    return Material(
      color: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.neonGold.withValues(alpha: 0.55),
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _onSelectOption(label),
        child: Center(
          child: Text(
            label,
            style: AppTypography.mono(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.neonGold,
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
              color: AppColors.neonGold.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.explore_rounded,
                size: 56,
                color: AppColors.neonGold,
              ),
              const SizedBox(height: 14),
              Text(
                'CBAT Battery #2: Directions',
                style: AppTypography.display(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '45-second speed round alternating between 5×5 Alphabet Row-Column queries and Watch Compass rotations.',
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startRound,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neonGold,
                    foregroundColor: AppColors.background,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('START 45s TEST'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlphabetTableView extends StatelessWidget {
  const _AlphabetTableView({required this.table});

  final List<List<String>> table;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.15,
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 24),
              for (var c = 0; c < 5; c++)
                Expanded(
                  child: Center(
                    child: Text(
                      'C${c + 1}',
                      style: AppTypography.mono(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.neonCyan,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Column(
              children: List.generate(5, (r) {
                return Expanded(
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Center(
                          child: Text(
                            'R${r + 1}',
                            style: AppTypography.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.neonCyan,
                            ),
                          ),
                        ),
                      ),
                      for (var c = 0; c < 5; c++)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Center(
                              child: Text(
                                table[r][c],
                                style: AppTypography.mono(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _WatchDialPainter extends CustomPainter {
  const _WatchDialPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.42;

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = AppColors.surfaceElevated,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.neonGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    const compass = {0: 'N', 3: 'E', 6: 'S', 9: 'W'};

    for (var i = 0; i < 12; i++) {
      final numLabel = i == 0 ? '12' : '$i';
      final angle = -math.pi / 2 + (2 * math.pi * i / 12);
      final dir = Offset(math.cos(angle), math.sin(angle));

      final tickStart = center + dir * (radius * 0.88);
      final tickEnd = center + dir * radius;
      canvas.drawLine(
        tickStart,
        tickEnd,
        Paint()
          ..color = compass.containsKey(i)
              ? AppColors.neonCyan
              : AppColors.textMuted
          ..strokeWidth = compass.containsKey(i) ? 2.5 : 1.5,
      );

      final numPos = center + dir * (radius * 0.68);
      final tp = TextPainter(
        text: TextSpan(
          text: numLabel,
          style: AppTypography.mono(
            fontSize: radius * 0.19,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, numPos - Offset(tp.width / 2, tp.height / 2));

      final comp = compass[i];
      if (comp != null) {
        final compPos = center + dir * (radius * 1.14);
        final cp = TextPainter(
          text: TextSpan(
            text: comp,
            style: AppTypography.mono(
              fontSize: radius * 0.16,
              fontWeight: FontWeight.w800,
              color: AppColors.neonCyan,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        cp.paint(canvas, compPos - Offset(cp.width / 2, cp.height / 2));
      }
    }

    canvas.drawCircle(
      center,
      4.5,
      Paint()..color = AppColors.neonGold,
    );
  }

  @override
  bool shouldRepaint(covariant _WatchDialPainter oldDelegate) => false;
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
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
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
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
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: AppTypography.mono(
                fontSize: 15,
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
