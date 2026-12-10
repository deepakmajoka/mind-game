import 'package:flutter/services.dart';

import 'storage_service.dart';

/// Built-in tactile haptics and system click wrapper with zero external audio files.
class FeedbackService {
  FeedbackService(this._storage);

  final StorageService _storage;

  bool get isMuted => _storage.isMuted;

  Future<void> setMuted(bool muted) => _storage.setMuted(muted);

  /// Light tactile tap + click sound for standard interactions.
  Future<void> tap() async {
    if (isMuted) return;
    await _safeRun(() async {
      await HapticFeedback.lightImpact();
      await SystemSound.play(SystemSoundType.click);
    });
  }

  /// Crisp selection tick for countdowns or grid highlights.
  Future<void> selection() async {
    if (isMuted) return;
    await _safeRun(() => HapticFeedback.selectionClick());
  }

  /// Medium impact + click for round clears and positive feedback.
  Future<void> success() async {
    if (isMuted) return;
    await _safeRun(() async {
      await HapticFeedback.mediumImpact();
      await SystemSound.play(SystemSoundType.click);
    });
  }

  /// Heavy impact for mistakes, false starts, or game-over events.
  Future<void> error() async {
    if (isMuted) return;
    await _safeRun(() => HapticFeedback.heavyImpact());
  }

  /// Celebratory double-pulse haptic for new personal bests.
  Future<void> newBest() async {
    if (isMuted) return;
    await _safeRun(() async {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.click);
      await Future<void>.delayed(const Duration(milliseconds: 90));
      await HapticFeedback.mediumImpact();
    });
  }

  Future<void> _safeRun(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Ignore platform channel errors on unsupported targets or tests.
    }
  }
}
