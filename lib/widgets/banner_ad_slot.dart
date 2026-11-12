import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../ads/ad_config.dart';
import '../ads/ad_service.dart';

/// An anchored adaptive banner for the bottom of a screen (pass it as a
/// Scaffold's `bottomNavigationBar`). It takes the full width, reserves
/// the banner's height once that's known so content doesn't jump when the
/// ad arrives, and shrinks to nothing when ads are off or one fails to
/// load — so it never covers the screen's own content or buttons.
class BannerAdSlot extends StatefulWidget {
  const BannerAdSlot({super.key});

  @override
  State<BannerAdSlot> createState() => _BannerAdSlotState();
}

class _BannerAdSlotState extends State<BannerAdSlot> {
  BannerAd? _ad;
  AdSize? _size;
  bool _loaded = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    AdService.instance.ready.addListener(_load);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load(); // needs MediaQuery for the width, so not in initState
  }

  @override
  void dispose() {
    AdService.instance.ready.removeListener(_load);
    _ad?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_requested || !AdService.instance.ready.value) return;
    _requested = true;

    final width = MediaQuery.sizeOf(context).width.truncate();
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null) return;

    final ad = BannerAd(
      adUnitId: AdConfig.bannerUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _ad = null;
              _size = null;
            });
          }
        },
      ),
    );
    setState(() {
      _ad = ad;
      _size = size;
    });
    await ad.load();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final size = _size;
    if (ad == null || size == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: double.infinity,
        height: size.height.toDouble(),
        child: _loaded
            ? Center(
                child: SizedBox(
                  width: size.width.toDouble(),
                  height: size.height.toDouble(),
                  child: AdWidget(ad: ad),
                ),
              )
            : null,
      ),
    );
  }
}
