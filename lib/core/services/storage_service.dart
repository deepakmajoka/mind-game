import 'package:shared_preferences/shared_preferences.dart';

import '../../models/game_result.dart';

/// Local persistence wrapper backed by [SharedPreferences].
class StorageService {
  StorageService._(this._prefs);

  static const String _bestPrefix = 'best_score_';
  static const String _streakKey = 'daily_streak';
  static const String _lastPlayedKey = 'last_played_date';
  static const String _gamesPlayedKey = 'games_played_total';
  static const String _brainAgeKey = 'brain_age';
  static const String _mutedKey = 'sound_muted';

  final SharedPreferences _prefs;

  /// Initializes [StorageService] using the platform [SharedPreferences] instance.
  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService._(prefs);
  }

  /// Creates a [StorageService] from an existing [SharedPreferences] instance (for tests).
  factory StorageService.withPreferences(SharedPreferences prefs) {
    return StorageService._(prefs);
  }

  /// Whether sound effects & haptics are muted.
  bool get isMuted => _prefs.getBool(_mutedKey) ?? false;

  Future<void> setMuted(bool muted) async {
    await _prefs.setBool(_mutedKey, muted);
  }

  /// Total completed games across all modes.
  int get gamesPlayed => _prefs.getInt(_gamesPlayedKey) ?? 0;

  Future<int> incrementGamesPlayed() async {
    final next = gamesPlayed + 1;
    await _prefs.setInt(_gamesPlayedKey, next);
    return next;
  }

  /// Returns saved personal best for [type], or `null` if never completed.
  double? getBestScore(GameType type) {
    return _prefs.getDouble('$_bestPrefix${type.storageKey}');
  }

  /// Returns all saved personal bests keyed by [GameType].
  Map<GameType, double> getAllBestScores() {
    final result = <GameType, double>{};
    for (final type in GameType.values) {
      final score = getBestScore(type);
      if (score != null) {
        result[type] = score;
      }
    }
    return result;
  }

  /// Saves [score] if it beats the current personal best (or none exists yet).
  /// Returns `true` if a new personal best was recorded.
  Future<bool> saveScoreIfBest(GameType type, double score) async {
    final current = getBestScore(type);
    final isBetter = current == null ||
        (type.isLowerBetter ? score < current : score > current);
    if (isBetter) {
      await _prefs.setDouble('$_bestPrefix${type.storageKey}', score);
      return true;
    }
    return false;
  }

  /// Cached Brain Age integer, if computed at least once.
  int? get cachedBrainAge => _prefs.getInt(_brainAgeKey);

  Future<void> saveBrainAge(int? age) async {
    if (age == null) {
      await _prefs.remove(_brainAgeKey);
    } else {
      await _prefs.setInt(_brainAgeKey, age);
    }
  }

  /// Last played calendar date formatted as `YYYY-MM-DD`.
  String? get lastPlayedDate => _prefs.getString(_lastPlayedKey);

  /// Returns the active daily streak, resetting to 0 if more than 1 day elapsed.
  int get effectiveStreak {
    final stored = _prefs.getInt(_streakKey) ?? 0;
    final lastStr = lastPlayedDate;
    if (stored <= 0 || lastStr == null) return 0;

    final lastDate = _parseDate(lastStr);
    if (lastDate == null) return 0;

    final today = _today();
    final diffDays = today.difference(lastDate).inDays;
    if (diffDays <= 1) {
      return stored;
    }
    return 0;
  }

  /// Whether the user has completed at least one game today.
  bool get playedToday => lastPlayedDate == _formatDate(_today());

  /// Updates the daily streak for a game completed today and returns the new streak.
  Future<int> recordPlayToday() async {
    final today = _today();
    final todayStr = _formatDate(today);
    final lastStr = lastPlayedDate;
    final currentStreak = _prefs.getInt(_streakKey) ?? 0;

    int nextStreak;
    if (lastStr == todayStr) {
      nextStreak = currentStreak > 0 ? currentStreak : 1;
    } else if (lastStr != null) {
      final lastDate = _parseDate(lastStr);
      if (lastDate != null && today.difference(lastDate).inDays == 1) {
        nextStreak = currentStreak + 1;
      } else {
        nextStreak = 1;
      }
    } else {
      nextStreak = 1;
    }

    await _prefs.setInt(_streakKey, nextStreak);
    await _prefs.setString(_lastPlayedKey, todayStr);
    return nextStreak;
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseDate(String value) {
    final parts = value.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}
