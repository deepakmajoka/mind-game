import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'storage_service.dart';

/// Manages AdMob initialization, result-screen banners, and post-game interstitials.
///
/// Strictly enforces zero ads during active gameplay and degrades gracefully offline.
class AdService {
  AdService(this._storage);

  final StorageService _storage;

  // Official Google AdMob Test Ad Unit IDs.
  static const String _androidBannerId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _iosBannerId =
      'ca-app-pub-3940256099942544/2934735716';
  static const String _androidInterstitialId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _iosInterstitialId =
      'ca-app-pub-3940256099942544/4411468910';

  /// Show an interstitial every 3 completed games (never mid-game).
  static const int _interstitialInterval = 3;

  InterstitialAd? _interstitialAd;
  bool _isInitialized = false;
  bool _isLoadingInterstitial = false;

  bool get _isMobileSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  String get bannerAdUnitId =>
      Platform.isAndroid ? _androidBannerId : _iosBannerId;

  String get interstitialAdUnitId =>
      Platform.isAndroid ? _androidInterstitialId : _iosInterstitialId;

  /// Initializes the Mobile Ads SDK and preloads an interstitial if supported.
  Future<void> init() async {
    if (!_isMobileSupported || _isInitialized) return;
    try {
      await MobileAds.instance.initialize();
      _isInitialized = true;
      preloadInterstitial();
    } catch (_) {
      // Offline or test environments continue seamlessly without ads.
    }
  }

  /// Preloads an interstitial ad in the background for post-game transitions.
  void preloadInterstitial() {
    if (!_isMobileSupported || !_isInitialized) return;
    if (_interstitialAd != null || _isLoadingInterstitial) return;

    _isLoadingInterstitial = true;
    try {
      InterstitialAd.load(
        adUnitId: interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _isLoadingInterstitial = false;
            _interstitialAd = ad;
          },
          onAdFailedToLoad: (_) {
            _isLoadingInterstitial = false;
            _interstitialAd = null;
          },
        ),
      );
    } catch (_) {
      _isLoadingInterstitial = false;
      _interstitialAd = null;
    }
  }

  /// Records a completed game and shows an interstitial every 3rd game if loaded.
  ///
  /// Always resolves cleanly even when offline or when no ad is cached.
  Future<void> onGameCompleted() async {
    final total = await _storage.incrementGamesPlayed();
    if (!_isMobileSupported || !_isInitialized) return;

    if (total % _interstitialInterval != 0) {
      if (_interstitialAd == null) {
        preloadInterstitial();
      }
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      preloadInterstitial();
      return;
    }

    _interstitialAd = null;
    final completer = Completer<void>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        shownAd.dispose();
        preloadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
      onAdFailedToShowFullScreenContent: (shownAd, _) {
        shownAd.dispose();
        preloadInterstitial();
        if (!completer.isCompleted) completer.complete();
      },
    );

    try {
      await ad.show();
      // Safety timeout so navigation never hangs if platform callback stalls.
      await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () {},
      );
    } catch (_) {
      ad.dispose();
      preloadInterstitial();
    }
  }

  /// Creates and loads a banner ad for the Result Screen, or returns `null` if unsupported.
  BannerAd? createResultBanner({
    required VoidCallback onLoaded,
    required VoidCallback onFailed,
  }) {
    if (!_isMobileSupported || !_isInitialized) return null;

    try {
      final banner = BannerAd(
        adUnitId: bannerAdUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) => onLoaded(),
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            onFailed();
          },
        ),
      );
      banner.load();
      return banner;
    } catch (_) {
      onFailed();
      return null;
    }
  }

  void dispose() {
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }
}
