import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/game_result.dart';

/// High-contrast dark neon color tokens for Reflex & Brain Age.
abstract final class AppColors {
  static const Color background = Color(0xFF0B0F19);
  static const Color surface = Color(0xFF131A2A);
  static const Color surfaceElevated = Color(0xFF1B2438);
  static const Color border = Color(0xFF26324D);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static const Color neonCyan = Color(0xFF00F0FF);
  static const Color neonMint = Color(0xFF00FF9D);
  static const Color neonViolet = Color(0xFFA855F7);
  static const Color neonGold = Color(0xFFFFB800);
  static const Color neonMagenta = Color(0xFFFF2E63);
  static const Color neonBlue = Color(0xFF3B82F6);
  static const Color neonSky = Color(0xFF38BDF8);
  static const Color neonOrange = Color(0xFFFF7A00);
  static const Color neonTeal = Color(0xFF2DD4BF);
  static const Color neonLime = Color(0xFFA3E635);
  static const Color neonIndigo = Color(0xFF818CF8);
  static const Color neonRose = Color(0xFFFB7185);

  /// Returns the dedicated neon accent color for each [GameType].
  static Color accentFor(GameType type) {
    switch (type) {
      case GameType.reaction:
        return neonCyan;
      case GameType.schulte:
        return neonMint;
      case GameType.numberMemory:
        return neonViolet;
      case GameType.patternMemory:
        return neonGold;
      case GameType.stroop:
        return neonMagenta;
      case GameType.sudoku:
        return neonSky;
      case GameType.slidingPuzzle:
        return neonOrange;
      case GameType.numberConnect:
        return neonTeal;
      case GameType.mentalMath:
        return neonLime;
      case GameType.nBackMemory:
        return neonIndigo;
      case GameType.oddOneOut:
        return neonRose;
      case GameType.psychoMemory:
        return neonCyan;
      case GameType.psychoDirections:
        return neonGold;
      case GameType.psychoBrick:
        return neonOrange;
      case GameType.psychoConcentration:
        return neonMint;
      case GameType.psychoPerceptual:
        return neonMagenta;
      case GameType.parchiGame:
        return neonGold;
      case GameType.rmcsGame:
        return neonMagenta;
      case GameType.simonPiano:
        return neonViolet;
      case GameType.pianoTilesRush:
        return neonCyan;
      case GameType.cardFlipMemory:
        return neonMint;
      case GameType.shellShuffle:
        return neonOrange;
      case GameType.neonSnake:
        return neonLime;
      case GameType.towerHanoi:
        return neonIndigo;
      case GameType.waterSort:
        return neonSky;
      case GameType.wordAnagram:
        return neonRose;
      case GameType.mazeRunner:
        return neonTeal;
      case GameType.vanishingTicTacToe:
        return neonCyan;
      case GameType.minesweeper:
        return neonGold;
      case GameType.nonogram:
        return neonMint;
      case GameType.game2048:
        return neonOrange;
      case GameType.reverseDirection:
        return neonMagenta;
    }
  }

  /// Returns the Material icon representing each [GameType].
  static IconData iconFor(GameType type) {
    switch (type) {
      case GameType.reaction:
        return Icons.bolt_rounded;
      case GameType.schulte:
        return Icons.grid_view_rounded;
      case GameType.numberMemory:
        return Icons.pin_rounded;
      case GameType.patternMemory:
        return Icons.apps_rounded;
      case GameType.stroop:
        return Icons.palette_rounded;
      case GameType.sudoku:
        return Icons.grid_on_rounded;
      case GameType.slidingPuzzle:
        return Icons.extension_rounded;
      case GameType.numberConnect:
        return Icons.route_rounded;
      case GameType.mentalMath:
        return Icons.calculate_rounded;
      case GameType.nBackMemory:
        return Icons.psychology_rounded;
      case GameType.oddOneOut:
        return Icons.center_focus_strong_rounded;
      case GameType.psychoMemory:
        return Icons.map_rounded;
      case GameType.psychoDirections:
        return Icons.explore_rounded;
      case GameType.psychoBrick:
        return Icons.view_in_ar_rounded;
      case GameType.psychoConcentration:
        return Icons.compare_rounded;
      case GameType.psychoPerceptual:
        return Icons.hexagon_rounded;
      case GameType.parchiGame:
        return Icons.style_rounded;
      case GameType.rmcsGame:
        return Icons.gavel_rounded;
      case GameType.simonPiano:
        return Icons.piano_rounded;
      case GameType.pianoTilesRush:
        return Icons.queue_music_rounded;
      case GameType.cardFlipMemory:
        return Icons.flip_rounded;
      case GameType.shellShuffle:
        return Icons.blur_circular_rounded;
      case GameType.neonSnake:
        return Icons.gesture_rounded;
      case GameType.towerHanoi:
        return Icons.stacked_bar_chart_rounded;
      case GameType.waterSort:
        return Icons.science_rounded;
      case GameType.wordAnagram:
        return Icons.spellcheck_rounded;
      case GameType.mazeRunner:
        return Icons.turn_right_rounded;
      case GameType.vanishingTicTacToe:
        return Icons.grid_3x3_rounded;
      case GameType.minesweeper:
        return Icons.flag_rounded;
      case GameType.nonogram:
        return Icons.view_quilt_rounded;
      case GameType.game2048:
        return Icons.filter_2_rounded;
      case GameType.reverseDirection:
        return Icons.swap_horiz_rounded;
    }
  }
}

/// Typography helpers pairing Space Grotesk with JetBrains Mono.
abstract final class AppTypography {
  /// Allows widget tests to bypass runtime Google Font fetching cleanly.
  static bool useSystemFontsForTest = false;

  static TextStyle display({
    double fontSize = 24,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppColors.textPrimary,
    double? letterSpacing,
    double? height,
  }) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
    if (useSystemFontsForTest) {
      return base;
    }
    return GoogleFonts.spaceGrotesk(textStyle: base);
  }

  static TextStyle mono({
    double fontSize = 18,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppColors.textPrimary,
    double? letterSpacing,
    double? height,
  }) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (useSystemFontsForTest) {
      return base.copyWith(fontFamily: 'monospace');
    }
    return GoogleFonts.jetBrainsMono(textStyle: base);
  }
}

/// Material 3 dark theme configuration.
abstract final class AppTheme {
  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.neonCyan,
      onPrimary: AppColors.background,
      secondary: AppColors.neonMint,
      onSecondary: AppColors.background,
      tertiary: AppColors.neonViolet,
      error: AppColors.neonMagenta,
      onError: AppColors.textPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      outline: AppColors.border,
    );

    final baseTextTheme = ThemeData.dark(useMaterial3: true).textTheme;
    final textTheme = AppTypography.useSystemFontsForTest
        ? baseTextTheme
        : GoogleFonts.spaceGroteskTextTheme(baseTextTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: colorScheme,
      textTheme: textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: AppTypography.display(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.neonCyan,
          foregroundColor: AppColors.background,
          textStyle: AppTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.border, width: 1.5),
          textStyle: AppTypography.display(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
    );
  }
}
