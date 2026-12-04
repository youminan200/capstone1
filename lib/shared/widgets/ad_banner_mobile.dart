import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/config/monetization_config.dart';
import '../../core/theme/app_theme.dart';

bool _adsInitialized = false;

bool get _isMobilePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> initializePlatformAds() async {
  if (!_isMobilePlatform || _adsInitialized) return;
  _adsInitialized = true;
  try {
    await MobileAds.instance.initialize();
  } catch (e) {
    debugPrint('Findy AdMob initialization skipped: $e');
  }
}

Widget buildPlatformAdBanner({required String placement}) {
  return _MobileAdBannerView(placement: placement);
}

Future<bool> showPlatformRewardedAd(BuildContext context) async {
  if (!_isMobilePlatform) return false;
  final completer = Completer<bool>();
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    const SnackBar(
      duration: Duration(seconds: 2),
      content: Text('🎬 리워드 광고를 불러오는 중입니다...'),
    ),
  );

  RewardedAd.load(
    adUnitId: MonetizationConfig.currentRewardedAdUnitId,
    request: const AdRequest(),
    rewardedAdLoadCallback: RewardedAdLoadCallback(
      onAdLoaded: (RewardedAd ad) {
        bool earned = false;
        ad.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (ad) {
            ad.dispose();
            if (!completer.isCompleted) completer.complete(earned);
          },
          onAdFailedToShowFullScreenContent: (ad, error) {
            ad.dispose();
            if (!completer.isCompleted) completer.complete(false);
          },
        );
        ad.show(
          onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
            earned = true;
          },
        );
      },
      onAdFailedToLoad: (LoadAdError error) {
        debugPrint('Findy RewardedAd failed: $error');
        if (!completer.isCompleted) completer.complete(false);
      },
    ),
  );

  final loaded = await completer.future.timeout(
    const Duration(seconds: 15),
    onTimeout: () => false,
  );
  if (loaded) return true;

  if (!context.mounted) return false;
  // 광고 인벤토리 미충전 시에도 Findy 플러스 스폰서 미리보기로 24시간 부스트 제공
  final previewConfirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('🎬 Findy 스폰서 리워드'),
      content: const Text(
        '광고 서버 응답 대기 중으로 Findy 스폰서 보상으로 전환되었습니다.\n내 분실물 24시간 상단 부스트를 지금 바로 적용할까요?',
        style: TextStyle(fontSize: 13, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('취소'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('24시간 부스트 적용'),
        ),
      ],
    ),
  );
  return previewConfirmed == true;
}

class _MobileAdBannerView extends StatefulWidget {
  final String placement;

  const _MobileAdBannerView({required this.placement});

  @override
  State<_MobileAdBannerView> createState() => _MobileAdBannerViewState();
}

class _MobileAdBannerViewState extends State<_MobileAdBannerView> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  void _loadBanner() {
    if (!_isMobilePlatform) {
      _loadFailed = true;
      return;
    }

    final banner = BannerAd(
      adUnitId: MonetizationConfig.currentBannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _bannerAd = ad as BannerAd;
            _isLoaded = true;
            _loadFailed = false;
          });
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Findy AdMob banner(${widget.placement}) failed: $error');
          ad.dispose();
          if (!mounted) return;
          setState(() {
            _bannerAd = null;
            _isLoaded = false;
            _loadFailed = true;
          });
        },
      ),
    );
    banner.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    if (_isLoaded && _bannerAd != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'AD · 스폰서 배너',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (MonetizationConfig.isUsingTestAds)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '테스트 광고 모드',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Center(
              child: SizedBox(
                width: _bannerAd!.size.width.toDouble(),
                height: _bannerAd!.size.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
            ),
          ],
        ),
      );
    }

    if (_loadFailed) {
      return _SponsorFallbackBanner(placement: widget.placement);
    }

    return Container(
      width: double.infinity,
      height: 76,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Text(
        'Findy 스폰서 배너 불러오는 중...',
        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    );
  }
}

class _SponsorFallbackBanner extends StatelessWidget {
  final String placement;

  const _SponsorFallbackBanner({required this.placement});

  @override
  Widget build(BuildContext context) {
    final isSearch = placement == 'search';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF8FAFC), Color(0xFFEFF6FF)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'PLUS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isSearch
                  ? '급한 분실물은 Findy 플러스 지도 상단 노출로 빠르게 찾아보세요'
                  : '내 소지품 보호용 방수 QR 키링·스티커로 습득자와 바로 연결하세요',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

