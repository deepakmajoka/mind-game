import '../../models/game_result.dart';

/// Combined cognitive calibration summary across all five mini-games.
class BrainAgeReport {
  const BrainAgeReport({
    required this.brainAge,
    required this.calibratedCount,
    required this.totalGames,
    required this.averageIndex,
    required this.tierLabel,
    required this.summary,
  });

  /// Estimated Brain Age in years (`18..75`), or `null` before first game.
  final int? brainAge;
  final int calibratedCount;
  final int totalGames;
  final double averageIndex;
  final String tierLabel;
  final String summary;

  bool get isFullyCalibrated => calibratedCount >= totalGames;
}

/// Normalizes individual game metrics and computes the composite Brain Age.
abstract final class BrainAgeCalculator {
  static const Map<GameType, List<(double, double)>> _scoreCurves = {
    // Reaction Time (ms, lower is better)
    GameType.reaction: [
      (140, 100),
      (180, 92),
      (220, 80),
      (275, 64),
      (340, 44),
      (430, 22),
      (550, 8),
    ],
    // Schulte 5x5 Table (seconds, lower is better)
    GameType.schulte: [
      (10, 100),
      (15, 90),
      (21, 78),
      (28, 62),
      (38, 42),
      (52, 22),
      (75, 8),
    ],
    // Number Memory (max digits recalled, higher is better)
    GameType.numberMemory: [
      (0, 0),
      (3, 24),
      (5, 48),
      (7, 68),
      (9, 86),
      (11, 95),
      (13, 100),
    ],
    // Pattern Memory (max level cleared, higher is better)
    GameType.patternMemory: [
      (0, 0),
      (2, 24),
      (4, 48),
      (6, 68),
      (8, 86),
      (10, 95),
      (12, 100),
    ],
    // Stroop Focus (30s composite points, higher is better)
    GameType.stroop: [
      (0, 0),
      (600, 22),
      (1400, 48),
      (2200, 68),
      (3200, 86),
      (4200, 95),
      (5200, 100),
    ],
    // Sudoku (seconds, lower is better)
    GameType.sudoku: [
      (35, 100),
      (70, 90),
      (120, 78),
      (185, 62),
      (270, 44),
      (390, 24),
      (540, 10),
    ],
    // Picture Slide Puzzle (seconds, lower is better)
    GameType.slidingPuzzle: [
      (10, 100),
      (22, 90),
      (42, 76),
      (72, 58),
      (115, 38),
      (175, 20),
      (260, 8),
    ],
    // Number Path Connect 1-15 (seconds, lower is better)
    GameType.numberConnect: [
      (7, 100),
      (12, 90),
      (18, 76),
      (26, 58),
      (36, 38),
      (50, 20),
      (70, 8),
    ],
    // Speed Mental Math Blitz (60s score, higher is better)
    GameType.mentalMath: [
      (0, 0),
      (8, 22),
      (18, 46),
      (30, 68),
      (45, 86),
      (62, 95),
      (80, 100),
    ],
    // N-Back Shape Memory (accuracy %, higher is better)
    GameType.nBackMemory: [
      (0, 0),
      (40, 20),
      (60, 44),
      (75, 65),
      (88, 84),
      (96, 95),
      (100, 100),
    ],
    // Odd One Out Visual Perception (45s grids solved, higher is better)
    GameType.oddOneOut: [
      (0, 0),
      (6, 22),
      (12, 46),
      (18, 68),
      (25, 86),
      (32, 95),
      (40, 100),
    ],
    // CBAT Battery 1: Station & Building Memory (0..8 hits)
    GameType.psychoMemory: [
      (0, 0),
      (2, 22),
      (4, 48),
      (6, 74),
      (7, 88),
      (8, 100),
    ],
    // CBAT Battery 2: Directions & Watch (45s correct answers)
    GameType.psychoDirections: [
      (0, 0),
      (6, 24),
      (12, 50),
      (18, 74),
      (24, 90),
      (30, 100),
    ],
    // CBAT Battery 3: 3D Isometric Brick Depth (45s correct answers)
    GameType.psychoBrick: [
      (0, 0),
      (5, 24),
      (10, 50),
      (15, 74),
      (20, 90),
      (26, 100),
    ],
    // CBAT Battery 4: Digit & Figure Yes/No Concentration (45s score)
    GameType.psychoConcentration: [
      (0, 0),
      (10, 24),
      (20, 52),
      (28, 76),
      (35, 92),
      (42, 100),
    ],
    // CBAT Battery 5: Perceptual Speed Hexagon Scan (45s grids)
    GameType.psychoPerceptual: [
      (0, 0),
      (6, 24),
      (12, 50),
      (18, 74),
      (24, 90),
      (30, 100),
    ],
    // 16 Parchi vs Smart Bots (win time in seconds, lower is better)
    GameType.parchiGame: [
      (10, 100),
      (20, 90),
      (35, 76),
      (55, 58),
      (85, 38),
      (120, 20),
      (180, 8),
    ],
    // Raja-Mantri-Chor-Sipahi (5-round cumulative score, higher is better)
    GameType.rmcsGame: [
      (0, 0),
      (1000, 24),
      (2000, 48),
      (3000, 70),
      (3800, 88),
      (4600, 98),
      (5000, 100),
    ],
    // Simon Memory Piano (max sequence level, higher is better)
    GameType.simonPiano: [
      (1, 5),
      (4, 30),
      (6, 55),
      (8, 75),
      (11, 90),
      (15, 99),
    ],
    // Piano Tiles Reflex Rush (tiles tapped cleanly, higher is better)
    GameType.pianoTilesRush: [
      (0, 0),
      (15, 22),
      (35, 50),
      (55, 74),
      (80, 90),
      (120, 99),
    ],
    // Card Flip Pair Match (completion time in seconds, lower is better)
    GameType.cardFlipMemory: [
      (90.0, 10),
      (55.0, 35),
      (38.0, 60),
      (26.0, 80),
      (18.0, 94),
      (12.0, 100),
    ],
    // Shell Shuffle Visual Tracker (round accuracy points, higher is better)
    GameType.shellShuffle: [
      (0, 0),
      (3, 25),
      (5, 50),
      (7, 72),
      (9, 88),
      (10, 100),
    ],
    // Neon Mind Snake (target orbs eaten, higher is better)
    GameType.neonSnake: [
      (0, 0),
      (6, 28),
      (14, 54),
      (24, 76),
      (36, 92),
      (50, 100),
    ],
    // Tower of Hanoi (completion time in seconds, lower is better)
    GameType.towerHanoi: [
      (140.0, 10),
      (75.0, 35),
      (45.0, 62),
      (25.0, 82),
      (14.0, 95),
      (7.0, 100),
    ],
    // Color Water Sort (completion time in seconds, lower is better)
    GameType.waterSort: [
      (140.0, 10),
      (85.0, 35),
      (52.0, 62),
      (32.0, 82),
      (19.0, 95),
      (11.0, 100),
    ],
    // Word Anagram Blitz (words solved in 60s, higher is better)
    GameType.wordAnagram: [
      (0, 0),
      (5, 25),
      (10, 52),
      (16, 76),
      (22, 92),
      (30, 100),
    ],
    // Neon Maze Runner (completion time in seconds, lower is better)
    GameType.mazeRunner: [
      (95.0, 10),
      (55.0, 35),
      (35.0, 62),
      (21.0, 82),
      (13.0, 95),
      (7.0, 100),
    ],
    // Vanishing Tic-Tac-Toe (win time vs AI in seconds, lower is better)
    GameType.vanishingTicTacToe: [
      (90.0, 15),
      (55.0, 38),
      (32.0, 62),
      (18.0, 82),
      (10.0, 95),
      (5.0, 100),
    ],
    // Minesweeper Logic Grid (completion time in seconds, lower is better)
    GameType.minesweeper: [
      (140.0, 10),
      (85.0, 35),
      (50.0, 62),
      (28.0, 82),
      (16.0, 95),
      (8.0, 100),
    ],
    // Nonogram Picture Cross (completion time in seconds, lower is better)
    GameType.nonogram: [
      (120.0, 12),
      (70.0, 38),
      (42.0, 64),
      (24.0, 84),
      (14.0, 96),
      (7.0, 100),
    ],
    // 2048 Number Merge (total merge score, higher is better)
    GameType.game2048: [
      (0, 0),
      (800, 28),
      (2000, 52),
      (4500, 76),
      (9000, 90),
      (16000, 99),
    ],
    // Reverse Direction Reflex (net 45s score, higher is better)
    GameType.reverseDirection: [
      (0, 0),
      (12, 26),
      (24, 52),
      (36, 75),
      (48, 91),
      (64, 100),
    ],
  };

