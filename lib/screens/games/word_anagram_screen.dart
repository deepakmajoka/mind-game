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

/// 165 built-in 4, 5, and 6-letter common English words (100% offline).
const List<String> _words4Clean = [
  'MIND', 'GAME', 'STAR', 'PLAY', 'FAST', 'TIME', 'WORD', 'GRID', 'NODE', 'PACE',
  'EDGE', 'PATH', 'FIRE', 'WIND', 'RAIN', 'WAVE', 'PEAK', 'GLOW', 'CALM', 'BLUE',
  'GOLD', 'MINT', 'NEON', 'JUMP', 'SNAP', 'SPIN', 'FLIP', 'SORT', 'MAZE', 'LINK',
  'CORE', 'BEAM', 'TASK', 'GOAL', 'TEAM', 'CARD', 'TUBE', 'PLAN', 'HOPE', 'CODE',
  'DATA', 'CHIP', 'BYTE', 'RING', 'DISK', 'LOCK', 'OPEN', 'FLOW', 'TURN', 'STEP',
  'LEAP', 'ZOOM', 'DASH', 'RUSH', 'ZONE', 'LUCK',
];

const List<String> _words5Clean = [
  'BRAIN', 'FOCUS', 'TRAIN', 'TIGER', 'WATER', 'TOWER', 'SNAKE', 'SOLVE', 'QUICK', 'FLASH',
  'SPARK', 'PULSE', 'CRISP', 'LIGHT', 'TRACE', 'SCORE', 'SKILL', 'SMART', 'SHARP', 'THINK',
  'LOGIC', 'CRAFT', 'QUEST', 'PRISM', 'BLOOM', 'SHIFT', 'CLEAR', 'POWER', 'BLITZ', 'ORBIT',
  'CLOUD', 'RIVER', 'OCEAN', 'STONE', 'FLAME', 'FROST', 'STEEL', 'TRACK', 'ROUTE', 'STAGE',
  'LEVEL', 'MATCH', 'ROUND', 'CHESS', 'SPEED', 'TRICK', 'PIVOT', 'PRIME', 'SCALE', 'BLEND',
  'CHASE', 'DRIFT', 'FORCE', 'GUARD', 'NOBLE',
];

const List<String> _words6Clean = [
  'PLANET', 'SILVER', 'STREAM', 'BRIDGE', 'ROCKET', 'GARDEN', 'MEMORY', 'PUZZLE', 'REFLEX', 'VISION',
  'MATRIX', 'SIGNAL', 'TARGET', 'ENERGY', 'BRIGHT', 'MASTER', 'GENIUS', 'ACTION', 'CHARGE', 'VECTOR',
  'ARCADE', 'SPRINT', 'SPIRIT', 'ACTIVE', 'RECALL', 'TUNNEL', 'ENGINE', 'CIRCLE', 'SQUARE', 'STRIPE',
  'SWITCH', 'SEARCH', 'FINISH', 'SYSTEM', 'MOBILE', 'SCREEN', 'ORANGE', 'VIOLET', 'FOREST', 'SUMMIT',
  'DESERT', 'ISLAND', 'CASTLE', 'KNIGHT', 'SHIELD', 'CROWN', 'DRAGON', 'FALCON', 'HUNTER', 'RUNNER',
  'PLAYER', 'WINNER', 'LEADER', 'RANDOM', 'SMOOTH',
];

final List<String> _filteredWords6 =
    _words6Clean.where((w) => w.length == 6).toList();

final Set<String> _allValidWords = {
  ..._words4Clean,
  ..._words5Clean,
  ..._filteredWords6,
  'BRAIN',
  'CROWN',
  'ARTS',
  'RATS',
  'TARS',
  'NOTE',
  'TONE',
  'LISTEN',
  'SILENT',
  'EARTH',
  'HEART',
};

