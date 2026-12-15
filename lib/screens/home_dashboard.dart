import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/services/ad_service.dart';
import '../core/services/feedback_service.dart';
import '../core/services/storage_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/brain_age_calculator.dart';
import '../models/game_result.dart';
import 'games/card_flip_memory_screen.dart';
import 'games/game_2048_screen.dart';
import 'games/maze_runner_screen.dart';
import 'games/mental_math_screen.dart';
import 'games/minesweeper_screen.dart';
import 'games/nback_memory_screen.dart';
import 'games/neon_snake_screen.dart';
import 'games/nonogram_screen.dart';
import 'games/number_connect_screen.dart';
import 'games/number_memory_screen.dart';
import 'games/odd_one_out_screen.dart';
import 'games/parchi_hub_screen.dart';
import 'games/pattern_memory_screen.dart';
import 'games/piano_tiles_rush_screen.dart';
import 'games/psycho_brick_screen.dart';
import 'games/psycho_concentration_screen.dart';
import 'games/psycho_directions_screen.dart';
import 'games/psycho_memory_screen.dart';
import 'games/psycho_perceptual_screen.dart';
import 'games/reaction_game_screen.dart';
import 'games/reverse_direction_screen.dart';
import 'games/rmcs_hub_screen.dart';
import 'games/schulte_game_screen.dart';
import 'games/shell_shuffle_screen.dart';
import 'games/simon_piano_screen.dart';
import 'games/sliding_puzzle_screen.dart';
import 'games/stroop_test_screen.dart';
import 'games/sudoku_game_screen.dart';
import 'games/tower_hanoi_screen.dart';
import 'games/vanishing_tictactoe_screen.dart';
import 'games/water_sort_screen.dart';
import 'games/word_anagram_screen.dart';

