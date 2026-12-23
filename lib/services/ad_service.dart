import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Wraps Google Mobile Ads initialization and unit IDs.
/// Uses Google's official Android test banner unit ID by default.
/// Override for release with: --dart-define=ADMOB_BANNER_ID=ca-app-pub-...
class AdService {
  AdService._();
  static final instance = AdService._();

  static const String _androidTestBannerId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _iosTestBannerId =
      'ca-app-pub-3940256099942544/2934735716';
  static const String _configuredBannerId =
      String.fromEnvironment('ADMOB_BANNER_ID', defaultValue: '');

  bool _initialized = false;
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String get bannerAdUnitId {
    if (_configuredBannerId.isNotEmpty) return _configuredBannerId;
    if (defaultTargetPlatform == TargetPlatform.iOS) return _iosTestBannerId;
    return _androidTestBannerId;
  }

  Future<void> init() async {
    if (_initialized || !isSupported) return;
    try {
      await MobileAds.instance.initialize();
      _initialized = true;
    } catch (_) {
      // Safe no-op in widget tests or unsupported environments.
    }
  }
}
