import 'package:flutter/material.dart';

import '../core/services/ad_service.dart';

/// Wraps a game screen's [Scaffold] in [PopScope(canPop: false)] so any system
/// back gesture or AppBar back tap pauses gameplay and triggers an interstitial ad
/// before returning cleanly to the previous route.
class GameExitGuard extends StatefulWidget {
  const GameExitGuard({
    super.key,
    required this.ads,
    required this.child,
    this.onBeforeExit,
    this.shouldInterceptExit,
    this.isAdShownForRun,
    this.onMarkAdShown,
  });

  final AdService? ads;
  final Widget child;

  /// Optional callback invoked immediately when exiting (before showing the ad)
  /// to cancel active timers, tickers, or stopwatches.
  final VoidCallback? onBeforeExit;

  /// Optional override returning `false` if a sub-view (like an in-screen QR
  /// scanner) handled the back action internally instead of leaving the game.
  final bool Function()? shouldInterceptExit;

  /// Returns whether an interstitial ad was already shown for the current game run.
  final bool Function()? isAdShownForRun;

  /// Marks `_adShownForRun = true` when exiting via Back so no duplicate ad fires.
  final VoidCallback? onMarkAdShown;

  @override
  State<GameExitGuard> createState() => _GameExitGuardState();
}

class _GameExitGuardState extends State<GameExitGuard> {
  bool _isExiting = false;

  void _handlePopInvoked(bool didPop, Object? result) {
    // Always verify didPop first so automatic or completed pops never trigger ads spuriously.
    if (didPop) return;
    if (_isExiting) return;

    if (widget.shouldInterceptExit != null &&
        !widget.shouldInterceptExit!.call()) {
      return;
    }

    _isExiting = true;
    widget.onBeforeExit?.call();

    final alreadyShown = widget.isAdShownForRun?.call() ?? false;
    final ads = widget.ads;
    if (ads == null || alreadyShown) {
      Navigator.of(context).pop(result);
      return;
    }

    widget.onMarkAdShown?.call();
    ads.showInterstitialAd(
      onComplete: () {
        if (mounted) {
          Navigator.of(context).pop(result);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handlePopInvoked,
      child: widget.child,
    );
  }
}
