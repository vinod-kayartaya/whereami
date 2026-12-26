import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class InterstitialAdService {
  static const String _envInterstitialUnitId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_AD_UNIT_ID',
  );

  final bool enableRealAds;
  final int actionsPerAd;
  final Duration minCooldown;

  InterstitialAd? _interstitialAd;
  bool _isLoading = false;
  int _actionsSinceLastAd = 0;
  DateTime? _lastShownAt;
  int shownCount = 0;

  InterstitialAdService({
    this.enableRealAds = true,
    this.actionsPerAd = 3,
    this.minCooldown = const Duration(seconds: 60),
  });

  String get _adUnitId {
    if (_envInterstitialUnitId.isNotEmpty) return _envInterstitialUnitId;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Official Google Mobile Ads test Interstitial ID for iOS
      return 'ca-app-pub-3940256099942544/4411468910';
    }
    // Official Google Mobile Ads test Interstitial ID for Android
    return 'ca-app-pub-3940256099942544/1033173712';
  }

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void preload() {
    if (!enableRealAds || !_isMobilePlatform) return;
    if (_isLoading || _interstitialAd != null) return;

    _isLoading = true;
    InterstitialAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _interstitialAd = ad;
        },
        onAdFailedToLoad: (_) {
          _isLoading = false;
          _interstitialAd = null;
        },
      ),
    );
  }

  bool _isWithinCooldown(DateTime currentTime) {
    return minCooldown > Duration.zero &&
        _lastShownAt != null &&
        currentTime.difference(_lastShownAt!) < minCooldown;
  }

  /// Shows an interstitial ad for free users (e.g. Share, Maps, History),
  /// respecting the global [minCooldown] so back-to-back popups never occur.
  Future<bool> showAd({
    required bool isSubscribed,
    DateTime? now,
  }) async {
    if (isSubscribed) return false;
    final currentTime = now ?? DateTime.now();
    if (_isWithinCooldown(currentTime)) {
      return false;
    }
    return _presentAd(now: currentTime);
  }

  /// Records a user action and shows a periodic interstitial ad for free users
  /// every [actionsPerAd] clicks (e.g., every 3rd click on "Show Nearby Places"),
  /// respecting [minCooldown].
  Future<bool> maybeShowAd({
    required bool isSubscribed,
    DateTime? now,
  }) async {
    if (isSubscribed) return false;

    _actionsSinceLastAd++;
    if (_actionsSinceLastAd < actionsPerAd) {
      return false;
    }

    final currentTime = now ?? DateTime.now();
    if (_isWithinCooldown(currentTime)) {
      return false;
    }

    _actionsSinceLastAd = 0;
    return _presentAd(now: currentTime);
  }

  Future<bool> _presentAd({DateTime? now}) async {
    _lastShownAt = now ?? DateTime.now();

    if (!enableRealAds || !_isMobilePlatform) {
      // In test/non-mobile mode, record that an ad would have been shown
      shownCount++;
      return true;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      preload();
      return false;
    }

    _interstitialAd = null;
    final completer = Completer<bool>();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        preload();
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        preload();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    shownCount++;
    await ad.show();
    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => true,
    );
  }

  void dispose() {
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }
}
