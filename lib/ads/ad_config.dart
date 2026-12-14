/// AdMob ad unit IDs and how often interstitials may appear.
///
/// The IDs below are Google's public test units, which always serve
/// "Test Ad" creatives and are safe to tap. Before release, replace them
/// with Curio's real ad unit IDs from the AdMob console — and the App ID
/// in android/app/src/main/AndroidManifest.xml.
class AdConfig {
  AdConfig._();

  static const bannerUnitId = 'ca-app-pub-3940256099942544/9214589741';
  static const interstitialUnitId = 'ca-app-pub-3940256099942544/1033173712';

  /// Show an interstitial at most once every this many finished quizzes...
  static const interstitialEveryNthQuiz = 2;

  /// ...and never sooner than this after the previous one.
  static const interstitialMinGap = Duration(minutes: 3);
}