/// New Game 4: Word Anagram Blitz — 60s scrambled word vocabulary sprint.
class WordAnagramScreen extends StatefulWidget {
  const WordAnagramScreen({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<WordAnagramScreen> createState() => _WordAnagramScreenState();
}

class _WordAnagramScreenState extends State<WordAnagramScreen> {
  static const double _blitzSeconds = 60.0;

  final math.Random _rng = math.Random();
  final Stopwatch _stopwatch = Stopwatch();

  Timer? _tickTimer;
  Timer? _flashTimer;

  bool _started = false;
  bool _finishing = false;

  int _wordsSolved = 0;
  double _remainingSeconds = _blitzSeconds;

  late String _targetWord;
  late List<String> _scrambledLetters;
  late List<int?> _slots; // index into _scrambledLetters or null if empty
  bool? _wordFeedback; // true = green solved, false = red wrong

  @override
  void initState() {
    super.initState();
    _loadNextWord();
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

  void _startSprint() {
    _stopTimers();
    widget.feedback.tap();
    _wordsSolved = 0;
    _remainingSeconds = _blitzSeconds;
    _loadNextWord();

    _stopwatch
      ..reset()
      ..start();

    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted || _finishing) return;
      final remaining = _blitzSeconds - (_stopwatch.elapsedMilliseconds / 1000.0);
      if (remaining <= 0) {
        _finishSprint();
      } else {
        setState(() => _remainingSeconds = remaining);
      }
    });

    setState(() => _started = true);
  }

  void _loadNextWord() {
    final pool = _wordsSolved < 4
        ? _words4Clean
        : _wordsSolved < 10
            ? _words5Clean
            : _filteredWords6;
    _targetWord = pool[_rng.nextInt(pool.length)];
    final chars = _targetWord.split('');
    for (int i = 0; i < 8; i++) {
      chars.shuffle(_rng);
      if (chars.join() != _targetWord) break;
    }
    _scrambledLetters = chars;
    _slots = List<int?>.filled(_targetWord.length, null);
    _wordFeedback = null;
  }

  void _shuffleRemainingTiles() {
    if (!_started || _finishing) return;
    widget.feedback.selection();
    setState(() {
      _slots = List<int?>.filled(_targetWord.length, null);
      for (int i = 0; i < 6; i++) {
        _scrambledLetters.shuffle(_rng);
        if (_scrambledLetters.join() != _targetWord) break;
      }
    });
  }

  void _clearSlots() {
    if (!_started || _finishing) return;
    widget.feedback.selection();
    setState(() {
      _slots = List<int?>.filled(_targetWord.length, null);
      _wordFeedback = null;
    });
  }

  void _onTileTap(int tileIdx) {
    if (!_started || _finishing || _wordFeedback != null) return;
    if (_slots.contains(tileIdx)) return;

    final emptyIdx = _slots.indexWhere((e) => e == null);
    if (emptyIdx < 0) return;

    widget.feedback.tap();
    setState(() {
      _slots[emptyIdx] = tileIdx;
    });

    if (!_slots.contains(null)) {
      _evaluateAttempt();
    }
  }

  void _onSlotTap(int slotIdx) {
    if (!_started || _finishing || _wordFeedback != null) return;
    if (_slots[slotIdx] == null) return;
    widget.feedback.selection();
    setState(() {
      _slots[slotIdx] = null;
    });
  }

  void _evaluateAttempt() {
    final formed = _slots.map((i) => _scrambledLetters[i!]).join();
    final isCorrect = formed == _targetWord || _allValidWords.contains(formed);

    if (isCorrect) {
      _wordsSolved++;
      widget.feedback.success();
      setState(() => _wordFeedback = true);
      _flashTimer?.cancel();
      _flashTimer = Timer(const Duration(milliseconds: 260), () {
        if (!mounted || _finishing) return;
        setState(() {
          _loadNextWord();
        });
      });
    } else {
      widget.feedback.error();
      setState(() => _wordFeedback = false);
      _flashTimer?.cancel();
      _flashTimer = Timer(const Duration(milliseconds: 340), () {
        if (!mounted || _finishing) return;
        setState(() {
          _slots = List<int?>.filled(_targetWord.length, null);
          _wordFeedback = null;
        });
      });
    }
  }

