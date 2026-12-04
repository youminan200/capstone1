import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

Future<void> initializePlatformAds() async {
  // Flutter Web에서는 모바일 전용 AdMob SDK 초기화를 건너뜁니다.
}

Future<bool> showPlatformRewardedAd(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _WebSponsorRewardDialog(),
  );
  return result == true;
}

class _WebSponsorRewardDialog extends StatefulWidget {
  @override
  State<_WebSponsorRewardDialog> createState() => _WebSponsorRewardDialogState();
}

class _WebSponsorRewardDialogState extends State<_WebSponsorRewardDialog> {
  int _remainingSec = 3;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  Future<void> _tick() async {
    while (_remainingSec > 0 && mounted) {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() => _remainingSec--);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _remainingSec <= 0;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('🎬 Findy 스폰서 리워드'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '스폰서 안내를 확인하면 내 분실물 게시글이 24시간 동안 검색·피드 최상단에 무료로 강조 노출됩니다.',
            style: TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
            child: Text(
              done ? '✅ 리워드 적립 완료! 24시간 부스트를 받으세요.' : '⏳ 스폰서 확인 중... ($_remainingSec초)',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('취소'),
        ),
        ElevatedButton(
          onPressed: done ? () => Navigator.of(context).pop(true) : null,
          child: const Text('24시간 부스트 적용'),
        ),
      ],
    );
  }
}

Widget buildPlatformAdBanner({required String placement}) {
  final isSearch = placement == 'search';
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFF8FAFC), Color(0xFFEEF2FF)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text(
            'FINDY+',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isSearch
                    ? '분실물 지도 상단 긴급 부스트 · Findy 플러스'
                    : '방수 QR 분실방지 스티커·키링 & Findy 플러스',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isSearch
                    ? '모바일 앱에서는 AdMob 스폰서 배너가 함께 표시됩니다.'
                    : '마이페이지에서 QR 굿즈 주문 및 긴급 노출 안내를 확인할 수 있어요.',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

