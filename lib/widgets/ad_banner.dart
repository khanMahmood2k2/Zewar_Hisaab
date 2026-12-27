import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';
import '../services/ad_service.dart';
import '../services/billing_service.dart';

/// Displays an AdMob banner ad at the bottom of a screen unless Pro is active.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _banner;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    BillingService.instance.isProNotifier.addListener(_onProChanged);
    _maybeLoadAd();
  }

  void _onProChanged() {
    if (BillingService.instance.isPro) {
      _disposeBanner();
    } else if (_banner == null) {
      _maybeLoadAd();
    }
    if (mounted) setState(() {});
  }

  Future<void> _maybeLoadAd() async {
    if (BillingService.instance.isPro || !AdService.instance.isSupported) {
      return;
    }
    try {
      final ad = BannerAd(
        adUnitId: AdService.instance.bannerAdUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (mounted) {
              setState(() {
                _banner = null;
                _loaded = false;
              });
            }
          },
        ),
      );
      _banner = ad;
      await ad.load();
    } catch (_) {
      _banner = null;
      _loaded = false;
    }
  }

  void _disposeBanner() {
    _banner?.dispose();
    _banner = null;
    _loaded = false;
  }

  @override
  void dispose() {
    BillingService.instance.isProNotifier.removeListener(_onProChanged);
    _disposeBanner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (BillingService.instance.isPro || !_loaded || _banner == null) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: Center(
        child: SizedBox(
          width: _banner!.size.width.toDouble(),
          height: _banner!.size.height.toDouble(),
          child: AdWidget(ad: _banner!),
        ),
      ),
    );
  }
}
