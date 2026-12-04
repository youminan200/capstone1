import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/app_update_checker.dart';
import 'package:findy_app/core/utils/external_map_launcher.dart';
import 'package:findy_app/core/utils/photo_matcher.dart';
import 'package:findy_app/core/utils/web_notifier.dart';
import 'package:findy_app/shared/widgets/ad_banner_widget.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/feedback_dialog.dart';
import 'package:findy_app/shared/widgets/v2_feature_widgets.dart';
import 'package:findy_app/features/home_map/presentation/kakao_map_view.dart';

/// 메인 바텀 네비게이션 래퍼 쉘 (앱 -> 웹앱 실시간 알림 폴링 포함)
class MainNavigationShell extends ConsumerStatefulWidget {
  final Widget child;
  const MainNavigationShell({super.key, required this.child});

  @override
  ConsumerState<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends ConsumerState<MainNavigationShell> {
  Timer? _inboxPollTimer;
  bool _isPollingInbox = false;
  bool _seededInbox = false;
  final Set<String> _seenClaimIds = <String>{};
  final Map<String, ClaimStatus> _seenClaimStatuses = <String, ClaimStatus>{};
  final Set<String> _seenChatIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateChecker.checkOnce(context);
        _pollIncomingRequests();
      }
    });
    _inboxPollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _pollIncomingRequests();
    });
  }

  @override
  void dispose() {
    _inboxPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollIncomingRequests() async {
    if (!mounted || _isPollingInbox || !ApiService.instance.hasSession) return;
    _isPollingInbox = true;
    try {
      final snapshot = await ApiService.instance.fetchInboxSnapshot();
      if (snapshot == null || !mounted) return;

      final currentUser = ref.read(currentUserProvider);
      ref.read(claimsProvider.notifier).mergeRemoteClaims(snapshot.claims);

      if (!_seededInbox) {
        _seededInbox = true;
        for (final c in snapshot.claims) {
          _seenClaimIds.add(c.id);
          _seenClaimStatuses[c.id] = c.status;
        }
        for (final m in snapshot.incomingChats) {
          _seenChatIds.add(m.id);
        }
        return;
      }

      final newAlerts = <AppNotificationEntity>[];

      for (final c in snapshot.claims) {
        if (!_seenClaimIds.contains(c.id)) {
          _seenClaimIds.add(c.id);
          _seenClaimStatuses[c.id] = c.status;
          if (c.keeperId == currentUser.id || c.requesterId != currentUser.id) {
            newAlerts.add(
              AppNotificationEntity(
                id: 'notif-claim-${c.id}',
                title: '📩 새 수령 요청 도착!',
                message: '${c.requesterName}님이 "${c.itemTitle}" 수령을 요청했습니다.',
                createdAt: DateTime.now(),
                targetRoute: '/claims/status',
              ),
            );
          }
        } else if (_seenClaimStatuses[c.id] != c.status) {
          _seenClaimStatuses[c.id] = c.status;
          newAlerts.add(
            AppNotificationEntity(
              id: 'notif-status-${c.id}-${c.status.name}',
              title: '🔔 수령 요청 상태 변경',
              message: '"${c.itemTitle}" 요청이 [${c.status.label}] 상태로 변경되었습니다.',
              createdAt: DateTime.now(),
              targetRoute: '/claims/status',
            ),
          );
        }
      }

      for (final m in snapshot.incomingChats) {
        if (!_seenChatIds.contains(m.id)) {
          _seenChatIds.add(m.id);
          if (m.senderId != currentUser.id) {
            newAlerts.add(
              AppNotificationEntity(
                id: 'notif-chat-${m.id}',
                title: '💬 ${m.senderName}님의 새 안심채팅 메시지',
                message: m.text,
                createdAt: DateTime.now(),
                targetRoute: '/claims/status',
              ),
            );
          }
        }
      }

      if (newAlerts.isNotEmpty && mounted) {
        final existingNotifs = ref.read(notificationsProvider);
        ref.read(notificationsProvider.notifier).state = [...newAlerts, ...existingNotifs];

        final latest = newAlerts.first;
        WebNotifier.show(
          title: latest.title,
          body: latest.message,
          tag: latest.id,
        );

        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            duration: const Duration(seconds: 4),
            content: Text('${latest.title}\n${latest.message}', maxLines: 2, overflow: TextOverflow.ellipsis),
            action: SnackBarAction(
              label: '바로 확인',
              textColor: Colors.amberAccent,
              onPressed: () {
                if (mounted) context.go('/claims/status');
              },
            ),
          ),
        );
      }
    } finally {
      _isPollingInbox = false;
    }
  }

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    if (location.startsWith('/main/map')) return 1;
    if (location.startsWith('/item/register')) return 2;
    if (location.startsWith('/claims/status')) return 3;
    if (location.startsWith('/profile/edit')) return 4;
    return 0; // /main
  }

  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go('/main');
        break;
      case 1:
        context.go('/main/map');
        break;
      case 2:
        context.go('/item/register');
        break;
      case 3:
        context.go('/claims/status');
        break;
      case 4:
        context.go('/profile/edit');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = _calculateSelectedIndex(context);

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: selectedIndex,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        onTap: (index) => _onItemTapped(index, context),
        items: const [

          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home_filled), label: '홈'),
          BottomNavigationBarItem(icon: Icon(Icons.map_outlined), activeIcon: Icon(Icons.map), label: '주변지도'),
          BottomNavigationBarItem(
            icon: CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.primary,
              child: Icon(Icons.add, size: 18, color: Colors.white),
            ),
            label: '물건등록',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.inbox_outlined), activeIcon: Icon(Icons.inbox), label: '수령관리'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: '내정보'),
        ],
      ),
    );
  }
}

