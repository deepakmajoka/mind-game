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

/// 5x5 Schulte Table peripheral vision and attention velocity test.
class SchulteGameScreen extends StatefulWidget {
  const SchulteGameScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<SchulteGameScreen> createState() => _SchulteGameScreenState();
}

class _SchulteGameScreenState extends State<SchulteGameScreen> {
  static const int _gridCount = 25;
  static const double _mistakePenaltySeconds = 0.50;

  final Random _random = Random();
  final Stopwatch _stopwatch = Stopwatch();

  late List<int> _numbers;
  Timer? _uiTimer;
  Timer? _wrongFlashTimer;

  bool _started = false;
  bool _finishing = false;
  int _nextNumber = 1;
  int _mistakes = 0;
  int? _wrongIndex;
  double _elapsedSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    _numbers = List<int>.generate(_gridCount, (i) => i + 1)..shuffle(_random);
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    _wrongFlashTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _startGame() {
    widget.feedback.tap();
    _stopwatch
      ..reset()
      ..start();
    _uiTimer = Timer.periodic(const Duration(milliseconds: 24), (_) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
      });
    });
    setState(() => _started = true);
  }

  void _onTileTap(int index, int value) {
    if (!_started || _finishing) return;

    if (value == _nextNumber) {
      if (_nextNumber == _gridCount) {
        _stopwatch.stop();
        _uiTimer?.cancel();
        final rawSeconds = _stopwatch.elapsedMilliseconds / 1000.0;
        final penalty = _mistakes * _mistakePenaltySeconds;
        final totalSeconds = rawSeconds + penalty;

        setState(() {
          _nextNumber++;
          _elapsedSeconds = rawSeconds;
          _finishing = true;
        });
        _finishSession(rawSeconds, penalty, totalSeconds);
      } else {
        widget.feedback.tap();
        setState(() => _nextNumber++);
      }
    } else if (value > _nextNumber) {
      widget.feedback.error();
      _wrongFlashTimer?.cancel();
      setState(() {
        _mistakes++;
        _wrongIndex = index;
      });
      _wrongFlashTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) {
          setState(() => _wrongIndex = null);
        }
      });
    }
  }

  Future<void> _finishSession(
    double rawSeconds,
    double penalty,
    double totalSeconds,
  ) async {
    final totalTaps = _gridCount + _mistakes;
    final accuracy = (_gridCount / totalTaps * 100).round();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.schulte,
      score: totalSeconds,
      details: {
        'Raw Time': '${rawSeconds.toStringAsFixed(2)} s',
        'Penalty': '+${penalty.toStringAsFixed(2)} s',
        'Mistakes': '$_mistakes',
        'Accuracy': '$accuracy%',
      },
      replayBuilder: (_) => SchulteGameScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayTime = _elapsedSeconds + (_mistakes * _mistakePenaltySeconds);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _uiTimer?.cancel();
        _wrongFlashTimer?.cancel();
        _stopwatch.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('SCHULTE TABLE')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              _HudRow(
                nextNumber: _nextNumber > _gridCount ? _gridCount : _nextNumber,
                elapsedSeconds: displayTime,
                mistakes: _mistakes,
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _started
                        ? _buildGrid()
                        : _StartOverlay(onStart: _startGame),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Fixate near the center and tap 1 → 25 using peripheral vision. (+0.50s penalty per wrong tap)',
                textAlign: TextAlign.center,
                style: AppTypography.display(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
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

  Widget _buildGrid() {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _gridCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final value = _numbers[index];
        final isFound = value < _nextNumber;
        final isWrong = _wrongIndex == index;

        final bgColor = isWrong
            ? AppColors.neonMagenta.withValues(alpha: 0.25)
            : isFound
                ? AppColors.background
                : AppColors.surfaceElevated;
        final borderColor = isWrong
            ? AppColors.neonMagenta
            : isFound
                ? AppColors.neonMint.withValues(alpha: 0.22)
                : AppColors.border;
        final textColor = isWrong
            ? AppColors.neonMagenta
            : isFound
                ? AppColors.neonMint.withValues(alpha: 0.35)
                : AppColors.textPrimary;

        return Material(
          color: bgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _onTileTap(index, value),
            child: Center(
              child: Text(
                '$value',
                style: AppTypography.mono(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HudRow extends StatelessWidget {
  const _HudRow({
    required this.nextNumber,
    required this.elapsedSeconds,
    required this.mistakes,
  });

  final int nextNumber;
  final double elapsedSeconds;
  final int mistakes;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _HudMetric(
            label: 'NEXT TARGET',
            value: '$nextNumber / 25',
            color: AppColors.neonMint,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _HudMetric(
            label: 'TIME',
            value: '${elapsedSeconds.toStringAsFixed(2)}s',
            color: AppColors.neonCyan,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _HudMetric(
            label: 'MISTAKES',
            value: '$mistakes',
            color: mistakes > 0 ? AppColors.neonMagenta : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _HudMetric extends StatelessWidget {
  const _HudMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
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
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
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
    );
  }
}

class _StartOverlay extends StatelessWidget {
  const _StartOverlay({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.neonMint.withValues(alpha: 0.45), width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.grid_view_rounded,
            size: 56,
            color: AppColors.neonMint,
          ),
          const SizedBox(height: 16),
          Text(
            '5×5 Peripheral Scan',
            style: AppTypography.display(
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap numbers 1 through 25 in ascending order as rapidly as possible.',
            textAlign: TextAlign.center,
            style: AppTypography.display(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neonMint,
              foregroundColor: AppColors.background,
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('START GRID'),
          ),
        ],
      ),
    );
  }
}