  static const List<(double, double)> _ageCurve = [
    (0, 72),
    (15, 65),
    (30, 55),
    (45, 45),
    (60, 35),
    (75, 26),
    (88, 21),
    (96, 18),
    (100, 18),
  ];

  /// Converts a raw score for [type] into a normalized `0..100` index.
  static double normalizedScore(GameType type, double rawScore) {
    final curve = _scoreCurves[type]!;
    return _interpolate(rawScore, curve).clamp(0.0, 100.0);
  }

  /// Estimates global percentile (`1.0..99.5`) from a raw score.
  static double percentileFor(GameType type, double rawScore) {
    final norm = normalizedScore(type, rawScore);
    return norm.clamp(1.0, 99.5);
  }

  /// Calculates the composite [BrainAgeReport] from saved personal bests.
  static BrainAgeReport calculate(Map<GameType, double> bestScores) {
    final total = GameType.values.length;
    if (bestScores.isEmpty) {
      return BrainAgeReport(
        brainAge: null,
        calibratedCount: 0,
        totalGames: total,
        averageIndex: 0,
        tierLabel: 'Uncalibrated',
        summary: 'Complete any cognitive test to calibrate your Brain Age.',
      );
    }

    var sum = 0.0;
    for (final entry in bestScores.entries) {
      sum += normalizedScore(entry.key, entry.value);
    }
    final averageIndex = sum / bestScores.length;
    final rawAge = _interpolate(averageIndex, _ageCurve);
    final brainAge = rawAge.round().clamp(18, 75);

    final (tier, summary) = _tierForIndex(
      averageIndex,
      bestScores.length,
      total,
    );

    return BrainAgeReport(
      brainAge: brainAge,
      calibratedCount: bestScores.length,
      totalGames: total,
      averageIndex: averageIndex,
      tierLabel: tier,
      summary: summary,
    );
  }

