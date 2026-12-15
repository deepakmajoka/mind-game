import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'storage_service.dart';

/// Manages AdMob initialization, result-screen banners, and full-screen interstitials.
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

  InterstitialAd? _interstitialAd;
  bool _isInitialized = false;
  bool _isLoadingInterstitial = false;
  bool _isShowingInterstitial = false;
  int _interstitialAttemptCount = 0;

  /// Optional test hook invoked whenever [showInterstitialAd] is requested.
  @visibleForTesting
  VoidCallback? onInterstitialRequestedForTest;

  /// Number of times [showInterstitialAd] has been triggered (100% frequency).
  @visibleForTesting
  int get interstitialAttemptCount => _interstitialAttemptCount;

  bool get _isMobileSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  String get bannerAdUnitId =>
      Platform.isAndroid ? _androidBannerId : _iosBannerId;

  String get interstitialAdUnitId =>
      Platform.isAndroid ? _androidInterstitialId : _iosInterstitialId;

  /// Initializes the Mobile Ads SDK and immediately preloads an interstitial.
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

  /// Preloads an interstitial ad in the background for post-game or exit transitions.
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

  /// Triggers an interstitial ad at 100% frequency whenever called.
  ///
  /// When offline, unsupported, or if the ad is not yet cached, immediately
  /// invokes [onComplete] without blocking or throwing, and triggers preload.
  Future<void> showInterstitialAd({VoidCallback? onComplete}) async {
    if (_isShowingInterstitial) {
      onComplete?.call();
      return;
    }

    _interstitialAttemptCount++;
    onInterstitialRequestedForTest?.call();

    if (!_isMobileSupported || !_isInitialized) {
      onComplete?.call();
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      preloadInterstitial();
      onComplete?.call();
      return;
    }

    _isShowingInterstitial = true;
    _interstitialAd = null;
    final completer = Completer<void>();
    var completed = false;

    void finish() {
      _isShowingInterstitial = false;
      if (!completed) {
        completed = true;
        onComplete?.call();
      }
      if (!completer.isCompleted) {
        completer.complete();
      }
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        shownAd.dispose();
        preloadInterstitial();
        finish();
      },
      onAdFailedToShowFullScreenContent: (shownAd, _) {
        shownAd.dispose();
        preloadInterstitial();
        finish();
      },
    );

    try {
      await ad.show();
      // Safety timeout so navigation never hangs if a platform callback stalls.
      await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: finish,
      );
    } catch (_) {
      ad.dispose();
      preloadInterstitial();
      finish();
    }
  }

  /// Records a completed game and triggers a full-screen interstitial (100% rate).
  Future<void> onGameCompleted() async {
    await _storage.incrementGamesPlayed();
    await showInterstitialAd();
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
