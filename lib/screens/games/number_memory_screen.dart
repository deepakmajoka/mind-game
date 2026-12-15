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

enum _MemoryPhase {
  memorize,
  recall,
  roundPassed,
  gameOver,
}

/// Progressive Digit Span working memory test with custom neon keypad.
class NumberMemoryScreen extends StatefulWidget {
  const NumberMemoryScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<NumberMemoryScreen> createState() => _NumberMemoryScreenState();
}

class _NumberMemoryScreenState extends State<NumberMemoryScreen>
    with SingleTickerProviderStateMixin {
  final Random _random = Random();
  late final AnimationController _countdownController;
  Timer? _phaseTimer;

  int _level = 1; // Level 1 = 3 digits
  String _targetDigits = '';
  String _enteredDigits = '';
  _MemoryPhase _phase = _MemoryPhase.memorize;

  int get _digitCount => _level + 2;

  @override
  void initState() {
    super.initState();
    _countdownController = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _phase == _MemoryPhase.memorize &&
            mounted) {
          setState(() => _phase = _MemoryPhase.recall);
        }
      });
    _startLevel();
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _countdownController.dispose();
    super.dispose();
  }

  void _startLevel() {
    _phaseTimer?.cancel();
    final buffer = StringBuffer();
    for (var i = 0; i < _digitCount; i++) {
      // Avoid leading zero on first digit for natural number readability.
      buffer.write(i == 0 ? 1 + _random.nextInt(9) : _random.nextInt(10));
    }

    final durationMs = 1400 + (_digitCount * 380);
    _countdownController.duration = Duration(milliseconds: durationMs);
    _countdownController.forward(from: 0);

    setState(() {
      _targetDigits = buffer.toString();
      _enteredDigits = '';
      _phase = _MemoryPhase.memorize;
    });
  }

  void _onDigitPressed(String digit) {
    if (_phase != _MemoryPhase.recall) return;
    if (_enteredDigits.length >= _digitCount + 2) return;
    widget.feedback.tap();
    setState(() => _enteredDigits += digit);
  }

  void _onBackspace() {
    if (_phase != _MemoryPhase.recall || _enteredDigits.isEmpty) return;
    widget.feedback.selection();
    setState(() {
      _enteredDigits = _enteredDigits.substring(0, _enteredDigits.length - 1);
    });
  }

  void _onClear() {
    if (_phase != _MemoryPhase.recall || _enteredDigits.isEmpty) return;
    widget.feedback.selection();
    setState(() => _enteredDigits = '');
  }

  void _onSubmit() {
    if (_phase != _MemoryPhase.recall || _enteredDigits.isEmpty) return;

    if (_enteredDigits == _targetDigits) {
      widget.feedback.success();
      setState(() => _phase = _MemoryPhase.roundPassed);
      _phaseTimer = Timer(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        _level++;
        _startLevel();
      });
    } else {
      widget.feedback.error();
      setState(() => _phase = _MemoryPhase.gameOver);
      final bestClearedDigits = _level == 1 ? 0 : _digitCount - 1;
      _phaseTimer = Timer(const Duration(milliseconds: 1100), () {
        if (!mounted) return;
        ResultScreen.completeAndNavigate(
          context: context,
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
          gameType: GameType.numberMemory,
          score: bestClearedDigits.toDouble(),
          details: {
            'Max Digits': '$bestClearedDigits',
            'Level Reached': 'Lv $_level',
            'Last Target': _targetDigits,
            'Your Input': _enteredDigits,
          },
          replayBuilder: (_) => NumberMemoryScreen(
            storage: widget.storage,
            feedback: widget.feedback,
            ads: widget.ads,
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: () {
        _phaseTimer?.cancel();
        _countdownController.stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('NUMBER MEMORY')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  _Badge(
                    label: 'LEVEL $_level',
                    color: AppColors.neonViolet,
                  ),
                  const Spacer(),
                  _Badge(
                    label: '$_digitCount DIGITS',
                    color: AppColors.neonCyan,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                flex: 5,
                child: _buildDisplayStage(),
              ),
              const SizedBox(height: 16),
              Expanded(
                flex: 6,
                child: _phase == _MemoryPhase.recall
                    ? _buildKeypad()
                    : _buildStatusHint(),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildDisplayStage() {
    final isError = _phase == _MemoryPhase.gameOver;
    final isPass = _phase == _MemoryPhase.roundPassed;
    final borderColor = isError
        ? AppColors.neonMagenta
        : isPass
            ? AppColors.neonMint
            : AppColors.neonViolet.withValues(alpha: 0.55);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_phase == _MemoryPhase.memorize) ...[
            Text(
              'MEMORIZE SEQUENCE',
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 18),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _targetDigits,
                style: AppTypography.mono(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neonViolet,
                  letterSpacing: 4,
                ),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedBuilder(
              animation: _countdownController,
              builder: (_, __) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: 1.0 - _countdownController.value,
                    minHeight: 8,
                    backgroundColor: AppColors.surfaceElevated,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.neonViolet,
                    ),
                  ),
                );
              },
            ),
          ] else if (_phase == _MemoryPhase.recall) ...[
            Text(
              'ENTER $_digitCount-DIGIT NUMBER',
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _enteredDigits.isEmpty ? '_' * _digitCount : _enteredDigits,
                  style: AppTypography.mono(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: _enteredDigits.isEmpty
                        ? AppColors.textMuted
                        : AppColors.textPrimary,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ),
          ] else if (_phase == _MemoryPhase.roundPassed) ...[
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.neonMint,
              size: 52,
            ),
            const SizedBox(height: 12),
            Text(
              'EXACT MATCH!',
              style: AppTypography.display(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.neonMint,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Advancing to ${_digitCount + 1} digits...',
              style: AppTypography.display(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ] else ...[
            const Icon(
              Icons.cancel_rounded,
              color: AppColors.neonMagenta,
              size: 46,
            ),
            const SizedBox(height: 10),
            Text(
              'TARGET: $_targetDigits',
              style: AppTypography.mono(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.neonMint,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'YOURS:  $_enteredDigits',
              style: AppTypography.mono(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.neonMagenta,
                letterSpacing: 2,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusHint() {
    return Center(
      child: Text(
        _phase == _MemoryPhase.memorize
            ? 'Focus on chunking the digits into groups.'
            : _phase == _MemoryPhase.roundPassed
                ? 'Preparing next sequence...'
                : 'Calculating digit span score...',
        style: AppTypography.display(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    return Column(
      children: [
        Expanded(
          child: Column(
            children: [
              _buildKeypadRow([
                for (var d = 1; d <= 3; d++)
                  _KeypadButton(label: '$d', onTap: () => _onDigitPressed('$d')),
              ]),
              const SizedBox(height: 8),
              _buildKeypadRow([
                for (var d = 4; d <= 6; d++)
                  _KeypadButton(label: '$d', onTap: () => _onDigitPressed('$d')),
              ]),
              const SizedBox(height: 8),
              _buildKeypadRow([
                for (var d = 7; d <= 9; d++)
                  _KeypadButton(label: '$d', onTap: () => _onDigitPressed('$d')),
              ]),
              const SizedBox(height: 8),
              _buildKeypadRow([
                _KeypadButton(
                  label: 'CLR',
                  color: AppColors.textSecondary,
                  onTap: _onClear,
                ),
                _KeypadButton(label: '0', onTap: () => _onDigitPressed('0')),
                _KeypadButton(
                  icon: Icons.backspace_outlined,
                  color: AppColors.neonMagenta,
                  onTap: _onBackspace,
                ),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _enteredDigits.isEmpty ? null : _onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neonViolet,
              foregroundColor: AppColors.textPrimary,
            ),
            child: const Text('SUBMIT SEQUENCE'),
          ),
        ),
      ],
    );
  }

  Widget _buildKeypadRow(List<Widget> children) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({
    this.label,
    this.icon,
    this.color = AppColors.textPrimary,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Center(
          child: icon != null
              ? Icon(icon, color: color, size: 22)
              : Text(
                  label ?? '',
                  style: AppTypography.mono(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
