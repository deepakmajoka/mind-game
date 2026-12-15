/// Supported cognitive and reflex mini-games in MindAge.
enum GameType {
  reaction,
  schulte,
  numberMemory,
  patternMemory,
  stroop,
  sudoku,
  slidingPuzzle,
  numberConnect,
  mentalMath,
  nBackMemory,
  oddOneOut,
  psychoMemory,
  psychoDirections,
  psychoBrick,
  psychoConcentration,
  psychoPerceptual,
  parchiGame,
  rmcsGame,
  simonPiano,
  pianoTilesRush,
  cardFlipMemory,
  shellShuffle,
  neonSnake,
  towerHanoi,
  waterSort,
  wordAnagram,
  mazeRunner,
  vanishingTicTacToe,
  minesweeper,
  nonogram,
  game2048,
  reverseDirection,
}

/// Metadata and formatting helpers for each [GameType].
extension GameTypeMetadata on GameType {
  /// Whether this game belongs to the Railway CBAT Psycho Test Batteries section.
  bool get isPsychoBattery {
    switch (this) {
      case GameType.psychoMemory:
      case GameType.psychoDirections:
      case GameType.psychoBrick:
      case GameType.psychoConcentration:
      case GameType.psychoPerceptual:
        return true;
      case GameType.reaction:
      case GameType.schulte:
      case GameType.numberMemory:
      case GameType.patternMemory:
      case GameType.stroop:
      case GameType.sudoku:
      case GameType.slidingPuzzle:
      case GameType.numberConnect:
      case GameType.mentalMath:
      case GameType.nBackMemory:
      case GameType.oddOneOut:
      case GameType.parchiGame:
      case GameType.rmcsGame:
      case GameType.simonPiano:
      case GameType.pianoTilesRush:
      case GameType.cardFlipMemory:
      case GameType.shellShuffle:
      case GameType.neonSnake:
      case GameType.towerHanoi:
      case GameType.waterSort:
      case GameType.wordAnagram:
      case GameType.mazeRunner:
      case GameType.vanishingTicTacToe:
      case GameType.minesweeper:
      case GameType.nonogram:
      case GameType.game2048:
      case GameType.reverseDirection:
        return false;
    }
  }
  /// Stable key used for SharedPreferences persistence.
  String get storageKey {
    switch (this) {
      case GameType.reaction:
        return 'reaction';
      case GameType.schulte:
        return 'schulte';
      case GameType.numberMemory:
        return 'number_memory';
      case GameType.patternMemory:
        return 'pattern_memory';
      case GameType.stroop:
        return 'stroop';
      case GameType.sudoku:
        return 'sudoku';
      case GameType.slidingPuzzle:
        return 'sliding_puzzle';
      case GameType.numberConnect:
        return 'number_connect';
      case GameType.mentalMath:
        return 'mental_math';
      case GameType.nBackMemory:
        return 'n_back_memory';
      case GameType.oddOneOut:
        return 'odd_one_out';
      case GameType.psychoMemory:
        return 'psycho_memory';
      case GameType.psychoDirections:
        return 'psycho_directions';
      case GameType.psychoBrick:
        return 'psycho_brick';
      case GameType.psychoConcentration:
        return 'psycho_concentration';
      case GameType.psychoPerceptual:
        return 'psycho_perceptual';
      case GameType.parchiGame:
        return 'parchi_game';
      case GameType.rmcsGame:
        return 'rmcs_game';
      case GameType.simonPiano:
        return 'simon_piano';
      case GameType.pianoTilesRush:
        return 'piano_tiles_rush';
      case GameType.cardFlipMemory:
        return 'card_flip_memory';
      case GameType.shellShuffle:
        return 'shell_shuffle';
      case GameType.neonSnake:
        return 'neon_snake';
      case GameType.towerHanoi:
        return 'tower_hanoi';
      case GameType.waterSort:
        return 'water_sort';
      case GameType.wordAnagram:
        return 'word_anagram';
      case GameType.mazeRunner:
        return 'maze_runner';
      case GameType.vanishingTicTacToe:
        return 'vanishing_tic_tac_toe';
      case GameType.minesweeper:
        return 'minesweeper';
      case GameType.nonogram:
        return 'nonogram';
      case GameType.game2048:
        return 'game_2048';
      case GameType.reverseDirection:
        return 'reverse_direction';
    }
  }

