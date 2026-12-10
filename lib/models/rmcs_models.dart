import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Four classic roles in Raja-Mantri-Chor-Sipahi (1000-800-500-0).
enum RmcsRole {
  raja('RAJA', 'King', 1000, AppColors.neonGold),
  mantri('MANTRI', 'Minister', 800, AppColors.neonCyan),
  sipahi('SIPAHI', 'Soldier', 500, AppColors.neonMint),
  chor('CHOR', 'Thief', 0, AppColors.neonMagenta);

  const RmcsRole(this.label, this.subtitle, this.basePoints, this.color);

  final String label;
  final String subtitle;
  final int basePoints;
  final Color color;
}

/// Selectable round limit presets for RMCS sessions.
enum RmcsRoundPreset {
  five(5, '5 Rounds'),
  ten(10, '10 Rounds'),
  fifteen(15, '15 Rounds'),
  endless(null, 'Endless');

  const RmcsRoundPreset(this.count, this.label);

  final int? count;
  final String label;
}

/// Completed round record storing all 4 roles and points earned.
class RmcsRoundRecord {
  const RmcsRoundRecord({
    required this.roundNumber,
    required this.roles,
    required this.points,
    required this.mantriSeat,
    required this.guessedSeat,
    required this.mantriCaughtChor,
  });

  final int roundNumber;
  final List<RmcsRole> roles;
  final List<int> points;
  final int mantriSeat;
  final int guessedSeat;
  final bool mantriCaughtChor;

  Map<String, dynamic> toJson() => {
        'roundNumber': roundNumber,
        'roles': roles.map((r) => r.name).toList(),
        'points': points,
        'mantriSeat': mantriSeat,
        'guessedSeat': guessedSeat,
        'mantriCaughtChor': mantriCaughtChor,
      };

  factory RmcsRoundRecord.fromJson(Map<String, dynamic> json) {
    final roleNames = (json['roles'] as List<dynamic>).cast<String>();
    final parsedRoles = roleNames
        .map(
          (name) => RmcsRole.values.firstWhere(
            (r) => r.name == name,
            orElse: () => RmcsRole.chor,
          ),
        )
        .toList();
    final parsedPoints =
        (json['points'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
    return RmcsRoundRecord(
      roundNumber: (json['roundNumber'] as num).toInt(),
      roles: parsedRoles,
      points: parsedPoints,
      mantriSeat: (json['mantriSeat'] as num).toInt(),
      guessedSeat: (json['guessedSeat'] as num).toInt(),
      mantriCaughtChor: json['mantriCaughtChor'] as bool,
    );
  }
}

/// Pure-Dart round shuffling, scoring (1000/800/500/0 + swap), and ranking engine.
abstract final class RmcsEngine {
  static final math.Random _random = math.Random();

  /// Shuffles `[raja, mantri, sipahi, chor]` randomly across 4 seats.
  static List<RmcsRole> dealRoles({math.Random? random}) {
    final rng = random ?? _random;
    final list = List<RmcsRole>.from(RmcsRole.values)..shuffle(rng);
    return list;
  }

  /// Resolves a round given [roles] and Mantri's [guessedSeat].
  ///
  /// - Correct Chor guess: Raja +1000, Mantri +800, Sipahi +500, Chor +0.
  /// - Wrong guess (tapped Sipahi): Raja +1000, Mantri +0, Sipahi +500, Chor +800.
  static RmcsRoundRecord resolveRound({
    required int roundNumber,
    required List<RmcsRole> roles,
    required int guessedSeat,
  }) {
    final mantriSeat = roles.indexOf(RmcsRole.mantri);
    final caught = roles[guessedSeat] == RmcsRole.chor;

    final points = List<int>.generate(4, (seat) {
      switch (roles[seat]) {
        case RmcsRole.raja:
          return 1000;
        case RmcsRole.sipahi:
          return 500;
        case RmcsRole.mantri:
          return caught ? 800 : 0;
        case RmcsRole.chor:
          return caught ? 0 : 800;
      }
    });

    return RmcsRoundRecord(
      roundNumber: roundNumber,
      roles: List<RmcsRole>.unmodifiable(roles),
      points: List<int>.unmodifiable(points),
      mantriSeat: mantriSeat,
      guessedSeat: guessedSeat,
      mantriCaughtChor: caught,
    );
  }

  /// Computes cumulative totals for seats `0..3` from [history].
  static List<int> computeTotals(List<RmcsRoundRecord> history) {
    final totals = [0, 0, 0, 0];
    for (final round in history) {
      for (var i = 0; i < 4; i++) {
        totals[i] += round.points[i];
      }
    }
    return totals;
  }

  /// Returns 1-based rank (`1..4`) for each seat based on [totals].
  static List<int> computeRanks(List<int> totals) {
    return List<int>.generate(4, (i) {
      var betterCount = 0;
      for (var j = 0; j < 4; j++) {
        if (totals[j] > totals[i]) betterCount++;
      }
      return betterCount + 1;
    });
  }

  static String rankLabel(int rank) {
    switch (rank) {
      case 1:
        return '1st';
      case 2:
        return '2nd';
      case 3:
        return '3rd';
      default:
        return '4th';
    }
  }
}
