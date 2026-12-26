import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class RewardedAdService {
  static const String _envRewardedUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_AD_UNIT_ID',
  );

  final bool enableRealAds;

  RewardedAd? _rewardedAd;
  bool _isLoading = false;
  int rewardedCount = 0;

  RewardedAdService({this.enableRealAds = true});

  String get _adUnitId {
    if (_envRewardedUnitId.isNotEmpty) return _envRewardedUnitId;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Official Google Mobile Ads test Rewarded ID for iOS
      return 'ca-app-pub-3940256099942544/1712485313';
    }
    // Official Google Mobile Ads test Rewarded ID for Android
    return 'ca-app-pub-3940256099942544/5224354917';
  }

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void preload() {
    if (!enableRealAds || !_isMobilePlatform) return;
    if (_isLoading || _rewardedAd != null) return;

    _isLoading = true;
    RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _rewardedAd = ad;
        },
        onAdFailedToLoad: (_) {
          _isLoading = false;
          _rewardedAd = null;
        },
      ),
    );
  }

  /// Shows a rewarded video ad and returns true if the user earned the reward.
  Future<bool> showRewardedAd() async {
    if (!enableRealAds || !_isMobilePlatform) {
      rewardedCount++;
      return true;
    }

    final ad = _rewardedAd;
    if (ad == null) {
      preload();
      return false;
    }

    _rewardedAd = null;
    final completer = Completer<bool>();
    var earned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        preload();
        if (!completer.isCompleted) completer.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        preload();
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    await ad.show(
      onUserEarnedReward: (_, _) {
        earned = true;
        rewardedCount++;
      },
    );

    return completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () => earned,
    );
  }

  void dispose() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
  }
}