  /// Display title shown on game cards, HUDs, and scorecards.
  String get title {
    switch (this) {
      case GameType.reaction:
        return 'Reaction Time';
      case GameType.schulte:
        return 'Schulte Table';
      case GameType.numberMemory:
        return 'Number Memory';
      case GameType.patternMemory:
        return 'Pattern Memory';
      case GameType.stroop:
        return 'Stroop Focus';
      case GameType.sudoku:
        return 'Sudoku';
      case GameType.slidingPuzzle:
        return 'Picture Puzzle';
      case GameType.numberConnect:
        return 'Number Cutting 1–15';
      case GameType.mentalMath:
        return 'Speed Math Blitz';
      case GameType.nBackMemory:
        return 'N-Back Memory';
      case GameType.oddOneOut:
        return 'Odd One Out';
      case GameType.psychoMemory:
        return 'Station Memory';
      case GameType.psychoDirections:
        return 'Directions & Watch';
      case GameType.psychoBrick:
        return '3D Brick Depth';
      case GameType.psychoConcentration:
        return 'Digit & Figure Match';
      case GameType.psychoPerceptual:
        return 'Perceptual Hex';
      case GameType.parchiGame:
        return '16 Parchi';
      case GameType.rmcsGame:
        return 'Raja Mantri Chor Sipahi';
      case GameType.simonPiano:
        return 'Simon Piano';
      case GameType.pianoTilesRush:
        return 'Piano Tiles Rush';
      case GameType.cardFlipMemory:
        return 'Card Flip Match';
      case GameType.shellShuffle:
        return 'Shell Shuffle';
      case GameType.neonSnake:
        return 'Neon Mind Snake';
      case GameType.towerHanoi:
        return 'Tower of Hanoi';
      case GameType.waterSort:
        return 'Color Water Sort';
      case GameType.wordAnagram:
        return 'Word Anagram Blitz';
      case GameType.mazeRunner:
        return 'Neon Maze Runner';
      case GameType.vanishingTicTacToe:
        return 'Vanishing XO';
      case GameType.minesweeper:
        return 'Minesweeper Grid';
      case GameType.nonogram:
        return 'Nonogram Cross';
      case GameType.game2048:
        return '2048 Merge';
      case GameType.reverseDirection:
        return 'Reverse Reflex';
    }
  }

