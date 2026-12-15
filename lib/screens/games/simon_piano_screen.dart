import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/services/ad_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/piano_sound_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/game_result.dart';
import '../../widgets/game_exit_guard.dart';
import '../result_screen.dart';

enum _SimonPhase { ready, watching, repeating, roundClear, gameOver }

class _PianoKeySpec {
  const _PianoKeySpec({
    required this.note,
    required this.label,
    required this.color,
    required this.pianoNote,
  });

  final String note;
  final String label;
  final Color color;
  final PianoNote pianoNote;
}

const List<_PianoKeySpec> _pianoKeys = [
  _PianoKeySpec(
    note: 'C',
    label: 'DO',
    color: AppColors.neonCyan,
    pianoNote: PianoNote.c4,
  ),
  _PianoKeySpec(
    note: 'D',
    label: 'RE',
    color: AppColors.neonMint,
    pianoNote: PianoNote.d4,
  ),
  _PianoKeySpec(
    note: 'E',
    label: 'MI',
    color: AppColors.neonViolet,
    pianoNote: PianoNote.e4,
  ),
  _PianoKeySpec(
    note: 'F',
    label: 'FA',
    color: AppColors.neonGold,
    pianoNote: PianoNote.f4,
  ),
  _PianoKeySpec(
    note: 'G',
    label: 'SO',
    color: AppColors.neonMagenta,
    pianoNote: PianoNote.g4,
  ),
  _PianoKeySpec(
    note: 'A',
    label: 'LA',
    color: AppColors.neonOrange,
    pianoNote: PianoNote.a4,
  ),
];

/// Game A: Simon Memory Piano — 6 glowing neon piano keys with Watch & Repeat sequence memory.
class SimonPianoScreen extends StatefulWidget {
  const SimonPianoScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<SimonPianoScreen> createState() => _SimonPianoScreenState();
}

class _SimonPianoScreenState extends State<SimonPianoScreen> {
  final Random _rng = Random();
  final List<int> _sequence = [];
  late final PianoSoundService _pianoSound;

  _SimonPhase _phase = _SimonPhase.ready;
  int _inputIndex = 0;
  int _maxClearedLevel = 0;
  int _totalNotesTapped = 0;

  int? _litKeyIndex;
  int? _wrongKeyIndex;
  int? _expectedKeyIndex;

