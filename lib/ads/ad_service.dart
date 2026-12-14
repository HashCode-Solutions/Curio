import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_config.dart';

/// Owns everything AdMob: asking for consent (Google's UMP SDK, which shows
/// the GDPR / US-state message set up in the AdMob console when the user's
/// region needs it), starting the SDK once consent allows ads, and keeping
/// one interstitial preloaded for the end of a quiz.
///
/// Ads are Android-only for now, so on every other platform this is a
/// no-op and [ready] stays false.
class AdService {
  AdService._();

  static final instance = AdService._();

  /// True once consent allows ads and the SDK has started. Banner slots
  /// listen to this and load as soon as it flips.
  final ValueNotifier<bool> ready = ValueNotifier(false);

  /// True when the user's region requires a way to change their consent
  /// choice later; Home then shows a "Privacy settings" button.
  final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  bool _initStarted = false;
  InterstitialAd? _interstitial;
  bool _loadingInterstitial = false;
  int _quizzesSinceAd = 0;
  DateTime? _lastShown;

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Collects consent if needed, then starts the SDK. Safe to call more
  /// than once; only the first call does anything.
  Future<void> init() async {
    if (!supported || _initStarted) return;
    _initStarted = true;

    final consentChecked = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
        consentChecked.complete();
      },
      // e.g. offline at launch: fall back to whatever consent was stored
      // last time, which canRequestAds() below reads.
      (_) => consentChecked.complete(),
    );
    await consentChecked.future;

    await _refreshPrivacyOptionsStatus();
    await _startSdkIfAllowed();
  }

  /// Reopens the consent form so the user can change their choice.
  Future<void> showPrivacyOptions() async {
    if (!supported) return;
    await ConsentForm.showPrivacyOptionsForm((_) {});
    await _refreshPrivacyOptionsStatus();
    await _startSdkIfAllowed();
  }

  /// Call when a quiz is finished. Shows an interstitial if one is loaded
  /// and the frequency limits in [AdConfig] allow it, then calls [onDone]
  /// once it's closed. Otherwise calls [onDone] straight away — so the
  /// caller can always navigate from [onDone].
  void maybeShowInterstitial({required VoidCallback onDone}) {
    _quizzesSinceAd++;
    final ad = _interstitial;
    final last = _lastShown;
    final gapOk = last == null || DateTime.now().difference(last) >= AdConfig.interstitialMinGap;

    if (ad == null || _quizzesSinceAd < AdConfig.interstitialEveryNthQuiz || !gapOk) {
      _loadInterstitial();
      onDone();
      return;
    }

    _interstitial = null;
    _quizzesSinceAd = 0;
    _lastShown = DateTime.now();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        onDone();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        onDone();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  Future<void> _refreshPrivacyOptionsStatus() async {
    final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    privacyOptionsRequired.value = status == PrivacyOptionsRequirementStatus.required;
  }

  Future<void> _startSdkIfAllowed() async {
    if (ready.value || !await ConsentInformation.instance.canRequestAds()) return;
    await MobileAds.instance.initialize();
    ready.value = true;
    _loadInterstitial();
  }

  void _loadInterstitial() {
    if (!ready.value || _interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          _loadingInterstitial = false;
        },
        // Try again at the next quiz end rather than retrying in a loop.
        onAdFailedToLoad: (_) => _loadingInterstitial = false,
      ),
    );
  }
}