  /// Concise cognitive domain subtitle.
  String get subtitle {
    switch (this) {
      case GameType.reaction:
        return 'Neural flash reflex';
      case GameType.schulte:
        return 'Peripheral scan speed';
      case GameType.numberMemory:
        return 'Working digit span';
      case GameType.patternMemory:
        return 'Spatial matrix recall';
      case GameType.stroop:
        return 'Interference control';
      case GameType.sudoku:
        return '6×6 & 9×9 deductive logic';
      case GameType.slidingPuzzle:
        return '3×3 & 4×4 spatial slide';
      case GameType.numberConnect:
        return 'Scattered line-cut challenge';
      case GameType.mentalMath:
        return '60s progressive arithmetic';
      case GameType.nBackMemory:
        return '1-Back & 2-Back shape recall';
      case GameType.oddOneOut:
        return '45s visual scan & rotation';
      case GameType.psychoMemory:
        return 'Railway map recall';
      case GameType.psychoDirections:
        return 'Table & watch logic';
      case GameType.psychoBrick:
        return 'Isometric contact count';
      case GameType.psychoConcentration:
        return '45s Yes/No impulse';
      case GameType.psychoPerceptual:
        return 'Odd hexagon scan';
      case GameType.parchiGame:
        return 'Ram-Sita & Raja-Mantri';
      case GameType.rmcsGame:
        return '1000-800-500-0 Guessing';
      case GameType.simonPiano:
        return 'Audio-visual sequence memory';
      case GameType.pianoTilesRush:
        return '4-lane falling reflex rush';
      case GameType.cardFlipMemory:
        return '3D spatial pair memory';
      case GameType.shellShuffle:
        return 'Multi-orb visual tracking';
      case GameType.neonSnake:
        return 'Dynamic color-rule arcade';
      case GameType.towerHanoi:
        return 'Multi-step peg planning';
      case GameType.waterSort:
        return 'Liquid logic categorization';
      case GameType.wordAnagram:
        return '60s scrambled word blitz';
      case GameType.mazeRunner:
        return 'Spatial corridor pathfinder';
      case GameType.vanishingTicTacToe:
        return '3-piece zero-draw strategy';
      case GameType.minesweeper:
        return '6×6 & 8×8 logic sweep';
      case GameType.nonogram:
        return '5×5 clue deduction';
      case GameType.game2048:
        return '4×4 exponential merge';
      case GameType.reverseDirection:
        return '45s Stroop arrow switch';
    }
  }

  /// Short unit label for the primary score metric.
  String get unit {
    switch (this) {
      case GameType.reaction:
        return 'ms';
      case GameType.schulte:
        return 's';
      case GameType.numberMemory:
        return 'digits';
      case GameType.patternMemory:
      case GameType.simonPiano:
        return 'lvl';
      case GameType.stroop:
        return 'pts';
      case GameType.sudoku:
      case GameType.slidingPuzzle:
      case GameType.numberConnect:
      case GameType.parchiGame:
      case GameType.cardFlipMemory:
      case GameType.towerHanoi:
      case GameType.waterSort:
      case GameType.mazeRunner:
      case GameType.vanishingTicTacToe:
      case GameType.minesweeper:
      case GameType.nonogram:
        return 's';
      case GameType.mentalMath:
      case GameType.psychoDirections:
      case GameType.psychoBrick:
      case GameType.psychoConcentration:
      case GameType.rmcsGame:
      case GameType.shellShuffle:
      case GameType.game2048:
      case GameType.reverseDirection:
        return 'pts';
      case GameType.neonSnake:
        return 'orbs';
      case GameType.wordAnagram:
        return 'words';
      case GameType.pianoTilesRush:
        return 'tiles';
      case GameType.nBackMemory:
        return '%';
      case GameType.oddOneOut:
      case GameType.psychoPerceptual:
        return 'grids';
      case GameType.psychoMemory:
        return 'hits';
    }
  }

  /// Whether a smaller numeric score represents better performance.
  bool get isLowerBetter {
    switch (this) {
      case GameType.reaction:
      case GameType.schulte:
      case GameType.sudoku:
      case GameType.slidingPuzzle:
      case GameType.numberConnect:
      case GameType.parchiGame:
      case GameType.cardFlipMemory:
      case GameType.towerHanoi:
      case GameType.waterSort:
      case GameType.mazeRunner:
      case GameType.vanishingTicTacToe:
      case GameType.minesweeper:
      case GameType.nonogram:
        return true;
      case GameType.numberMemory:
      case GameType.patternMemory:
      case GameType.stroop:
      case GameType.mentalMath:
      case GameType.nBackMemory:
      case GameType.oddOneOut:
      case GameType.psychoMemory:
      case GameType.psychoDirections:
      case GameType.psychoBrick:
      case GameType.psychoConcentration:
      case GameType.psychoPerceptual:
      case GameType.rmcsGame:
        return false;
      case GameType.simonPiano:
      case GameType.pianoTilesRush:
      case GameType.shellShuffle:
      case GameType.neonSnake:
      case GameType.wordAnagram:
      case GameType.game2048:
      case GameType.reverseDirection:
        return false;
    }
  }