  Timer? _stepTimer;
  Timer? _flashTimer;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _pianoSound = PianoSoundService(widget.storage);
  }

  @override
  void dispose() {
    _cancelAllTimers();
    unawaited(_pianoSound.dispose());
    super.dispose();
  }

  void _cancelAllTimers() {
    _stepTimer?.cancel();
    _flashTimer?.cancel();
    _finishTimer?.cancel();
  }

  void _startGame() {
    _cancelAllTimers();
    widget.feedback.tap();
    setState(() {
      _sequence
        ..clear()
        ..add(_rng.nextInt(_pianoKeys.length));
      _inputIndex = 0;
      _maxClearedLevel = 0;
      _totalNotesTapped = 0;
      _litKeyIndex = null;
      _wrongKeyIndex = null;
      _expectedKeyIndex = null;
      _phase = _SimonPhase.watching;
    });
    _playSequence();
  }

  void _playSequence() {
    _stepTimer?.cancel();
    setState(() {
      _phase = _SimonPhase.watching;
      _inputIndex = 0;
      _litKeyIndex = null;
      _wrongKeyIndex = null;
      _expectedKeyIndex = null;
    });

    int playbackIdx = 0;

    void scheduleNextNote(Duration delay) {
      _stepTimer = Timer(delay, () {
        if (!mounted || _phase != _SimonPhase.watching) return;
        if (playbackIdx >= _sequence.length) {
          setState(() {
            _litKeyIndex = null;
            _phase = _SimonPhase.repeating;
          });
          return;
        }

        final keyIdx = _sequence[playbackIdx];
        playbackIdx++;
        _pianoSound.playNote(_pianoKeys[keyIdx].pianoNote);
        widget.feedback.tap();
        setState(() => _litKeyIndex = keyIdx);

        // 550ms glow followed by 200ms gap before next note.
        _stepTimer = Timer(const Duration(milliseconds: 550), () {
          if (!mounted || _phase != _SimonPhase.watching) return;
          setState(() => _litKeyIndex = null);
          scheduleNextNote(const Duration(milliseconds: 200));
        });
      });
    }

    scheduleNextNote(const Duration(milliseconds: 350));
  }

  void _handleKeyDown(int index) {
    if (_phase != _SimonPhase.repeating) return;

    final expected = _sequence[_inputIndex];
    if (index == expected) {
      _pianoSound.playNote(_pianoKeys[index].pianoNote);
      widget.feedback.tap();
      _flashTimer?.cancel();
      setState(() {
        _litKeyIndex = index;
        _totalNotesTapped++;
      });
      _flashTimer = Timer(const Duration(milliseconds: 200), () {
        if (!mounted || _phase == _SimonPhase.gameOver) return;
        if (_litKeyIndex == index) {
          setState(() => _litKeyIndex = null);
        }
      });

      _inputIndex++;
      if (_inputIndex >= _sequence.length) {
        final cleared = _sequence.length;
        widget.feedback.success();
        setState(() {
          _maxClearedLevel = cleared;
          _phase = _SimonPhase.roundClear;
        });

        _stepTimer?.cancel();
        _stepTimer = Timer(const Duration(milliseconds: 650), () {
          if (!mounted || _phase != _SimonPhase.roundClear) return;
          _sequence.add(_rng.nextInt(_pianoKeys.length));
          _playSequence();
        });
      }
    } else {
      widget.feedback.error();
      _cancelAllTimers();
      setState(() {
        _phase = _SimonPhase.gameOver;
        _litKeyIndex = null;
        _wrongKeyIndex = index;
        _expectedKeyIndex = expected;
      });

      _finishTimer = Timer(const Duration(milliseconds: 1100), () {
        if (!mounted) return;
        final achievedLevel = _maxClearedLevel;
        ResultScreen.completeAndNavigate(
          context: context,
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
          gameType: GameType.simonPiano,
          score: achievedLevel.toDouble(),
          details: {
            'Levels Cleared': '$achievedLevel',
            'Sequence Reached': '${_sequence.length} notes',
            'Notes Tapped': '$_totalNotesTapped',
          },
          replayBuilder: (_) => SimonPianoScreen(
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
    final accent = AppColors.accentFor(GameType.simonPiano);
    final levelDisplay = _sequence.isEmpty ? 1 : _sequence.length;
    final progressText = _phase == _SimonPhase.repeating
        ? '$_inputIndex / ${_sequence.length}'
        : 'LV $levelDisplay';

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: _cancelAllTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          'SIMON PIANO',
          style: AppTypography.display(fontSize: 18, letterSpacing: 1.2),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Text(
              progressText,
              style: AppTypography.mono(fontSize: 13, color: accent),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              _StatusBanner(
                phase: _phase,
                level: levelDisplay,
                bestCleared: _maxClearedLevel,
                accent: accent,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Column(
                  children: [
                    for (int row = 0; row < 3; row++) ...[
                      if (row > 0) const SizedBox(height: 12),
                      Expanded(
                        child: Row(
                          children: [
                            for (int col = 0; col < 2; col++) ...[
                              if (col > 0) const SizedBox(width: 12),
                              Expanded(
                                child: _buildPianoKey(row * 2 + col),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_phase == _SimonPhase.ready) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    key: const ValueKey('simon_start_btn'),
                    onPressed: _startGame,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: AppColors.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      'START SEQUENCE',
                      style: AppTypography.display(
                        fontSize: 16,
                        color: AppColors.background,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildPianoKey(int index) {
    final spec = _pianoKeys[index];
    final isLit = _litKeyIndex == index;
    final isWrong = _wrongKeyIndex == index;
    final isExpectedReveal =
        _phase == _SimonPhase.gameOver && _expectedKeyIndex == index;

    final Color activeColor = isWrong
        ? const Color(0xFFFF1E42)
        : isExpectedReveal
            ? AppColors.neonMint
            : spec.color;

    final bool highlighted = isLit || isWrong || isExpectedReveal;
    final bool interactive = _phase == _SimonPhase.repeating;

    return Listener(
      key: ValueKey('simon_key_$index'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: interactive ? (_) => _handleKeyDown(index) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: highlighted
                ? [
                    activeColor.withValues(alpha: 0.92),
                    activeColor.withValues(alpha: 0.62),
                  ]
                : [
                    AppColors.surfaceElevated,
                    AppColors.surface,
                  ],
          ),
          border: Border.all(
            color: highlighted
                ? Colors.white.withValues(alpha: 0.95)
                : spec.color.withValues(alpha: interactive ? 0.55 : 0.25),
            width: highlighted ? 2.8 : 1.6,
          ),
          boxShadow: [
            if (highlighted)
              BoxShadow(
                color: activeColor.withValues(alpha: 0.65),
                blurRadius: 24,
                spreadRadius: 2,
              ),
          ],
        ),
        child: Stack(
          children: [
            // Subtle glossy top highlight bar like a modern synth pad
            Positioned(
              left: 14,
              right: 14,
              top: 10,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: highlighted
                      ? Colors.white.withValues(alpha: 0.65)
                      : spec.color.withValues(alpha: 0.35),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    spec.note,
                    style: AppTypography.mono(
                      fontSize: 34,
                      color: highlighted
                          ? AppColors.background
                          : spec.color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isWrong
                        ? 'WRONG'
                        : isExpectedReveal
                            ? 'EXPECTED'
                            : spec.label,
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: highlighted
                          ? AppColors.background.withValues(alpha: 0.85)
                          : AppColors.textSecondary,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.phase,
    required this.level,
    required this.bestCleared,
    required this.accent,
  });

  final _SimonPhase phase;
  final int level;
  final int bestCleared;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final (String title, Color color) = switch (phase) {
      _SimonPhase.ready => (
          'Watch the glowing keys, then repeat in exact order',
          AppColors.textSecondary,
        ),
      _SimonPhase.watching => (
          'WATCH CAREFULLY • LEVEL $level',
          AppColors.neonGold,
        ),
      _SimonPhase.repeating => (
          'YOUR TURN • TAP SEQUENCE ($level)',
          AppColors.neonMint,
        ),
      _SimonPhase.roundClear => (
          'CLEAN! PREPARING LEVEL ${level + 1}...',
          accent,
        ),
      _SimonPhase.gameOver => (
          'WRONG KEY! CLEARED $bestCleared LEVELS',
          const Color(0xFFFF1E42),
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.mono(fontSize: 12.5, color: color),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'CLEARED: $bestCleared',
            style: AppTypography.mono(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