  Future<void> _finishSprint() async {
    if (_finishing) return;
    _finishing = true;
    _stopTimers();

    await ResultScreen.completeAndNavigate(
      context: context,
      storage: widget.storage,
      feedback: widget.feedback,
      ads: widget.ads,
      gameType: GameType.wordAnagram,
      score: _wordsSolved.toDouble(),
      details: {
        'Words Solved': '$_wordsSolved',
        'Time': '60.0 s',
      },
      replayBuilder: (_) => WordAnagramScreen(
        storage: widget.storage,
        feedback: widget.feedback,
        ads: widget.ads,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(GameType.wordAnagram);
    final progress = (_remainingSeconds / _blitzSeconds).clamp(0.0, 1.0);

    return GameExitGuard(
      ads: widget.ads,
      onBeforeExit: _stopTimers,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('WORD ANAGRAM BLITZ'),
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
                  color: _remainingSeconds <= 10 ? AppColors.neonMagenta : accent,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: _started
                ? _buildActiveSprint(accent, progress)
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
            Icon(Icons.spellcheck_rounded, size: 54, color: accent),
            const SizedBox(height: 12),
            Text(
              '60s WORD ANAGRAM BLITZ',
              textAlign: TextAlign.center,
              style: AppTypography.display(fontSize: 22),
            ),
            const SizedBox(height: 8),
            Text(
              'Unscramble 4, 5, and 6-letter English words as fast as you can. Progressively harder words unlock as your score climbs!',
              textAlign: TextAlign.center,
              style: AppTypography.display(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                key: const ValueKey('anagram_start_btn'),
                onPressed: _startSprint,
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

  Widget _buildActiveSprint(Color accent, double progress) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'WORDS SOLVED: $_wordsSolved',
              style: AppTypography.mono(fontSize: 13, color: AppColors.neonMint),
            ),
            Text(
              '${_targetWord.length} LETTERS',
              style: AppTypography.mono(fontSize: 12, color: accent),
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
              _remainingSeconds <= 10 ? AppColors.neonMagenta : accent,
            ),
          ),
        ),
        const Spacer(),
        // Answer Slots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < _slots.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              GestureDetector(
                key: ValueKey('anagram_slot_$i'),
                onTap: () => _onSlotTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: _slots.length >= 6 ? 44 : 50,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _wordFeedback == true
                        ? AppColors.neonMint.withValues(alpha: 0.2)
                        : _wordFeedback == false
                            ? AppColors.neonMagenta.withValues(alpha: 0.2)
                            : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _wordFeedback == true
                          ? AppColors.neonMint
                          : _wordFeedback == false
                              ? AppColors.neonMagenta
                              : _slots[i] != null
                                  ? accent
                                  : AppColors.border,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _slots[i] != null ? _scrambledLetters[_slots[i]!] : '',
                      style: AppTypography.mono(
                        fontSize: 24,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 28),
        // Scrambled Tappable Letter Tiles
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (int i = 0; i < _scrambledLetters.length; i++)
              Listener(
                key: ValueKey('anagram_tile_$i'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _onTileTap(i),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity: _slots.contains(i) ? 0.22 : 1.0,
                  child: Container(
                    width: _scrambledLetters.length >= 6 ? 48 : 54,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _slots.contains(i)
                            ? AppColors.border
                            : accent.withValues(alpha: 0.7),
                        width: 1.8,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _scrambledLetters[i],
                        style: AppTypography.mono(
                          fontSize: 22,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('anagram_shuffle_btn'),
                onPressed: _shuffleRemainingTiles,
                icon: const Icon(Icons.shuffle_rounded, size: 18),
                label: const Text('SHUFFLE'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('anagram_clear_btn'),
                onPressed: _clearSlots,
                icon: const Icon(Icons.backspace_outlined, size: 18),
                label: const Text('CLEAR'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
