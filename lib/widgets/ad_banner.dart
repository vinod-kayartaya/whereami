import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../theme/app_theme.dart';

class AdBanner extends StatefulWidget {
  final bool showAds;
  final bool enableRealAds;

  const AdBanner({
    super.key,
    required this.showAds,
    this.enableRealAds = true,
  });

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  static const String _envBannerUnitId = String.fromEnvironment(
    'ADMOB_BANNER_AD_UNIT_ID',
  );

  BannerAd? _bannerAd;
  bool _isLoaded = false;

  String get _adUnitId {
    if (_envBannerUnitId.isNotEmpty) return _envBannerUnitId;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Official Google Mobile Ads test Banner ID for iOS
      return 'ca-app-pub-3940256099942544/2934735716';
    }
    // Official Google Mobile Ads test Banner ID for Android
    return 'ca-app-pub-3940256099942544/6300978111';
  }

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (widget.showAds) {
      _loadAd();
    }
  }

  @override
  void didUpdateWidget(covariant AdBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.showAds && oldWidget.showAds) {
      _disposeAd();
    } else if (widget.showAds && !oldWidget.showAds) {
      _loadAd();
    }
  }

  void _loadAd() {
    if (!widget.enableRealAds || !_isMobilePlatform) return;
    _disposeAd();

    final ad = BannerAd(
      adUnitId: _adUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || !widget.showAds) {
            ad.dispose();
            return;
          }
          setState(() {
            _bannerAd = ad as BannerAd;
            _isLoaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (!mounted) return;
          setState(() {
            _bannerAd = null;
            _isLoaded = false;
          });
        },
      ),
    );
    ad.load();
  }

  void _disposeAd() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _isLoaded = false;
  }

  @override
  void dispose() {
    _disposeAd();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showAds) {
      return const SizedBox.shrink();
    }

    if (_isLoaded && _bannerAd != null) {
      return Container(
        key: const Key('free_user_ad_banner'),
        width: double.infinity,
        color: AppColors.white,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SizedBox(
          width: _bannerAd!.size.width.toDouble(),
          height: _bannerAd!.size.height.toDouble(),
          child: AdWidget(ad: _bannerAd!),
        ),
      );
    }

    // Compact placeholder/reserved slot when ad is loading or in non-mobile/test mode
    return Container(
      key: const Key('free_user_ad_banner'),
      width: double.infinity,
      height: 54,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(
          top: BorderSide(color: AppColors.borderGreen, width: 1),
        ),
      ),
      alignment: Alignment.center,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.ads_click_rounded, size: 16, color: AppColors.textMuted),
          SizedBox(width: 6),
          Text(
            'Ad • Upgrade to Pro for ad-free & Google Maps precision',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
