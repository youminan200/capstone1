import 'package:flutter/material.dart';

import 'ad_banner_mobile.dart'
    if (dart.library.js_interop) 'ad_banner_web.dart' as platform_ad;

Future<void> initializeFindyAds() => platform_ad.initializePlatformAds();

Future<bool> showFindyRewardedAd(BuildContext context) =>
    platform_ad.showPlatformRewardedAd(context);

/// Android/iOS에서는 Google AdMob 배너, Web에서는 Findy 플러스/스폰서 배너를 표시하는 위젯
class FindyAdBanner extends StatelessWidget {
  final String placement;

  const FindyAdBanner({super.key, this.placement = 'dashboard'});

  @override
  Widget build(BuildContext context) {
    return platform_ad.buildPlatformAdBanner(placement: placement);
  }
}