  /// Formats just the numeric value according to the game's precision.
  String formatValue(double score) {
    switch (this) {
      case GameType.reaction:
      case GameType.numberMemory:
      case GameType.patternMemory:
      case GameType.stroop:
      case GameType.mentalMath:
      case GameType.nBackMemory:
      case GameType.oddOneOut:
      case GameType.psychoMemory:
      case GameType.psychoDirections:
      case GameType.psychoBrick:
      case GameType.psychoConcentration:
      case GameType.psychoPerceptual:
      case GameType.rmcsGame:
      case GameType.simonPiano:
      case GameType.pianoTilesRush:
      case GameType.shellShuffle:
      case GameType.neonSnake:
      case GameType.wordAnagram:
      case GameType.game2048:
      case GameType.reverseDirection:
        return score.round().toString();
      case GameType.schulte:
      case GameType.numberConnect:
        return score.toStringAsFixed(2);
      case GameType.sudoku:
      case GameType.slidingPuzzle:
      case GameType.parchiGame:
      case GameType.cardFlipMemory:
      case GameType.towerHanoi:
      case GameType.waterSort:
      case GameType.mazeRunner:
      case GameType.vanishingTicTacToe:
      case GameType.minesweeper:
      case GameType.nonogram:
        return score.toStringAsFixed(1);
    }
  }

  /// Formats the score alongside its unit (e.g., `218 ms`, `18.42 s`, `9 digits`).
  String formatScore(double score) {
    switch (this) {
      case GameType.reaction:
        return '${score.round()} ms';
      case GameType.schulte:
        return '${score.toStringAsFixed(2)} s';
      case GameType.numberMemory:
        final count = score.round();
        return '$count ${count == 1 ? 'digit' : 'digits'}';
      case GameType.patternMemory:
      case GameType.simonPiano:
        return 'Lv ${score.round()}';
      case GameType.stroop:
        return '${score.round()} pts';
      case GameType.sudoku:
      case GameType.slidingPuzzle:
      case GameType.parchiGame:
      case GameType.cardFlipMemory:
      case GameType.towerHanoi:
      case GameType.waterSort:
      case GameType.mazeRunner:
      case GameType.vanishingTicTacToe:
      case GameType.minesweeper:
      case GameType.nonogram:
        return '${score.toStringAsFixed(1)} s';
      case GameType.numberConnect:
        return '${score.toStringAsFixed(2)} s';
      case GameType.mentalMath:
        return '${score.round()} pts';
      case GameType.nBackMemory:
        return '${score.round()}%';
      case GameType.oddOneOut:
      case GameType.psychoPerceptual:
        return '${score.round()} grids';
      case GameType.psychoMemory:
        return '${score.round()}/8';
      case GameType.psychoDirections:
      case GameType.psychoBrick:
      case GameType.psychoConcentration:
      case GameType.rmcsGame:
      case GameType.shellShuffle:
      case GameType.game2048:
      case GameType.reverseDirection:
        return '${score.round()} pts';
      case GameType.pianoTilesRush:
        return '${score.round()} tiles';
      case GameType.neonSnake:
        return '${score.round()} orbs';
      case GameType.wordAnagram:
        return '${score.round()} words';
    }
  }
}

/// Immutable outcome of a single completed cognitive game session.
class GameResult {
  const GameResult({
    required this.gameType,
    required this.score,
    required this.unit,
    required this.isNewBest,
    required this.percentile,
    required this.timestamp,
    this.details = const {},
  });

  final GameType gameType;
  final double score;
  final String unit;
  final bool isNewBest;
  final double percentile;
  final DateTime timestamp;
  final Map<String, String> details;

  /// Human-readable primary score string (e.g., `214 ms`).
  String get formattedScore => gameType.formatScore(score);

  /// Human-readable ranking badge (e.g., `Top 8%`).
  String get topPercentileLabel {
    final top = (100 - percentile).clamp(1, 99).round();
    return 'Top $top%';
  }
}