/// 홈 대시보드 화면
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final blockedUsers = ref.watch(blockedUserIdsProvider);
    final items = ref.watch(itemsProvider).where((i) => !blockedUsers.contains(i.userId)).toList();
    final notifs = ref.watch(notificationsProvider);
    final unreadNotifs = notifs.where((n) => !n.isRead).length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.travel_explore_rounded, color: AppColors.primary, size: 26),
            const SizedBox(width: 8),
            Text(
              'Findy',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: '친구에게 Findy 앱 공유',
            onPressed: () async {
              await Clipboard.setData(
                const ClipboardData(text: '${ApiService.officialWebUrl}/download.html'),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: AppColors.primary,
                  content: Text('🔗 Findy 앱 설치·초대 링크가 클립보드에 복사되었습니다!'),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.mark_email_unread_outlined),
            tooltip: '개발자에게 피드백 보내기',
            onPressed: () => showFeedbackDialog(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => context.push('/search'),
          ),
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_outlined),
                onPressed: () => context.push('/notifications'),
              ),
              if (unreadNotifs > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$unreadNotifs',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(itemsProvider.notifier).loadFromDb(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 환영 배너 & AI 스마트 매칭 현황 카드
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF673AB7), Color(0xFF9575CD)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '안녕하세요, ${user.name}님!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 14),
                              SizedBox(width: 4),
                              Text('AI 엔진 가동중', style: TextStyle(color: Colors.white, fontSize: 11)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '잃어버린 소중한 물건을 AI 분석과\n지도 기반 매칭으로 가장 빠르게 찾아보세요.',
                      style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => context.push('/item/register'),
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                      label: const Text('새 분실·습득물 등록하기'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        minimumSize: const Size(double.infinity, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              if (kIsWeb) const _WebPushOptInBanner(),

              // 내 실시간 자동 감지 위치 카드
              Consumer(
                builder: (context, ref, _) {
                  final locAsync = ref.watch(currentLocationProvider);
                  final currentLoc = locAsync.value ?? LocationService.defaultLocation;
                  final nearby200 = items.where((item) {
                    final d = LocationService.getDistanceBetween(
                      currentLoc.latitude,
                      currentLoc.longitude,
                      item.latitude,
                      item.longitude,
                    );
                    return d <= 200.0;
                  }).toList()
                    ..sort((a, b) {
                      final da = LocationService.getDistanceBetween(
                        currentLoc.latitude,
                        currentLoc.longitude,
                        a.latitude,
                        a.longitude,
                      );
                      final db = LocationService.getDistanceBetween(
                        currentLoc.latitude,
                        currentLoc.longitude,
                        b.latitude,
                        b.longitude,
                      );
                      return da.compareTo(db);
                    });

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => context.go('/main/map'),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFF673AB7).withValues(alpha: 0.2)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF673AB7).withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: locAsync.isLoading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                                      )
                                    : const Icon(Icons.my_location, size: 16, color: AppColors.primary),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '자동 감지된 내 실시간 위치',
                                      style: TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      currentLoc.addressName,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'GPS 재측정',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.refresh_rounded, size: 18, color: AppColors.primary),
                                onPressed: () => ref.read(currentLocationProvider.notifier).refreshLocation(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.28)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.radar_rounded, size: 18, color: AppColors.primary),
                                const SizedBox(width: 6),
                                const Expanded(
                                  child: Text(
                                    '📡 내 GPS 반경 200m 이내 물건',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: nearby200.isEmpty ? const Color(0xFFF1F5F9) : AppColors.primaryContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${nearby200.length}건',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: nearby200.isEmpty ? AppColors.textSecondary : AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (nearby200.isEmpty)
                              const Text(
                                '현재 GPS 반경 200m 이내에 등록된 물품이 없습니다. 지도 레이더나 실물 사진 검색으로 주변을 탐색해 보세요.',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                              )
                            else
                              SizedBox(
                                height: 112,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: nearby200.length,
                                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                                  itemBuilder: (context, idx) {
                                    final item = nearby200[idx];
                                    final distMeters = LocationService.getDistanceBetween(
                                      currentLoc.latitude,
                                      currentLoc.longitude,
                                      item.latitude,
                                      item.longitude,
                                    ).round();
                                    final isReal = PhotoMatcher.isUserRealPhoto(item.imageUrl);
                                    return InkWell(
                                      onTap: () => context.push('/item/detail/${item.id}'),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: 210,
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: Row(
                                          children: [
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(8),
                                              child: AppItemImage(
                                                imageUrl: item.imageUrl,
                                                category: item.category,
                                                width: 64,
                                                height: 84,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Wrap(
                                                    spacing: 4,
                                                    children: [
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: AppColors.primary,
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Text(
                                                          '${distMeters}m',
                                                          style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                                        ),
                                                      ),
                                                      if (isReal)
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: const Color(0xFFDCFCE7),
                                                            borderRadius: BorderRadius.circular(6),
                                                          ),
                                                          child: const Text(
                                                            '실물',
                                                            style: TextStyle(fontSize: 9.5, color: Color(0xFF166534), fontWeight: FontWeight.bold),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 5),
                                                  Text(
                                                    item.title,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                    ),
                                    onPressed: () => context.go('/main/map'),
                                    icon: const Icon(Icons.track_changes_rounded, size: 15),
                                    label: const Text('지도 200m 레이더', style: TextStyle(fontSize: 12)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                    ),
                                    onPressed: () => context.push('/search'),
                                    icon: const Icon(Icons.image_search_rounded, size: 15),
                                    label: const Text('실물 사진 찾기', style: TextStyle(fontSize: 12)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 16),

              // 빠른 바로가기 그리드 (4대 기능 + v2.0 통합)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        title: '내 주변 지도',
                        subtitle: '카카오맵 발견사진 마커',
                        icon: Icons.location_on,
                        color: const Color(0xFF673AB7),
                        onTap: () => context.go('/main/map'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickActionCard(
                        title: 'AI 추천 매칭',
                        subtitle: '실물 사진·GPS AI 분석',
                        icon: Icons.auto_fix_high,
                        color: const Color(0xFF9C27B0),
                        onTap: () {
                          final target = items.where((i) => i.userId == user.id).firstOrNull ?? items.firstOrNull;
                          if (target != null) {
                            context.push('/matching/${target.id}');
                          } else {
                            context.push('/search');
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        title: '경찰청 LOST112',
                        subtitle: '전국 경찰서·지하철 유실물',
                        icon: Icons.local_police_outlined,
                        color: const Color(0xFF0284C7),
                        onTap: () => showLost112SyncSheet(context, ref),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickActionCard(
                        title: '스마트 QR·리워드',
                        subtitle: '분실방지 스티커 & 포인트',
                        icon: Icons.qr_code_2_rounded,
                        color: const Color(0xFF15803D),
                        onTap: () => context.go('/profile/edit'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              const FindyAdBanner(placement: 'dashboard'),
              const SizedBox(height: 22),

              // 실시간 최근 분실·습득물 피드 헤더
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '최근 등록된 물건',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  TextButton(
                    onPressed: () => context.push('/search'),
                    child: const Text('전체보기', style: TextStyle(color: AppColors.primary)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // 리스트 (빈 상태 안내 + 앱 초대 공유 포함)
              if (items.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.primaryContainer,
                        child: Icon(Icons.travel_explore_rounded, size: 30, color: AppColors.primary),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '아직 등록된 분실·습득물이 없습니다',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '첫 번째 분실물이나 습득물을 등록해 실시간 AI 매칭을 시작해 보세요!',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => context.push('/item/register'),
                              icon: const Icon(Icons.add_circle_outline, size: 17),
                              label: const Text('물품 등록하기', style: TextStyle(fontSize: 12.5)),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  const ClipboardData(text: '${ApiService.officialWebUrl}/download.html'),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: AppColors.primary,
                                    content: Text('🔗 Findy 앱 초대 링크가 복사되었습니다! 지인에게 공유해 보세요.'),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.share_rounded, size: 17),
                              label: const Text('앱 초대 링크 복사', style: TextStyle(fontSize: 12.5)),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _ItemFeedCard(item: item);
                  },
                ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemFeedCard extends StatelessWidget {
  final LostFoundItemEntity item;
  const _ItemFeedCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MM월 dd일 HH:mm');

    return Card(
      child: InkWell(
        onTap: () => context.push('/item/detail/${item.id}'),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 썸네일
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 80,
                  height: 80,
                  child: AppItemImage(
                    imageUrl: item.imageUrl,
                    category: item.category,
                    width: 80,
                    height: 80,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // 정보
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              item.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                              AppBadge.status(item.status.label),
                              if (item.isBoosted)
                                const AppBadge(
                                  label: '⚡ 부스트',
                                  backgroundColor: Color(0xFFFEF3C7),
                                  textColor: Color(0xFFB45309),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          dateFormat.format(item.date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: AppColors.textHint),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            item.locationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 13, color: AppColors.primary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '보관/소지: ${item.displayCustodyInfo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (item.aiFeature != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: item.aiFeature!.tags.take(3).map((tag) => AppBadge.ai('#$tag')).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 지도 기반 분실/습득물 위치 탐색 화면 (인터랙티브 모의 맵)
class MapExploreScreen extends ConsumerStatefulWidget {
  const MapExploreScreen({super.key});

  @override
  ConsumerState<MapExploreScreen> createState() => _MapExploreScreenState();
}

class _MapExploreScreenState extends ConsumerState<MapExploreScreen> {
  ItemType? _selectedFilter;
  LostFoundItemEntity? _focusedItem;
  StorageLockerEntity? _focusedLocker;
  String? _dismissedNewlyId;
  bool _isPreviewCardDismissed = true;
  int _openModalCount = 0;
  bool _showLockers = true;
  String _mapProvider = 'kakao'; // 'kakao' | 'google'
  final TextEditingController _regionSearchCtrl = TextEditingController();
  bool _isSearchingRegion = false;
  int _mapInitialZoom = 14;
  String _selectedProvinceCode = 'ALL';
  bool? _searchPanelExpandedOverride;
  bool _onlyWithin200m = false;

  Widget _buildMapPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color selectedBg = const Color(0xFF0284C7),
    Color? unselectedBg,
    Color selectedFg = Colors.white,
  }) {
    return Material(
      color: selected ? selectedBg : (unselectedBg ?? Colors.white.withValues(alpha: 0.96)),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? selectedBg : const Color(0xFFCBD5E1),
            ),
          ),
          child: Text(
            label,
            softWrap: false,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.bold : FontWeight.w600,
              color: selected ? selectedFg : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _regionSearchCtrl.dispose();
    super.dispose();
  }

  void _selectProvince(ProvinceRegionGroup group) {
    ref.read(currentLocationProvider.notifier).setManualLocation(group.center);
    setState(() {
      _selectedProvinceCode = group.code;
      _focusedItem = null;
      _focusedLocker = null;
      _isPreviewCardDismissed = true;
      _mapInitialZoom = group.code == 'ALL' ? 7 : 13;
    });
  }

  void _selectSubRegion(String provinceCode, LocationData loc) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    ref.read(currentLocationProvider.notifier).setManualLocation(loc);
    setState(() {
      _selectedProvinceCode = provinceCode;
      _focusedItem = null;
      _focusedLocker = null;
      _isPreviewCardDismissed = true;
      _mapInitialZoom = 14;
      if (isMobile) {
        _searchPanelExpandedOverride = false;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0284C7),
        content: Text('📍 ${loc.addressName} GPS로 이동했습니다. 아이콘을 눌러 분실물·보관함을 확인하세요.'),
      ),
    );
  }

  Future<void> _handleRegionSearch() async {
    final query = _regionSearchCtrl.text.trim();
    if (query.isEmpty || _isSearchingRegion) return;
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    if (query.contains('전지역') || query.contains('전국') || query.contains('대한민국')) {
      _selectProvince(LocationService.provinceGroups.first);
      if (isMobile && mounted) {
        setState(() => _searchPanelExpandedOverride = false);
      }
      FocusScope.of(context).unfocus();
      return;
    }
    setState(() => _isSearchingRegion = true);
    try {
      final result = await LocationService.searchLocationByQuery(query);
      if (!mounted) return;
      if (result == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"$query" 지역을 찾지 못했습니다. (예: 전지역, 전북, 전주, 안동, 영주, 원주, 제천, 구미)')),
        );
        return;
      }
      final matchedCode = LocationService.findProvinceCode(query) != 'ALL'
          ? LocationService.findProvinceCode(query)
          : LocationService.findProvinceCode(result.addressName);
      ref.read(currentLocationProvider.notifier).setManualLocation(result);
      setState(() {
        _selectedProvinceCode = matchedCode;
        _focusedItem = null;
        _focusedLocker = null;
        _isPreviewCardDismissed = true;
        _mapInitialZoom = 14;
        if (isMobile) {
          _searchPanelExpandedOverride = false;
        }
      });
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0284C7),
          content: Text('📍 ${result.addressName} GPS로 이동했습니다. 지도를 확대해 아이콘을 눌러보세요.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSearchingRegion = false);
      }
    }
  }

  Future<T?> _runWithMapPaused<T>(Future<T?> Function() openModal) async {
    if (mounted) setState(() => _openModalCount++);
    try {
      return await openModal();
    } finally {
      if (mounted) {
        setState(() => _openModalCount = (_openModalCount - 1).clamp(0, 99));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(newlyRegisteredItemIdProvider, (prev, next) {
      if (next != null && next != prev && mounted) {
        setState(() {
          _focusedItem = null;
          _focusedLocker = null;
          _isPreviewCardDismissed = false;
        });
      }
    });

    final rawItems = ref.watch(itemsProvider);
    final blockedUsers = ref.watch(blockedUserIdsProvider);
    final items = rawItems.where((i) => !blockedUsers.contains(i.userId)).toList();
    final filteredItems = _selectedFilter == null ? items : items.where((i) => i.type == _selectedFilter).toList();
    final currentLocationAsync = ref.watch(currentLocationProvider);
    final myLocation = currentLocationAsync.value ?? LocationService.defaultLocation;
    final newlyRegisteredId = ref.watch(newlyRegisteredItemIdProvider);
    final newlyRegisteredItem = newlyRegisteredId != null
        ? items.where((i) => i.id == newlyRegisteredId).firstOrNull
        : null;

    final sortedFilteredItems = List<LostFoundItemEntity>.from(filteredItems)
      ..sort((a, b) {
        final distA = LocationService.getDistanceBetween(
            myLocation.latitude, myLocation.longitude, a.latitude, a.longitude);
        final distB = LocationService.getDistanceBetween(
            myLocation.latitude, myLocation.longitude, b.latitude, b.longitude);
        return distA.compareTo(distB);
      });

    final visibleMapItems = _onlyWithin200m
        ? sortedFilteredItems.where((item) {
            final d = LocationService.getDistanceBetween(
              myLocation.latitude,
              myLocation.longitude,
              item.latitude,
              item.longitude,
            );
            return d <= 200.0;
          }).toList()
        : sortedFilteredItems;

    // 방금 등록한 물건이 있으면 그 물건을 최우선으로 포커싱하고, 없으면 선택된 물건 또는 가장 가까운 분실물 표시
    final activeItem = _focusedItem ??
        newlyRegisteredItem ??
        visibleMapItems.where((i) => i.type == ItemType.lost).firstOrNull ??
        visibleMapItems.firstOrNull;

    final mapCenterLat = _focusedLocker?.latitude ??
        _focusedItem?.latitude ??
        (_onlyWithin200m ? myLocation.latitude : newlyRegisteredItem?.latitude ?? myLocation.latitude);
    final mapCenterLng = _focusedLocker?.longitude ??
        _focusedItem?.longitude ??
        (_onlyWithin200m ? myLocation.longitude : newlyRegisteredItem?.longitude ?? myLocation.longitude);
    final areaLockers = StorageLockerData.getLockersForArea(
      mapCenterLat,
      mapCenterLng,
      regionName: myLocation.addressName,
    );

    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final isPanelExpanded = _searchPanelExpandedOverride ?? !isMobile;
    final effectiveShowCard = !_isPreviewCardDismissed ||
        (newlyRegisteredItem != null &&
            _focusedItem == null &&
            _focusedLocker == null &&
            _dismissedNewlyId != newlyRegisteredItem.id);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_rounded, size: 20, color: AppColors.primary),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                '주변 분실·습득 카카오맵',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.open_in_new, size: 16, color: Color(0xFF3C1E1E)),
            label: const Text('카카오맵 열기', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF3C1E1E))),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFFEE500),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            onPressed: () {
              final targetLat = _focusedLocker?.latitude ?? _focusedItem?.latitude ?? myLocation.latitude;
              final targetLng = _focusedLocker?.longitude ?? _focusedItem?.longitude ?? myLocation.longitude;
              final targetName = _focusedLocker != null
                  ? _focusedLocker!.name
                  : (_focusedItem != null
                      ? (_focusedItem!.locationName.isNotEmpty ? _focusedItem!.locationName : _focusedItem!.title)
                      : myLocation.addressName);
              ExternalMapLauncher.openKakaoDirections(
                name: targetName,
                lat: targetLat,
                lng: targetLng,
              );
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: currentLocationAsync.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : const Icon(Icons.my_location),
            tooltip: '현재 위치로 갱신',
            onPressed: () async {
              await ref.read(currentLocationProvider.notifier).refreshLocation();
              if (context.mounted) {
                final loc = ref.read(currentLocationProvider).value ?? LocationService.defaultLocation;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('카카오맵 현위치로 갱신되었습니다: ${loc.addressName}')),
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 상단 현위치 안내 바 & 접기 가능한 지역·필터 패널 (지도 iframe과 분리하여 모바일 터치 완벽 보장)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1행: 항상 표시되는 컴팩트 현위치 + 지역·필터 열기/닫기 + 주변 보관소 버튼
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        elevation: 1,
                        child: InkWell(
                          onTap: () => _showLocationSelectSheet(context, ref, myLocation),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF4285F4).withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.near_me, size: 15, color: Color(0xFF4285F4)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    myLocation.addressName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down, size: 17, color: AppColors.textSecondary),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Material(
                      color: _onlyWithin200m ? AppColors.primary : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      elevation: 1,
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _onlyWithin200m = !_onlyWithin200m;
                            _focusedItem = null;
                            _focusedLocker = null;
                            _mapInitialZoom = _onlyWithin200m ? 17 : 14;
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _onlyWithin200m ? AppColors.primary : const Color(0xFFDDD6FE),
                            ),
                          ),
                          child: Text(
                            '🎯 200m',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: _onlyWithin200m ? Colors.white : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Material(
                      color: isPanelExpanded ? const Color(0xFF0F172A) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      elevation: 1,
                      child: InkWell(
                        onTap: () => setState(() => _searchPanelExpandedOverride = !isPanelExpanded),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isPanelExpanded ? const Color(0xFF0F172A) : const Color(0xFFBAE6FD),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPanelExpanded ? Icons.keyboard_arrow_up : Icons.tune_rounded,
                                size: 15,
                                color: isPanelExpanded ? Colors.white : const Color(0xFF0284C7),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isPanelExpanded ? '접기' : '지역·필터',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: isPanelExpanded ? Colors.white : const Color(0xFF0284C7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      elevation: 1,
                      child: InkWell(
                        onTap: () => _showNearbyLockersSheet(context, myLocation, areaLockers),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: const Text('🔐', style: TextStyle(fontSize: 14)),
                        ),
                      ),
                    ),
                  ],
                ),

                // 확장 패널: 지역 검색 + 1순위/2순위 시·도 + 필터 칩
                if (isPanelExpanded) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height *
                          (isMobile ? (effectiveShowCard ? 0.25 : 0.36) : 0.32),
                    ),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFBAE6FD)),
                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3))],
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isMobile) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  '전국 지역 검색 · 필터',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                                ),
                                InkWell(
                                  onTap: () => setState(() => _searchPanelExpandedOverride = false),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      '닫기 ✕',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],
                          // 검색 입력창 + 버튼
                          Row(
                            children: [
                              const Icon(Icons.search, size: 17, color: Color(0xFF0284C7)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _regionSearchCtrl,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: (_) => _handleRegionSearch(),
                                  style: const TextStyle(fontSize: 12.5),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                                    border: InputBorder.none,
                                    hintText: '지역·역 검색 (전지역, 전북, 안동, 원주...)',
                                    hintStyle: TextStyle(fontSize: 11.5, color: Colors.black45),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF0284C7),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _isSearchingRegion ? null : _handleRegionSearch,
                                child: _isSearchingRegion
                                    ? const SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Text('검색', style: TextStyle(fontSize: 11.5)),
                              ),
                              const SizedBox(width: 4),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  ref.read(currentLocationProvider.notifier).refreshLocation();
                                  setState(() {
                                    _selectedProvinceCode = 'ALL';
                                    _focusedItem = null;
                                    _mapInitialZoom = 14;
                                    if (isMobile) _searchPanelExpandedOverride = false;
                                  });
                                },
                                child: const Text('📍 GPS', style: TextStyle(fontSize: 11)),
                              ),
                              const SizedBox(width: 4),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  _selectProvince(LocationService.provinceGroups.first);
                                  if (isMobile) {
                                    setState(() => _searchPanelExpandedOverride = false);
                                  }
                                },
                                child: const Text('🇰🇷 전지역', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                          const Divider(height: 12),
                          // 1순위: 전지역 및 17개 시·도 선택 바 (잘림 없음)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    '1순위',
                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                ...LocationService.provinceGroups.map((group) {
                                  final isSelected = _selectedProvinceCode == group.code;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: _buildMapPill(
                                      label: group.code == 'ALL' ? group.label : group.shortLabel,
                                      selected: isSelected,
                                      onTap: () => _selectProvince(group),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          // 2순위: 선택된 시·도의 주변 지역 바
                          if (_selectedProvinceCode != 'ALL') ...[
                            const SizedBox(height: 6),
                            Builder(builder: (context) {
                              final activeGroup = LocationService.getProvinceGroup(_selectedProvinceCode);
                              final subs = activeGroup.subRegions;
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '2순위 ${activeGroup.shortLabel}',
                                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    ...subs.map((sub) {
                                      final parts = sub.addressName.split(' ');
                                      final shortCity = parts.length >= 2 ? parts[1] : sub.addressName;
                                      final isSelected = myLocation.addressName == sub.addressName;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 6),
                                        child: _buildMapPill(
                                          label: '📍 $shortCity',
                                          selected: isSelected,
                                          selectedBg: AppColors.primary,
                                          onTap: () => _selectSubRegion(activeGroup.code, sub),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }),
                          ],
                          const SizedBox(height: 6),
                          // 필터 및 도구 바 (잘림 없음)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildMapPill(
                                  label: '전체 (${items.length})',
                                  selected: _selectedFilter == null,
                                  selectedBg: AppColors.primary,
                                  onTap: () => setState(() => _selectedFilter = null),
                                ),
                                const SizedBox(width: 6),
                                _buildMapPill(
                                  label: '습득 (${items.where((i) => i.type == ItemType.found).length})',
                                  selected: _selectedFilter == ItemType.found,
                                  selectedBg: const Color(0xFF15803D),
                                  onTap: () => setState(() => _selectedFilter = ItemType.found),
                                ),
                                const SizedBox(width: 6),
                                _buildMapPill(
                                  label: '분실 (${items.where((i) => i.type == ItemType.lost).length})',
                                  selected: _selectedFilter == ItemType.lost,
                                  selectedBg: const Color(0xFFC62828),
                                  onTap: () => setState(() => _selectedFilter = ItemType.lost),
                                ),
                                const SizedBox(width: 6),
                                _buildMapPill(
                                  label: '🎯 반경 200m',
                                  selected: _onlyWithin200m,
                                  selectedBg: AppColors.primary,
                                  onTap: () {
                                    setState(() {
                                      _onlyWithin200m = !_onlyWithin200m;
                                      _focusedItem = null;
                                      _focusedLocker = null;
                                      _mapInitialZoom = _onlyWithin200m ? 17 : 14;
                                    });
                                  },
                                ),
                                const SizedBox(width: 6),
                                _buildMapPill(
                                  label: '🔐 보관함 (${areaLockers.length})',
                                  selected: _showLockers,
                                  selectedBg: const Color(0xFF0284C7),
                                  onTap: () => setState(() => _showLockers = !_showLockers),
                                ),
                                const SizedBox(width: 6),
                                _buildMapPill(
                                  label: '주변 보관소 찾기',
                                  selected: false,
                                  onTap: () => _showNearbyLockersSheet(context, myLocation, areaLockers),
                                ),
                                const SizedBox(width: 6),
                                _buildMapPill(
                                  label: _mapProvider == 'kakao' ? '🗺️ 카카오맵 모드' : '🌐 구글맵 모드',
                                  selected: true,
                                  selectedBg: _mapProvider == 'kakao' ? const Color(0xFFFEE500) : const Color(0xFF15803D),
                                  selectedFg: _mapProvider == 'kakao' ? const Color(0xFF3C1E1E) : Colors.white,
                                  onTap: () {
                                    setState(() {
                                      _mapProvider = _mapProvider == 'kakao' ? 'google' : 'kakao';
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // GPS 반경 200m 이내 물품 전용 UI 스트립
          if (_onlyWithin200m)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              color: const Color(0xFFF5F3FF),
              child: visibleMapItems.isEmpty
                  ? const Text(
                      '📡 내 GPS 반경 200m 이내 등록 물품 0건 (지도에 보라색 200m 구역이 표시됩니다)',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.primary),
                    )
                  : SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: visibleMapItems.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, idx) {
                          final item = visibleMapItems[idx];
                          final distM = LocationService.getDistanceBetween(
                            myLocation.latitude,
                            myLocation.longitude,
                            item.latitude,
                            item.longitude,
                          ).round();
                          return ActionChip(
                            avatar: ClipOval(
                              child: AppItemImage(
                                imageUrl: item.imageUrl,
                                category: item.category,
                                width: 22,
                                height: 22,
                              ),
                            ),
                            label: Text(
                              '${distM}m · ${item.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            backgroundColor: Colors.white,
                            onPressed: () {
                              setState(() {
                                _focusedItem = item;
                                _focusedLocker = null;
                                _isPreviewCardDismissed = false;
                              });
                            },
                          );
                        },
                      ),
                    ),
            ),

          // 실제 Google/Kakao Maps 타일 뷰 (남은 화면 영역 전체 차지, UI와 겹치지 않음)
          Expanded(
            child: KakaoMapView(
              latitude: mapCenterLat,
              longitude: mapCenterLng,
              items: visibleMapItems,
              lockers: _showLockers ? areaLockers : const [],
              mapProvider: _mapProvider,
              initialZoom: _onlyWithin200m ? 17 : _mapInitialZoom,
              radarRadiusMeters: _onlyWithin200m ? 200.0 : null,
              userLatitude: myLocation.latitude,
              userLongitude: myLocation.longitude,
              interactive: _openModalCount == 0,
              onMarkerTap: (itemId) {
                if (_openModalCount > 0) return;
                final found = items.where((i) => i.id == itemId).firstOrNull;
                if (found != null) {
                  setState(() {
                    _focusedItem = found;
                    _focusedLocker = null;
                    _isPreviewCardDismissed = false;
                    if (isMobile) _searchPanelExpandedOverride = false;
                  });
                }
              },
              onLockerTap: (lockerId) {
                if (_openModalCount > 0) return;
                final locker = areaLockers.where((l) => l.id == lockerId).firstOrNull;
                if (locker != null) {
                  setState(() {
                    _focusedLocker = locker;
                    _focusedItem = null;
                    _isPreviewCardDismissed = false;
                    if (isMobile) _searchPanelExpandedOverride = false;
                  });
                }
              },
            ),
          ),

          // 하단 선택된 아이콘 상세 카드 (지도 iframe 밖에 배치하여 버튼 클릭 100% 보장)
          if (effectiveShowCard && _focusedLocker != null) ...[
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(12, isMobile ? 10 : 12, 12, isMobile ? 10 : 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Builder(builder: (context) {
                final locker = _focusedLocker!;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2FE),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${locker.iconEmoji} ${locker.category}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0369A1),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              _isPreviewCardDismissed = true;
                              _focusedLocker = null;
                            }),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              child: Text(
                                '닫기 ✕',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      locker.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 14 : 15),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '📍 ${locker.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '🕒 ${locker.operatingHours} · ${locker.availableSlots}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF0369A1)),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.directions_rounded, size: 16, color: Color(0xFF3C1E1E)),
                            label: const Text(
                              '카카오맵 길찾기',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF3C1E1E)),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFEE500),
                              minimumSize: Size(0, isMobile ? 38 : 42),
                            ),
                            onPressed: () {
                              ExternalMapLauncher.openKakaoDirections(
                                name: locker.name,
                                lat: locker.latitude,
                                lng: locker.longitude,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.public, size: 15, color: Color(0xFF15803D)),
                            label: const Text(
                              '구글맵 길찾기',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF15803D)),
                              minimumSize: Size(0, isMobile ? 38 : 42),
                            ),
                            onPressed: () {
                              ExternalMapLauncher.openGoogleDirections(
                                lat: locker.latitude,
                                lng: locker.longitude,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ] else if (effectiveShowCard && activeItem != null) ...[
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(12, isMobile ? 10 : 12, 12, isMobile ? 10 : 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Builder(builder: (context) {
                final distMeters = LocationService.getDistanceBetween(
                  myLocation.latitude,
                  myLocation.longitude,
                  activeItem.latitude,
                  activeItem.longitude,
                );
                final distStr = distMeters < 1000
                    ? '${distMeters.toInt()}m'
                    : '${(distMeters / 1000).toStringAsFixed(1)}km';
                final rawIdx = sortedFilteredItems.indexWhere((i) => i.id == activeItem.id);
                final currentIdx = rawIdx >= 0 ? rawIdx : 0;
                final thumbSize = isMobile ? 58.0 : 76.0;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 카드 최상단 전용 헤더: 좌측 뱃지/거리/다음물건 + 우측 고정 닫기 버튼
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              activeItem.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDE7F6),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    distStr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                  ),
                                ),
                              ),
                              if (sortedFilteredItems.length > 1) ...[
                                const SizedBox(width: 6),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    final nextIdx = (currentIdx + 1) % sortedFilteredItems.length;
                                    setState(() {
                                      _focusedItem = sortedFilteredItems[nextIdx];
                                      _mapInitialZoom = 14;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    child: Text(
                                      '다음 (${currentIdx + 1}/${sortedFilteredItems.length}) ▸',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Material(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              _isPreviewCardDismissed = true;
                              _dismissedNewlyId = newlyRegisteredItem?.id;
                            }),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              child: Text(
                                '닫기 ✕',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isMobile ? 8 : 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => _showPhotoZoomDialog(context, activeItem),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: thumbSize,
                                  height: thumbSize,
                                  child: AppItemImage(
                                    imageUrl: activeItem.imageUrl,
                                    category: activeItem.category,
                                    width: thumbSize,
                                    height: thumbSize,
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 3,
                                right: 3,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: const Icon(Icons.zoom_in, size: 12, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeItem.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: isMobile ? 13.5 : 15),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  const Icon(Icons.place, size: 13, color: AppColors.error),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      activeItem.locationName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                              if (!isMobile && activeItem.description.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  activeItem.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFBBF7D0)),
                                ),
                                child: Text(
                                  '📍 ${activeItem.custodyLocation.isNotEmpty ? activeItem.custodyLocation : activeItem.displayCustodyInfo}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF166534)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isMobile ? 8 : 10),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.photo_camera_back_outlined, size: 15),
                          label: const Text('사진', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            minimumSize: Size(0, isMobile ? 38 : 42),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _showPhotoZoomDialog(context, activeItem),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.directions_rounded, size: 15, color: Color(0xFF3C1E1E)),
                          label: const Text(
                            '길찾기',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF3C1E1E)),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFEE500),
                            minimumSize: Size(0, isMobile ? 38 : 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            ExternalMapLauncher.openKakaoDirections(
                              name: activeItem.locationName.isNotEmpty ? activeItem.locationName : activeItem.title,
                              lat: activeItem.latitude,
                              lng: activeItem.longitude,
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.verified_rounded, size: 16, color: Colors.white),
                            label: Text(
                              activeItem.type == ItemType.found
                                  ? '등록자(${activeItem.userName})와 즉시 매칭'
                                  : '주인(${activeItem.userName})과 즉시 매칭',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              minimumSize: Size(0, isMobile ? 38 : 42),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () => _showInstantOwnerFinderMatchDialog(context, ref, activeItem),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ] else if (sortedFilteredItems.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Center(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.touch_app_rounded, size: 16, color: Colors.white),
                  label: Text(
                    '아이콘 터치 · 목록 보기 (${sortedFilteredItems.length})',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    elevation: 2,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: () => setState(() {
                    _focusedLocker = null;
                    _isPreviewCardDismissed = false;
                  }),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showLockerDetailDialog(BuildContext context, StorageLockerEntity locker) {
    _runWithMapPaused(() {
      return showDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        builder: (ctx) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFE0F2FE),
                        child: Text(locker.iconEmoji, style: const TextStyle(fontSize: 22)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0F2FE),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                locker.category,
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              locker.name,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        tooltip: '닫기',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  _buildLockerInfoRow(Icons.place_outlined, '위치 주소', locker.address),
                  const SizedBox(height: 8),
                  _buildLockerInfoRow(Icons.access_time_rounded, '운영 시간', locker.operatingHours),
                  const SizedBox(height: 8),
                  _buildLockerInfoRow(Icons.inventory_2_outlined, '보관함 현황', locker.availableSlots),
                  const SizedBox(height: 8),
                  _buildLockerInfoRow(Icons.phone_outlined, '문의 연락처', locker.phone),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('닫기'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.map_rounded, size: 16, color: Color(0xFF3C1E1E)),
                          label: const Text(
                            '카카오맵 길찾기',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF3C1E1E)),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFEE500),
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () {
                            ExternalMapLauncher.openKakaoDirections(
                              name: locker.name,
                              lat: locker.latitude,
                              lng: locker.longitude,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.public, size: 16, color: Color(0xFF15803D)),
                          label: const Text(
                            '구글맵 길찾기',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF15803D)),
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () {
                            ExternalMapLauncher.openGoogleDirections(
                              lat: locker.latitude,
                              lng: locker.longitude,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }

  Widget _buildLockerInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 6),
        SizedBox(
          width: 72,
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        Expanded(
          child: Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  void _showLocationSelectSheet(BuildContext context, WidgetRef ref, LocationData currentLoc) {
    _runWithMapPaused(() {
      return showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isDismissible: true,
        enableDrag: true,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) {
          final textCtrl = TextEditingController(text: currentLoc.addressName);
          var sheetProvinceCode = _selectedProvinceCode == 'ALL'
              ? (LocationService.findProvinceCode(currentLoc.addressName) == 'ALL'
                  ? '전북'
                  : LocationService.findProvinceCode(currentLoc.addressName))
              : _selectedProvinceCode;
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              final activeGroup = LocationService.getProvinceGroup(sheetProvinceCode);
              return Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('내 실제 위치 · 지역 선택', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '1순위(전지역 / 시·도)를 먼저 선택하고 2순위(주변 시·군·구)를 선택하거나 직접 입력하세요:',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: textCtrl,
                              decoration: InputDecoration(
                                hintText: '예: 전라북도 익산시, 경북 안동, 강원 원주, 충북 제천',
                                prefixIcon: const Icon(Icons.edit_location_alt, color: AppColors.primary),
                                filled: true,
                                fillColor: const Color(0xFFF9FAFB),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            onPressed: () async {
                              final customName = textCtrl.text.trim();
                              if (customName.isNotEmpty) {
                                final searched = await LocationService.searchLocationByQuery(customName);
                                final nextLoc = searched ??
                                    LocationData(
                                      latitude: currentLoc.latitude,
                                      longitude: currentLoc.longitude,
                                      addressName: customName,
                                    );
                                final nextCode = LocationService.findProvinceCode(customName) != 'ALL'
                                    ? LocationService.findProvinceCode(customName)
                                    : LocationService.findProvinceCode(nextLoc.addressName);
                                ref.read(currentLocationProvider.notifier).setManualLocation(nextLoc);
                                if (mounted) {
                                  setState(() {
                                    _selectedProvinceCode = nextCode;
                                    _focusedItem = null;
                                    _mapInitialZoom = nextCode == 'ALL' &&
                                            (customName.contains('전지역') || customName.contains('전국'))
                                        ? 7
                                        : 14;
                                  });
                                }
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('내 위치가 "${nextLoc.addressName}"(으)로 적용되었습니다.')),
                                  );
                                }
                              }
                            },
                            child: const Text('적용'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('1순위 · 전지역 / 시·도 선택', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: LocationService.provinceGroups.map((group) {
                          final isSelected = sheetProvinceCode == group.code ||
                              (group.code == 'ALL' && _selectedProvinceCode == 'ALL');
                          return ChoiceChip(
                            label: Text(group.code == 'ALL' ? group.label : group.shortLabel),
                            selected: isSelected,
                            selectedColor: const Color(0xFF0284C7),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              color: isSelected ? Colors.white : AppColors.textPrimary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                            onSelected: (_) {
                              if (group.code == 'ALL') {
                                Navigator.pop(ctx);
                                _selectProvince(group);
                              } else {
                                setSheetState(() => sheetProvinceCode = group.code);
                              }
                            },
                          );
                        }).toList(),
                      ),
                      if (activeGroup.subRegions.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '2순위 · ${activeGroup.label} 주변 지역',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _selectProvince(activeGroup);
                              },
                              child: Text('${activeGroup.shortLabel} 전체 보기'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: activeGroup.subRegions.map((sub) {
                            final isSelected = currentLoc.addressName == sub.addressName;
                            return ActionChip(
                              avatar: Icon(Icons.place, size: 14, color: isSelected ? Colors.white : AppColors.primary),
                              label: Text(sub.addressName.replaceFirst('${activeGroup.shortLabel} ', '')),
                              backgroundColor: isSelected ? AppColors.primary : Colors.white,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                color: isSelected ? Colors.white : AppColors.textPrimary,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _selectSubRegion(activeGroup.code, sub);
                              },
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.my_location),
                        label: const Text('기기 실제 GPS로 자동 감지 재시도'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 46)),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await ref.read(currentLocationProvider.notifier).refreshLocation();
                          if (mounted) {
                            setState(() {
                              _selectedProvinceCode = 'ALL';
                              _focusedItem = null;
                              _mapInitialZoom = 14;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    });
  }

  Future<void> _showInstantOwnerFinderMatchDialog(
    BuildContext context,
    WidgetRef ref,
    LostFoundItemEntity item,
  ) async {
    final currentUser = ref.read(currentUserProvider);
    final returnCode = '${100000 + (DateTime.now().millisecondsSinceEpoch % 900000)}';
    final isFoundItem = item.type == ItemType.found;
    final secretCtrl = TextEditingController(
      text: isFoundItem
          ? '지도에 뜬 사진을 보니 제가 잃어버린 "${item.title}"이(가) 맞습니다! (${item.locationName} 부근 분실)'
          : '지도에 올라온 "${item.title}" 분실물을 제가 발견하여 안전하게 보관 중입니다!',
    );

    final regionalLockers = StorageLockerData.findNearbyLockers(
      item.latitude,
      item.longitude,
      limit: 3,
      regionHint: item.locationName,
    );

    final result = await _runWithMapPaused<Map<String, dynamic>?>(() {
      StorageLockerEntity? selectedLocker =
          regionalLockers.isNotEmpty ? regionalLockers.first : null;
      return showDialog<Map<String, dynamic>?>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (ctx, setDialogState) {
              return Dialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.handshake_rounded, color: AppColors.primary, size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isFoundItem ? '내 물건 찾음! 습득자 1:1 즉시 매칭' : '분실물 발견! 주인 1:1 즉시 매칭',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                                ),
                                Text(
                                  '올려준 사람(${item.userName}님)과 실시간 안전 매칭을 연결합니다',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            tooltip: '닫기',
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      // 주인 <-> 물건 사진 <-> 습득자 매칭 브릿지 카드
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF3E5F5), Color(0xFFEDE7F6)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                // 나 (주인/발견자)
                                Column(
                                  children: [
                                    const CircleAvatar(
                                      radius: 22,
                                      backgroundColor: AppColors.primary,
                                      child: Icon(Icons.person, color: Colors.white, size: 24),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${currentUser.name} (나)',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      isFoundItem ? '물건 주인' : '발견 제보자',
                                      style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                                // 가운데 지도 사진 아이콘
                                Column(
                                  children: [
                                    ClipOval(
                                      child: SizedBox(
                                        width: 54,
                                        height: 54,
                                        child: AppItemImage(
                                          imageUrl: item.imageUrl,
                                          category: item.category,
                                          width: 54,
                                          height: 54,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.success,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        '⚡ AI 98% 매칭',
                                        style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                // 올려준 사람 (습득자/등록자)
                                Column(
                                  children: [
                                    const CircleAvatar(
                                      radius: 22,
                                      backgroundColor: Color(0xFF15803D),
                                      child: Icon(Icons.verified_user_rounded, color: Colors.white, size: 22),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${item.userName}님',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      isFoundItem ? '물건 올려준 습득자' : '분실 등록 주인',
                                      style: const TextStyle(fontSize: 10, color: Color(0xFF15803D), fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '📦 대상 물품: ${item.title}',
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '📍 보관/발견 위치: ${item.displayCustodyInfo}',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (regionalLockers.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text(
                          '🔐 분실물 수령·보관 추천 지역 보관소 / 물건보관함',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        ...regionalLockers.map((locker) {
                          final distMeters = LocationService.getDistanceBetween(
                            item.latitude,
                            item.longitude,
                            locker.latitude,
                            locker.longitude,
                          );
                          final distText = distMeters < 1000
                              ? '${distMeters.toInt()}m'
                              : '${(distMeters / 1000).toStringAsFixed(1)}km';
                          final isSelected = selectedLocker?.id == locker.id;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: InkWell(
                              onTap: () => setDialogState(() => selectedLocker = locker),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected ? const Color(0xFFE0F2FE) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected ? const Color(0xFF0284C7) : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(locker.iconEmoji, style: const TextStyle(fontSize: 18)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${locker.name} ($distText)',
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                          ),
                                          Text(
                                            '${locker.address} · ${locker.operatingHours}',
                                            style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                      size: 18,
                                      color: isSelected ? const Color(0xFF0284C7) : Colors.black26,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 14),
                      const Text(
                        '✍️ 등록자에게 전달할 본인 확인·매칭 메시지',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: secretCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: '물건 특징이나 수령 희망 시간/장소를 적어주세요',
                          filled: true,
                          fillColor: const Color(0xFFF9FAFB),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('닫기'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                context.push('/item/detail/${item.id}');
                              },
                              child: const Text('상세 보기'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.bolt_rounded, size: 18, color: Colors.white),
                              label: Text(
                                '${item.userName}님과 매칭 확정',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                minimumSize: const Size(0, 46),
                              ),
                              onPressed: () {
                                final lockerSuffix = selectedLocker != null
                                    ? ' [희망 보관소/수령처: ${selectedLocker!.name}]'
                                    : '';
                                final newClaim = ClaimEntity(
                                  id: 'claim-${DateTime.now().millisecondsSinceEpoch}',
                                  itemId: item.id,
                                  itemTitle: item.title,
                                  requesterId: currentUser.id,
                                  requesterName: currentUser.name,
                                  keeperId: item.userId,
                                  reason: '${secretCtrl.text.trim()}$lockerSuffix',
                                  secretFeatureAnswer: '지도 사진 아이콘에서 주인 확인 후 1:1 매칭됨',
                                  status: ClaimStatus.approved,
                                  requestedAt: DateTime.now(),
                                  returnCode: returnCode,
                                );
                                ref.read(claimsProvider.notifier).addClaim(newClaim);
                                ref.read(itemsProvider.notifier).updateItemStatus(item.id, ItemStatus.matching);
                                if (selectedLocker != null) {
                                  ref.read(itemsProvider.notifier).updateItemCustody(
                                        item.id,
                                        CustodyType.lostCenter,
                                        '${selectedLocker!.name} (${selectedLocker!.address})',
                                      );
                                }
                                Navigator.of(ctx).pop(<String, dynamic>{
                                  'claim': newClaim,
                                  'locker': selectedLocker,
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    });

    if (result == null || !mounted) return;
    final confirmedClaim = result['claim'] as ClaimEntity;
    final confirmedLocker = result['locker'] as StorageLockerEntity?;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF15803D),
        content: Text(
          confirmedLocker != null
              ? '🎉 ${item.userName}님과 매칭 완료! 수령 보관소(${confirmedLocker.name})가 지정되었습니다. (보안코드: $returnCode)'
              : '🎉 ${item.userName}님과 1:1 매칭이 완료되었습니다! (반환 보안코드: $returnCode) 안심채팅창을 엽니다.',
        ),
        action: SnackBarAction(
          label: '수령관리',
          textColor: Colors.white,
          onPressed: () => context.go('/claims/status'),
        ),
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    final customSafeZones = regionalLockers
        .map((l) => '${l.iconEmoji} ${l.name} (${l.address})')
        .toList();
    await _runWithMapPaused(() => showSafeChatSheet(
          context,
          partnerName: item.userName,
          itemTitle: item.title,
          customSafeZones: customSafeZones,
          roomId: confirmedClaim.id,
          itemId: item.id,
          claimId: confirmedClaim.id,
        ));
  }

  Future<void> _showPhotoZoomDialog(BuildContext context, LostFoundItemEntity item) async {
    final action = await _runWithMapPaused<String?>(() {
      return showDialog<String?>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        builder: (ctx) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      width: 420,
                      height: 300,
                      child: AppItemImage(
                        imageUrl: item.imageUrl,
                        category: item.category,
                        width: 420,
                        height: 300,
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: item.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.black.withValues(alpha: 0.6),
                        child: IconButton(
                          icon: const Icon(Icons.close, size: 16, color: Colors.white),
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.place, size: 16, color: AppColors.error),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${item.type == ItemType.found ? "발견된 위치" : "잃어버린 위치"}: ${item.locationName}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '현재 보관처: ${item.displayCustodyInfo}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('닫기'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.directions, size: 16),
                              label: const Text('길찾기'),
                              onPressed: () {
                                ExternalMapLauncher.openKakaoDirections(
                                  name: item.locationName.isNotEmpty ? item.locationName : item.title,
                                  lat: item.latitude,
                                  lng: item.longitude,
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.handshake_rounded, size: 16),
                              label: Text('등록자(${item.userName})와 즉시 매칭', maxLines: 1, overflow: TextOverflow.ellipsis),
                              onPressed: () => Navigator.of(ctx).pop('match'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    });

    if (action == 'match' && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (mounted) {
        await _showInstantOwnerFinderMatchDialog(context, ref, item);
      }
    }
  }

  void _showNearbyLockersSheet(
    BuildContext context,
    LocationData refLoc,
    List<StorageLockerEntity> areaLockers,
  ) {
    final nearby = StorageLockerData.findNearbyLockers(
      refLoc.latitude,
      refLoc.longitude,
      limit: 5,
      regionHint: refLoc.addressName,
    );
    _runWithMapPaused(() {
      return showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('🔐', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '주변 분실물 보관소 · 물건보관함',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              '기준 위치: ${refLoc.addressName}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: nearby.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final locker = nearby[idx];
                        final distMeters = LocationService.getDistanceBetween(
                          refLoc.latitude,
                          refLoc.longitude,
                          locker.latitude,
                          locker.longitude,
                        );
                        final distText = distMeters < 1000
                            ? '${distMeters.toInt()}m'
                            : '${(distMeters / 1000).toStringAsFixed(1)}km';
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(locker.iconEmoji, style: const TextStyle(fontSize: 20)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      locker.name,
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE0F2FE),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      distText,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0369A1),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${locker.address} · 🕒 ${locker.operatingHours} · 빈 칸 ${locker.availableSlots}개',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      icon: const Icon(Icons.my_location, size: 15),
                                      label: const Text('지도에서 보기', style: TextStyle(fontSize: 11.5)),
                                      onPressed: () {
                                        Navigator.of(ctx).pop();
                                        ref.read(currentLocationProvider.notifier).setManualLocation(
                                              LocationData(
                                                latitude: locker.latitude,
                                                longitude: locker.longitude,
                                                addressName: locker.name,
                                              ),
                                            );
                                        setState(() {
                                          _focusedItem = null;
                                          _showLockers = true;
                                          _mapInitialZoom = 15;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFFEE500),
                                        foregroundColor: const Color(0xFF3C1E1E),
                                      ),
                                      onPressed: () {
                                        ExternalMapLauncher.openKakaoDirections(
                                          name: locker.name,
                                          lat: locker.latitude,
                                          lng: locker.longitude,
                                        );
                                      },
                                      child: const Text('카카오맵 길찾기', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF15803D),
                                      ),
                                      onPressed: () {
                                        ExternalMapLauncher.openGoogleDirections(
                                          lat: locker.latitude,
                                          lng: locker.longitude,
                                        );
                                      },
                                      child: const Text('구글맵 길찾기', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }
}

/// 웹앱 접속 시 Android 앱에서 오는 수령 요청/채팅을 브라우저 OS 알림으로 즉시 받기 위한 원클릭 허용 배너
class _WebPushOptInBanner extends StatefulWidget {
  const _WebPushOptInBanner();

  @override
  State<_WebPushOptInBanner> createState() => _WebPushOptInBannerState();
}

class _WebPushOptInBannerState extends State<_WebPushOptInBanner> {
  String _permission = 'checking';

  @override
  void initState() {
    super.initState();
    WebNotifier.getPermission().then((perm) {
      if (mounted) {
        setState(() => _permission = perm);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_permission != 'default') {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_rounded, color: Color(0xFFB45309), size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              '앱에서 수령 요청이나 채팅이 오면 웹앱에서도 실시간 알림 팝업으로 받아보세요.',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF78350F)),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB45309),
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            onPressed: () async {
              final nextPerm = await WebNotifier.requestPermission();
              if (!mounted) return;
              setState(() => _permission = nextPerm);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    nextPerm == 'granted'
                        ? '🔔 웹 실시간 알림이 활성화되었습니다!'
                        : '브라우저 알림 권한 상태: $nextPerm',
                  ),
                ),
              );
            },
            child: const Text('알림 켜기', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
