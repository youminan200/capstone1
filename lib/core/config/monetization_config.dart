import 'package:flutter/foundation.dart';

/// Findy 수익화(Google AdMob & Findy 플러스) 중앙 설정
class MonetizationConfig {
  MonetizationConfig._();

  // Google 공식 AdMob 테스트 ID
  // 실제 AdMob 콘솔에서 앱/광고단위를 발급받은 뒤 --dart-define 또는 아래 기본값을 교체하세요.
  static const String _defaultAndroidAppId =
      'ca-app-pub-3940256099942544~3347511713';
  static const String _defaultAndroidBannerUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _defaultIosBannerUnitId =
      'ca-app-pub-3940256099942544/2934735716';
  static const String _defaultAndroidRewardedUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _defaultIosRewardedUnitId =
      'ca-app-pub-3940256099942544/1712485313';

  static const String androidAppId = String.fromEnvironment(
    'FINDY_ADMOB_ANDROID_APP_ID',
    defaultValue: _defaultAndroidAppId,
  );

  static const String androidBannerAdUnitId = String.fromEnvironment(
    'FINDY_ADMOB_ANDROID_BANNER_ID',
    defaultValue: _defaultAndroidBannerUnitId,
  );

  static const String iosBannerAdUnitId = String.fromEnvironment(
    'FINDY_ADMOB_IOS_BANNER_ID',
    defaultValue: _defaultIosBannerUnitId,
  );

  static const String androidRewardedAdUnitId = String.fromEnvironment(
    'FINDY_ADMOB_ANDROID_REWARDED_ID',
    defaultValue: _defaultAndroidRewardedUnitId,
  );

  static const String iosRewardedAdUnitId = String.fromEnvironment(
    'FINDY_ADMOB_IOS_REWARDED_ID',
    defaultValue: _defaultIosRewardedUnitId,
  );

  static String get currentBannerAdUnitId {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return iosBannerAdUnitId;
    }
    return androidBannerAdUnitId;
  }

  static String get currentRewardedAdUnitId {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return iosRewardedAdUnitId;
    }
    return androidRewardedAdUnitId;
  }

  static bool get isUsingTestAds =>
      currentBannerAdUnitId.startsWith('ca-app-pub-3940256099942544/');

  // Findy 플러스(실물 방수 QR 굿즈 · 긴급 분실물 부스트) 운영 정보
  static const String contactEmail = 'youminan2001@naver.com';
  static const int qrGoodsPriceKrw = 6900;
  static const int urgentBoostPriceKrw = 1500;
}