  static (String, String) _tierForIndex(
    double index,
    int calibrated,
    int total,
  ) {
    final prefix = calibrated < total
        ? 'Estimated from $calibrated/$total tests. '
        : 'Full $total-test neural calibration. ';

    if (index >= 88) {
      return (
        'Peak Neural Elite',
        '${prefix}Exceptional processing speed & recall.',
      );
    }
    if (index >= 74) {
      return (
        'Razor Sharp',
        '${prefix}Fast reflexes and strong working memory.',
      );
    }
    if (index >= 58) {
      return (
        'Agile Thinker',
        '${prefix}Solid focus with room to push into top 15%.',
      );
    }
    if (index >= 40) {
      return (
        'Balanced Mind',
        '${prefix}Consistent baseline — train daily to sharpen.',
      );
    }
    return (
      'Warming Up',
      '${prefix}Daily streaks will rapidly boost your score.',
    );
  }

  /// Linearly interpolates [x] across monotonic `(x, y)` control points.
  static double _interpolate(double x, List<(double, double)> points) {
    if (x <= points.first.$1) return points.first.$2;
    if (x >= points.last.$1) return points.last.$2;

    for (var i = 0; i < points.length - 1; i++) {
      final (x0, y0) = points[i];
      final (x1, y1) = points[i + 1];
      if (x >= x0 && x <= x1) {
        final t = (x - x0) / (x1 - x0);
        return y0 + t * (y1 - y0);
      }
    }
    return points.last.$2;
  }
}
