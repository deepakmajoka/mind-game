import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Selectable 16-card Indian Parchi themes.
enum ParchiTheme {
  ramayan('Ramayan Set', ['RAM', 'SITA', 'LAXMAN', 'HANUMAN']),
  royal('Royal Set', ['RAJA', 'RANI', 'MANTRI', 'SIPAHI']);

  const ParchiTheme(this.label, this.characters);

  final String label;
  final List<String> characters;

  String get subtitle => characters.join(' • ');
}

/// Single folded/unfolded Parchi card.
class ParchiCard {
  const ParchiCard({
    required this.id,
    required this.character,
    required this.copyIndex,
  });

  final String id;
  final String character;
  final int copyIndex;

  Map<String, dynamic> toJson() => {
        'id': id,
        'character': character,
        'copyIndex': copyIndex,
      };

  factory ParchiCard.fromJson(Map<String, dynamic> json) {
    return ParchiCard(
      id: json['id'] as String,
      character: json['character'] as String,
      copyIndex: (json['copyIndex'] as num).toInt(),
    );
  }

  /// Accent color for each classic Parchi character.
  static Color colorFor(String character) {
    switch (character) {
      case 'RAM':
      case 'RAJA':
        return AppColors.neonGold;
      case 'SITA':
      case 'RANI':
        return AppColors.neonMagenta;
      case 'LAXMAN':
      case 'MANTRI':
        return AppColors.neonCyan;
      case 'HANUMAN':
        return AppColors.neonOrange;
      case 'SIPAHI':
        return AppColors.neonMint;
      default:
        return AppColors.neonViolet;
    }
  }

  /// Vector emblem for each classic Parchi character.
  static IconData iconFor(String character) {
    switch (character) {
      case 'RAM':
        return Icons.wb_sunny_rounded;
      case 'SITA':
        return Icons.local_florist_rounded;
      case 'LAXMAN':
        return Icons.gps_fixed_rounded;
      case 'HANUMAN':
        return Icons.flash_on_rounded;
      case 'RAJA':
        return Icons.workspace_premium_rounded;
      case 'RANI':
        return Icons.diamond_rounded;
      case 'MANTRI':
        return Icons.auto_stories_rounded;
      case 'SIPAHI':
        return Icons.shield_rounded;
      default:
        return Icons.style_rounded;
    }
  }
}

/// Pure-Dart 16-card deck dealer, win detector, and smart AI strategy.
abstract final class ParchiDeck {
  static final math.Random _random = math.Random();

  /// Builds all 16 cards (4 characters × 4 copies) and deals 4 cards to 4 seats,
  /// ensuring no seat begins with a pre-solved 4-of-a-kind hand.
  static List<List<ParchiCard>> dealHands(
    ParchiTheme theme, {
    math.Random? random,
  }) {
    final rng = random ?? _random;
    final deck = <ParchiCard>[];
    for (final ch in theme.characters) {
      for (var copy = 0; copy < 4; copy++) {
        deck.add(
          ParchiCard(
            id: '${ch}_$copy',
            character: ch,
            copyIndex: copy,
          ),
        );
      }
    }

    for (var attempt = 0; attempt < 25; attempt++) {
      deck.shuffle(rng);
      final hands = List.generate(
        4,
        (seat) => deck.sublist(seat * 4, seat * 4 + 4),
      );
      if (!hands.any(hasFourOfAKind)) {
        return hands;
      }
    }

    // Deterministic fallback if 25 random shuffles all dealt a 4-of-a-kind.
    return List.generate(4, (seat) {
      return [
        for (var i = 0; i < 4; i++)
          ParchiCard(
            id: '${theme.characters[i]}_$seat',
            character: theme.characters[i],
            copyIndex: seat,
          ),
      ];
    });
  }

  /// Returns true if [hand] contains 4 cards of the exact same character.
  static bool hasFourOfAKind(List<ParchiCard> hand) {
    if (hand.length != 4) return false;
    final first = hand.first.character;
    return hand.every((c) => c.character == first);
  }

  /// Chooses the optimal unwanted card index to pass clockwise: preserves
  /// triples and pairs, shedding singletons first.
  static int pickSmartBotPassIndex(List<ParchiCard> hand, math.Random rng) {
    final counts = <String, int>{};
    for (final card in hand) {
      counts[card.character] = (counts[card.character] ?? 0) + 1;
    }

    var minFreq = 99;
    for (final c in counts.values) {
      if (c < minFreq) minFreq = c;
    }

    final candidateIndices = <int>[];
    for (var i = 0; i < hand.length; i++) {
      if (counts[hand[i].character] == minFreq) {
        candidateIndices.add(i);
      }
    }
    return candidateIndices[rng.nextInt(candidateIndices.length)];
  }
}

/// Public seat metadata broadcast to all players in multiplayer rooms.
class ParchiSeatSummary {
  const ParchiSeatSummary({
    required this.seatIndex,
    required this.name,
    required this.isBot,
    required this.cardCount,
    required this.isConnected,
  });

  final int seatIndex;
  final String name;
  final bool isBot;
  final int cardCount;
  final bool isConnected;

  Map<String, dynamic> toJson() => {
        'seatIndex': seatIndex,
        'name': name,
        'isBot': isBot,
        'cardCount': cardCount,
        'isConnected': isConnected,
      };

  factory ParchiSeatSummary.fromJson(Map<String, dynamic> json) {
    return ParchiSeatSummary(
      seatIndex: (json['seatIndex'] as num).toInt(),
      name: json['name'] as String,
      isBot: json['isBot'] as bool,
      cardCount: (json['cardCount'] as num).toInt(),
      isConnected: json['isConnected'] as bool,
    );
  }
}

/// Ephemeral emoji/text bubble shown above a player's seat for 3 seconds.
class ParchiChatBubble {
  const ParchiChatBubble({
    required this.senderId,
    required this.senderName,
    required this.emoji,
    required this.text,
    required this.expiresAt,
  });

  final int senderId;
  final String senderName;
  final String emoji;
  final String text;
  final DateTime expiresAt;
}

/// Full hand revealed only once a valid SHOW! is verified at round end.
class ParchiRevealHand {
  const ParchiRevealHand({
    required this.seatIndex,
    required this.playerName,
    required this.cards,
  });

  final int seatIndex;
  final String playerName;
  final List<ParchiCard> cards;

  Map<String, dynamic> toJson() => {
        'seatIndex': seatIndex,
        'playerName': playerName,
        'cards': cards.map((c) => c.toJson()).toList(),
      };

  factory ParchiRevealHand.fromJson(Map<String, dynamic> json) {
    final rawCards = (json['cards'] as List<dynamic>)
        .map((e) => ParchiCard.fromJson(e as Map<String, dynamic>))
        .toList();
    return ParchiRevealHand(
      seatIndex: (json['seatIndex'] as num).toInt(),
      playerName: json['playerName'] as String,
      cards: rawCards,
    );
  }
}