/// Main hub displaying composite MindAge, daily streak, mute toggle, and 2-column grids
/// for Railway CBAT Psycho Test Batteries and Cognitive & Reflex Arena games.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({
    super.key,
    required this.storage,
    required this.feedback,
    required this.ads,
  });

  final StorageService storage;
  final FeedbackService feedback;
  final AdService ads;

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  late Map<GameType, double> _bestScores;
  late BrainAgeReport _report;
  late int _streak;
  late bool _playedToday;
  late int _gamesPlayed;
  late bool _isMuted;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  void _loadState() {
    _bestScores = widget.storage.getAllBestScores();
    _report = BrainAgeCalculator.calculate(_bestScores);
    _streak = widget.storage.effectiveStreak;
    _playedToday = widget.storage.playedToday;
    _gamesPlayed = widget.storage.gamesPlayed;
    _isMuted = widget.feedback.isMuted;
  }

  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    await widget.feedback.setMuted(nextMuted);
    if (!nextMuted) {
      await widget.feedback.tap();
    }
    if (mounted) {
      setState(() => _isMuted = nextMuted);
    }
  }

  Future<void> _openGame(GameType type) async {
    await widget.feedback.tap();
    if (!mounted) return;

    final Widget screen = switch (type) {
      GameType.reaction => ReactionGameScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.schulte => SchulteGameScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.numberMemory => NumberMemoryScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.patternMemory => PatternMemoryScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.stroop => StroopTestScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.sudoku => SudokuGameScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.slidingPuzzle => SlidingPuzzleScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.numberConnect => NumberConnectScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.mentalMath => MentalMathScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.nBackMemory => NBackMemoryScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.oddOneOut => OddOneOutScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.psychoMemory => PsychoMemoryScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.psychoDirections => PsychoDirectionsScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.psychoBrick => PsychoBrickScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.psychoConcentration => PsychoConcentrationScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.psychoPerceptual => PsychoPerceptualScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.parchiGame => ParchiHubScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.rmcsGame => RmcsHubScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.simonPiano => SimonPianoScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.pianoTilesRush => PianoTilesRushScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.cardFlipMemory => CardFlipMemoryScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.shellShuffle => ShellShuffleScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.neonSnake => NeonSnakeScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.towerHanoi => TowerHanoiScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.waterSort => WaterSortScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.wordAnagram => WordAnagramScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.mazeRunner => MazeRunnerScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.vanishingTicTacToe => VanishingTicTacToeScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.minesweeper => MinesweeperScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.nonogram => NonogramScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.game2048 => Game2048Screen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
      GameType.reverseDirection => ReverseDirectionScreen(
          storage: widget.storage,
          feedback: widget.feedback,
          ads: widget.ads,
        ),
    };

    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );

    if (mounted) {
      setState(_loadState);
    }
  }

  @override
  Widget build(BuildContext context) {
    final psychoGames =
        GameType.values.where((t) => t.isPsychoBattery).toList();
    final arenaGames = GameType.values
        .where((t) =>
            !t.isPsychoBattery &&
            t != GameType.parchiGame &&
            t != GameType.rmcsGame)
        .toList();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              sliver: SliverList.list(
                children: [
                  _TopHeader(
                    streak: _streak,
                    playedToday: _playedToday,
                    isMuted: _isMuted,
                    onToggleMute: _toggleMute,
                  ),
                  const SizedBox(height: 18),
                  _BrainAgeHeroCard(
                    report: _report,
                    bestScores: _bestScores,
                    gamesPlayed: _gamesPlayed,
                    streak: _streak,
                  ),
                  const SizedBox(height: 22),
                  const _SectionHeader(
                    title: 'RAILWAY CBAT PSYCHO TEST',
                    badge: 'EXAM PREP • 5 BATTERIES',
                    badgeColor: AppColors.neonGold,
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: _buildSliverGrid(psychoGames),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              sliver: SliverToBoxAdapter(
                child: _SectionHeader(
                  title: 'BRAIN AGE, MEMORY & LOGIC PUZZLES',
                  badge:
                      '${_report.calibratedCount}/${_report.totalGames} CALIBRATED',
                  badgeColor: AppColors.neonCyan,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: _buildSliverGrid(arenaGames),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              sliver: SliverList.list(
                children: [
                  const _SectionHeader(
                    title: 'PARTY & MULTIPLAYER GAMES',
                    badge: 'BOTS • PASS & PLAY • QR',
                    badgeColor: AppColors.neonGold,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 142,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _FeaturedPartyCard(
                            title: '16 Parchi (Ram-Sita / Raja-Mantri)',
                            bestLabel: _bestScores[GameType.parchiGame] != null
                                ? 'BEST ${GameType.parchiGame.formatScore(_bestScores[GameType.parchiGame]!)}'
                                : 'PASSING • 3 MODES',
                            accent: AppColors.neonGold,
                            icon: Icons.style_rounded,
                            onTap: () => _openGame(GameType.parchiGame),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _FeaturedPartyCard(
                            title: 'Raja Mantri Chor Sipahi (1000-800-500-0)',
                            bestLabel: _bestScores[GameType.rmcsGame] != null
                                ? 'BEST ${GameType.rmcsGame.formatScore(_bestScores[GameType.rmcsGame]!)}'
                                : 'GUESSING • 3 MODES',
                            accent: AppColors.neonMagenta,
                            icon: Icons.gavel_rounded,
                            onTap: () => _openGame(GameType.rmcsGame),
                          ),
                        ),
                      ],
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

  Widget _buildSliverGrid(List<GameType> items) {
    return SliverGrid.builder(
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.96,
      ),
      itemBuilder: (context, index) {
        final type = items[index];
        return _GameGridCard(
          type: type,
          bestScore: _bestScores[type],
          onTap: () => _openGame(type),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.badge,
    required this.badgeColor,
  });

  final String title;
  final String badge;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
          ),
          child: Text(
            badge,
            style: AppTypography.mono(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _FeaturedPartyCard extends StatelessWidget {
  const _FeaturedPartyCard({
    required this.title,
    required this.bestLabel,
    required this.accent,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String bestLabel;
  final Color accent;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                accent.withValues(alpha: 0.16),
                AppColors.surface,
                const Color(0xFF141B2D),
              ],
            ),
            border: Border.all(
              color: accent.withValues(alpha: 0.6),
              width: 1.4,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: accent.withValues(alpha: 0.55)),
                    ),
                    child: Icon(icon, color: accent, size: 20),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward_rounded, size: 16, color: accent),
                ],
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  bestLabel,
                  style: AppTypography.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({
    required this.streak,
    required this.playedToday,
    required this.isMuted,
    required this.onToggleMute,
  });

  final int streak;
  final bool playedToday;
  final bool isMuted;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    final streakActive = streak > 0;
    final streakColor =
        playedToday ? AppColors.neonGold : AppColors.textSecondary;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Brain Age & Puzzles',
                  style: AppTypography.display(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Offline Neural Lab',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.neonCyan,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: streakActive
                ? AppColors.neonGold.withValues(alpha: 0.14)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: streakActive
                  ? AppColors.neonGold.withValues(alpha: 0.6)
                  : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 16,
                color: streakActive ? AppColors.neonGold : AppColors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                '$streak ${streak == 1 ? 'DAY' : 'DAYS'}',
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: streakActive ? streakColor : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          tooltip: isMuted ? 'Unmute Sound & Haptics' : 'Mute Sound & Haptics',
          onPressed: onToggleMute,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.border),
          ),
          icon: Icon(
            isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            size: 20,
            color: isMuted ? AppColors.textMuted : AppColors.neonCyan,
          ),
        ),
      ],
    );
  }
}

class _BrainAgeHeroCard extends StatelessWidget {
  const _BrainAgeHeroCard({
    required this.report,
    required this.bestScores,
    required this.gamesPlayed,
    required this.streak,
  });

  final BrainAgeReport report;
  final Map<GameType, double> bestScores;
  final int gamesPlayed;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final progress = (report.averageIndex / 100.0).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF162038),
            AppColors.surface,
            Color(0xFF0E1628),
          ],
        ),
        border: Border.all(
          color: AppColors.neonCyan.withValues(alpha: 0.38),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.neonCyan.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: CustomPaint(
                  painter: _BrainAgeGaugePainter(progress: progress),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          report.brainAge != null ? '${report.brainAge}' : '--',
                          style: AppTypography.mono(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: report.brainAge != null
                                ? AppColors.neonCyan
                                : AppColors.textMuted,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'BRAIN AGE',
                          style: AppTypography.mono(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.neonCyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        report.tierLabel.toUpperCase(),
                        style: AppTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neonCyan,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      report.summary,
                      style: AppTypography.display(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (var i = 0; i < GameType.values.length; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: Container(
                              height: 6,
                              decoration: BoxDecoration(
                                color: bestScores.containsKey(GameType.values[i])
                                    ? AppColors.accentFor(GameType.values[i])
                                    : AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                _HeroMetric(
                  label: 'INDEX',
                  value: report.brainAge != null
                      ? '${report.averageIndex.round()}/100'
                      : '--',
                  color: AppColors.neonMint,
                ),
                _HeroMetric(
                  label: 'SESSIONS',
                  value: '$gamesPlayed',
                  color: AppColors.textPrimary,
                ),
                _HeroMetric(
                  label: 'STREAK',
                  value: '$streak d',
                  color: AppColors.neonGold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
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
      child: Column(
        children: [
          Text(
            label,
            style: AppTypography.mono(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _BrainAgeGaugePainter extends CustomPainter {
  const _BrainAgeGaugePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 9.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;

    final trackPaint = Paint()
      ..color = AppColors.surfaceElevated
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    if (progress > 0) {
      final activePaint = Paint()
        ..shader = const SweepGradient(
          startAngle: startAngle,
          endAngle: startAngle + sweepTotal,
          colors: [
            AppColors.neonViolet,
            AppColors.neonCyan,
            AppColors.neonMint,
          ],
          tileMode: TileMode.clamp,
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        startAngle,
        sweepTotal * progress,
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BrainAgeGaugePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _GameGridCard extends StatelessWidget {
  const _GameGridCard({
    required this.type,
    required this.bestScore,
    required this.onTap,
  });

  final GameType type;
  final double? bestScore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentFor(type);
    final icon = AppColors.iconFor(type);
    final bestLabel =
        bestScore != null ? type.formatScore(bestScore!) : 'NEW';

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: bestScore != null
              ? accent.withValues(alpha: 0.4)
              : AppColors.border,
          width: 1.25,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent.withValues(alpha: 0.45)),
                    ),
                    child: Icon(icon, color: accent, size: 22),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: bestScore != null
                              ? accent.withValues(alpha: 0.14)
                              : AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: bestScore != null
                                ? accent.withValues(alpha: 0.45)
                                : AppColors.border,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            bestLabel,
                            style: AppTypography.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: bestScore != null
                                  ? accent
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                type.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                type.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    type.isPsychoBattery ? 'CBAT TEST' : 'PLAY',
                    style: AppTypography.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: accent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
