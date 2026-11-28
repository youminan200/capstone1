import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/feedback_dialog.dart';
import 'package:findy_app/shared/widgets/v2_feature_widgets.dart';
import 'package:findy_app/features/home_map/presentation/kakao_map_view.dart';

/// 메인 바텀 네비게이션 래퍼 쉘
class MainNavigationShell extends StatefulWidget {
  final Widget child;
  const MainNavigationShell({super.key, required this.child});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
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
    final items = ref.watch(itemsProvider);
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
        onRefresh: () async => await Future.delayed(const Duration(milliseconds: 500)),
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
                        Text(
                          '안녕하세요, ${user.name}님!',
                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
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

              // 내 실시간 자동 감지 위치 카드
              Consumer(
                builder: (context, ref, _) {
                  final locAsync = ref.watch(currentLocationProvider);
                  final currentLoc = locAsync.value ?? LocationService.defaultLocation;
                  return InkWell(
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
                          const Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.textHint),
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // 빠른 바로가기 그리드 (4대 기능 + v2.0 통합)
              Row(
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
                      subtitle: '유사도 95% 이상 발견',
                      icon: Icons.auto_fix_high,
                      color: const Color(0xFF9C27B0),
                      onTap: () => context.push('/matching/item-dj-2'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionCard(
                      title: '경찰청 LOST112 연동',
                      subtitle: '전국 경찰서·지하철 유실물',
                      icon: Icons.local_police_outlined,
                      color: const Color(0xFF0284C7),
                      onTap: () => showLost112SyncSheet(context, ref),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickActionCard(
                      title: '스마트 QR태그·리워드',
                      subtitle: '분실방지 스티커 & 포인트',
                      icon: Icons.qr_code_2_rounded,
                      color: const Color(0xFF15803D),
                      onTap: () => context.go('/profile/edit'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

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

              // 리스트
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
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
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
                      children: [
                        item.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                        const SizedBox(width: 6),
                        AppBadge.status(item.status.label),
                        const Spacer(),
                        Text(
                          dateFormat.format(item.date),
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
  bool _isPreviewCardDismissed = false;
  int _openModalCount = 0;
  bool _showLockers = true;
  String _mapProvider = 'kakao'; // 'kakao' | 'google'
  final TextEditingController _regionSearchCtrl = TextEditingController();
  bool _isSearchingRegion = false;
  int _mapInitialZoom = 14;
  String _selectedProvinceCode = 'ALL';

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
      _isPreviewCardDismissed = false;
      _mapInitialZoom = group.code == 'ALL' ? 7 : 13;
    });
  }

  void _selectSubRegion(String provinceCode, LocationData loc) {
    ref.read(currentLocationProvider.notifier).setManualLocation(loc);
    setState(() {
      _selectedProvinceCode = provinceCode;
      _focusedItem = null;
      _isPreviewCardDismissed = false;
      _mapInitialZoom = 14;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0284C7),
        content: Text('📍 ${loc.addressName} GPS로 이동했습니다. 주변 분실물·보관함을 확인하세요.'),
      ),
    );
  }

  Future<void> _handleRegionSearch() async {
    final query = _regionSearchCtrl.text.trim();
    if (query.isEmpty || _isSearchingRegion) return;
    if (query.contains('전지역') || query.contains('전국') || query.contains('대한민국')) {
      _selectProvince(LocationService.provinceGroups.first);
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
        _isPreviewCardDismissed = false;
        _mapInitialZoom = 14;
      });
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0284C7),
          content: Text('📍 ${result.addressName} GPS로 이동했습니다. 지도를 확대하면 주변 분실물·보관함이 표시됩니다.'),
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
    final items = ref.watch(itemsProvider);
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

    // 방금 등록한 물건이 있으면 그 물건을 최우선으로 포커싱하고, 없으면 선택된 물건 또는 가장 가까운 분실물 표시
    final activeItem = _focusedItem ??
        newlyRegisteredItem ??
        sortedFilteredItems.where((i) => i.type == ItemType.lost).firstOrNull ??
        sortedFilteredItems.firstOrNull;

    final mapCenterLat = _focusedItem?.latitude ?? newlyRegisteredItem?.latitude ?? myLocation.latitude;
    final mapCenterLng = _focusedItem?.longitude ?? newlyRegisteredItem?.longitude ?? myLocation.longitude;
    final areaLockers = StorageLockerData.getLockersForArea(
      mapCenterLat,
      mapCenterLng,
      regionName: myLocation.addressName,
    );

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
            onPressed: () async {
              final targetLat = _focusedItem?.latitude ?? myLocation.latitude;
              final targetLng = _focusedItem?.longitude ?? myLocation.longitude;
              final targetTitle = Uri.encodeComponent(_focusedItem?.title ?? myLocation.addressName);
              final url = Uri.parse('https://map.kakao.com/link/map/$targetTitle,$targetLat,$targetLng');
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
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
      body: Stack(
        children: [
              // 실제 Google/Kakao Maps 타일 뷰 (인터랙티브 웹/모바일 맵)
              Positioned.fill(
                child: KakaoMapView(
                  latitude: mapCenterLat,
                  longitude: mapCenterLng,
                  items: sortedFilteredItems,
                  lockers: _showLockers ? areaLockers : const [],
                  mapProvider: _mapProvider,
                  initialZoom: _mapInitialZoom,
                  interactive: _openModalCount == 0,
                  onMarkerTap: (itemId) {
                    if (_openModalCount > 0) return;
                    final found = items.where((i) => i.id == itemId).firstOrNull;
                    if (found != null) {
                      setState(() {
                        _focusedItem = found;
                        _isPreviewCardDismissed = false;
                      });
                      _showInstantOwnerFinderMatchDialog(context, ref, found);
                    }
                  },
                  onLockerTap: (lockerId) {
                    if (_openModalCount > 0) return;
                    final locker = areaLockers.where((l) => l.id == lockerId).firstOrNull;
                    if (locker != null) {
                      _showLockerDetailDialog(context, locker);
                    }
                  },
                ),
              ),

          // 상단 현위치 안내 바 & 필터 칩바
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 현재 인식된 GPS 위치 정보 바 (터치 시 내 실제 위치 직접 변경 가능)
                InkWell(
                  onTap: () => _showLocationSelectSheet(context, ref, myLocation),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF4285F4).withValues(alpha: 0.4)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.near_me, size: 16, color: Color(0xFF4285F4)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '카카오맵 현위치: ${myLocation.addressName}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const Text(
                                '터치하여 위치 변경 / 지도 위 분실물·습득물 마커를 눌러 보관 위치 확인',
                                style: TextStyle(fontSize: 10, color: AppColors.primary),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down, size: 18, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // 1순위 시·도 / 2순위 지역·역·동네 검색 바 (해당 지역 GPS 스냅)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBAE6FD)),
                    boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 2))],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search, size: 18, color: Color(0xFF0284C7)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _regionSearchCtrl,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _handleRegionSearch(),
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 6),
                            border: InputBorder.none,
                            hintText: '1순위 시·도 / 2순위 지역 검색 (예: 전지역, 전북, 안동, 영주, 원주, 제천, 구미)',
                            hintStyle: TextStyle(fontSize: 12, color: Colors.black45),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _isSearchingRegion ? null : _handleRegionSearch,
                        child: _isSearchingRegion
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('검색', style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 4),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          ref.read(currentLocationProvider.notifier).refreshLocation();
                          setState(() {
                            _selectedProvinceCode = 'ALL';
                            _focusedItem = null;
                            _mapInitialZoom = 14;
                          });
                        },
                        child: const Text('📍 내 GPS', style: TextStyle(fontSize: 11)),
                      ),
                      const SizedBox(width: 4),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _selectProvince(LocationService.provinceGroups.first),
                        child: const Text('🇰🇷 전지역', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                // 1순위: 전지역 및 17개 시·도 선택 바
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: LocationService.provinceGroups.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      if (idx == 0) {
                        return Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            '1순위',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        );
                      }
                      final group = LocationService.provinceGroups[idx - 1];
                      final isSelected = _selectedProvinceCode == group.code;
                      return ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(
                          group.code == 'ALL' ? group.label : group.shortLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: const Color(0xFF0284C7),
                        backgroundColor: Colors.white.withValues(alpha: 0.95),
                        onSelected: (_) => _selectProvince(group),
                      );
                    },
                  ),
                ),
                // 2순위: 선택된 시·도의 주변 지역(시·군·구/주요 역) 바
                if (_selectedProvinceCode != 'ALL') ...[
                  const SizedBox(height: 6),
                  Builder(builder: (context) {
                    final activeGroup = LocationService.getProvinceGroup(_selectedProvinceCode);
                    final subs = activeGroup.subRegions;
                    return SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: subs.length + 1,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, idx) {
                          if (idx == 0) {
                            return Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '2순위 ${activeGroup.shortLabel}',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            );
                          }
                          final sub = subs[idx - 1];
                          final parts = sub.addressName.split(' ');
                          final shortCity = parts.length >= 2 ? parts[1] : sub.addressName;
                          final isSelected = myLocation.addressName == sub.addressName;
                          return ActionChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: isSelected
                                ? AppColors.primary
                                : Colors.white.withValues(alpha: 0.95),
                            avatar: Icon(
                              Icons.place,
                              size: 13,
                              color: isSelected ? Colors.white : const Color(0xFF0284C7),
                            ),
                            label: Text(
                              shortCity,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                color: isSelected ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                            onPressed: () => _selectSubRegion(activeGroup.code, sub),
                          );
                        },
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('전체 (${items.length})'),
                        selected: _selectedFilter == null,
                        onSelected: (_) => setState(() => _selectedFilter = null),
                        selectedColor: AppColors.primaryContainer,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text('습득·보관중 (${items.where((i) => i.type == ItemType.found).length})'),
                        selected: _selectedFilter == ItemType.found,
                        onSelected: (_) => setState(() => _selectedFilter = ItemType.found),
                        selectedColor: const Color(0xFFE8F5E9),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text('분실물 (${items.where((i) => i.type == ItemType.lost).length})'),
                        selected: _selectedFilter == ItemType.lost,
                        onSelected: (_) => setState(() => _selectedFilter = ItemType.lost),
                        selectedColor: const Color(0xFFFFEBEE),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text('🔐 보관함 (${areaLockers.length})'),
                        selected: _showLockers,
                        onSelected: (val) => setState(() => _showLockers = val),
                        selectedColor: const Color(0xFFE0F2FE),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(Icons.lock_outline, size: 16, color: Color(0xFF0284C7)),
                        label: const Text('주변 보관소 찾기'),
                        backgroundColor: Colors.white,
                        onPressed: () => _showNearbyLockersSheet(context, myLocation, areaLockers),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        backgroundColor: _mapProvider == 'kakao' ? const Color(0xFFFEE500) : const Color(0xFFDCFCE7),
                        label: Text(
                          _mapProvider == 'kakao' ? '🗺️ 카카오맵 모드' : '🌐 구글맵 모드',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: _mapProvider == 'kakao' ? const Color(0xFF3C1E1E) : const Color(0xFF15803D),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _mapProvider = _mapProvider == 'kakao' ? 'google' : 'kakao';
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // 지도 위에서 바로 선택할 수 있는 주변 물품 가로 리스트
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sortedFilteredItems.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      final it = sortedFilteredItems[idx];
                      final isSelected = activeItem?.id == it.id;
                      return ActionChip(
                        backgroundColor: isSelected
                            ? AppColors.primary
                            : Colors.white.withValues(alpha: 0.95),
                        avatar: Icon(
                          it.type == ItemType.found ? Icons.inventory_2 : Icons.help_outline,
                          size: 14,
                          color: isSelected
                              ? Colors.white
                              : (it.type == ItemType.found ? const Color(0xFF0F9D58) : const Color(0xFFDB4437)),
                        ),
                        label: Text(
                          '${it.type == ItemType.lost ? "[분실]" : "[습득]"} ${it.title}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _focusedItem = it;
                            _isPreviewCardDismissed = false;
                            _mapInitialZoom = 15;
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // 하단 선택된 마커 미리보기 카드 (잊어버린 물건/발견된 물건 사진 + 현위치로부터 거리 + 어디서 발견/보관중인지 상시 표시)
          if (activeItem != null && !_isPreviewCardDismissed) ...[
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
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
                final currentIdx = sortedFilteredItems.indexWhere((i) => i.id == activeItem.id);

                return Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 발견/분실 물건 현장 실물 사진 썸네일 (터치 시 크게 보기)
                            GestureDetector(
                              onTap: () => _showPhotoZoomDialog(context, activeItem),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: SizedBox(
                                      width: 86,
                                      height: 86,
                                      child: AppItemImage(
                                        imageUrl: activeItem.imageUrl,
                                        category: activeItem.category,
                                        width: 86,
                                        height: 86,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 4,
                                    right: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.zoom_in, size: 11, color: Colors.white),
                                          SizedBox(width: 2),
                                          Text('사진확대', style: TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      activeItem.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEDE7F6),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          '내 위치서 $distStr',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                        ),
                                      ),
                                      const Spacer(),
                                      if (filteredItems.length > 1)
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          icon: const Icon(Icons.skip_next_rounded, size: 16, color: AppColors.primary),
                                          label: Text(
                                            '다음 물건 (${currentIdx + 1}/${filteredItems.length})',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                          ),
                                          onPressed: () {
                                            final nextIdx = (currentIdx + 1) % filteredItems.length;
                                            setState(() => _focusedItem = filteredItems[nextIdx]);
                                          },
                                        ),
                                      IconButton(
                                        icon: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
                                        tooltip: '카드 닫기',
                                        padding: const EdgeInsets.all(2),
                                        constraints: const BoxConstraints(),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => setState(() => _isPreviewCardDismissed = true),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    activeItem.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.place, size: 14, color: AppColors.error),
                                      const SizedBox(width: 3),
                                      Expanded(
                                        child: Text(
                                          '${activeItem.type == ItemType.found ? "발견 장소" : "분실 장소"}: ${activeItem.locationName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    activeItem.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.verified_user_outlined, size: 15, color: Color(0xFF15803D)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '현재 보관/소지 현황: ${activeItem.custodyType.label} (${activeItem.userName})',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '📍 현재 보관처: ${activeItem.custodyLocation.isNotEmpty ? activeItem.custodyLocation : activeItem.locationName}',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF166534)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.photo_camera_back_outlined, size: 15),
                                label: const Text('사진확대', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 42),
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                ),
                                onPressed: () => _showPhotoZoomDialog(context, activeItem),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.verified_rounded, size: 17, color: Colors.white),
                                label: Text(
                                  activeItem.type == ItemType.found
                                      ? '내 물건 찾음! 등록자(${activeItem.userName})와 즉시 매칭'
                                      : '이 물건 발견! 주인(${activeItem.userName})과 즉시 매칭',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  minimumSize: const Size(0, 42),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: () => _showInstantOwnerFinderMatchDialog(context, ref, activeItem),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ] else if (_isPreviewCardDismissed && filteredItems.isNotEmpty) ...[
            Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Center(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.layers_rounded, size: 17, color: Colors.white),
                  label: Text(
                    '물품 카드 다시 보기 (${filteredItems.length})',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 6,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: () => setState(() => _isPreviewCardDismissed = false),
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
                          onPressed: () async {
                            final title = Uri.encodeComponent('${locker.iconEmoji} ${locker.name}');
                            final url = Uri.parse('https://map.kakao.com/link/map/$title,${locker.latitude},${locker.longitude}');
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.public, size: 16, color: Color(0xFF15803D)),
                          label: const Text(
                            '구글맵 보기',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF15803D)),
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () async {
                            final url = Uri.parse(
                              'https://www.google.com/maps/search/?api=1&query=${locker.latitude},${locker.longitude}',
                            );
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                            }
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

  void _showInstantOwnerFinderMatchDialog(BuildContext context, WidgetRef ref, LostFoundItemEntity item) {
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

    _runWithMapPaused(() {
      StorageLockerEntity? selectedLocker =
          regionalLockers.isNotEmpty ? regionalLockers.first : null;
      return showDialog<void>(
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
                                Navigator.of(ctx).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: const Color(0xFF15803D),
                                    content: Text(
                                      selectedLocker != null
                                          ? '🎉 ${item.userName}님과 매칭 완료! 수령 보관소(${selectedLocker!.name})가 지정되었습니다. (보안코드: $returnCode)'
                                          : '🎉 ${item.userName}님과 1:1 매칭이 완료되었습니다! (반환 보안코드: $returnCode) 안심채팅창을 엽니다.',
                                    ),
                                  ),
                                );
                                final customSafeZones = regionalLockers
                                    .map((l) => '${l.iconEmoji} ${l.name} (${l.address})')
                                    .toList();
                                _runWithMapPaused(() => showSafeChatSheet(
                                      context,
                                      partnerName: item.userName,
                                      itemTitle: item.title,
                                      customSafeZones: customSafeZones,
                                      roomId: newClaim.id,
                                      itemId: item.id,
                                      claimId: newClaim.id,
                                    ));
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
  }

  void _showPhotoZoomDialog(BuildContext context, LostFoundItemEntity item) {
    _runWithMapPaused(() {
      return showDialog<void>(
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
                              onPressed: () async {
                                final targetTitle = Uri.encodeComponent(item.title);
                                final url = Uri.parse(
                                  'https://map.kakao.com/link/to/$targetTitle,${item.latitude},${item.longitude}',
                                );
                                if (await canLaunchUrl(url)) {
                                  await launchUrl(url, mode: LaunchMode.externalApplication);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.handshake_rounded, size: 16),
                              label: Text('등록자(${item.userName})와 즉시 매칭', maxLines: 1, overflow: TextOverflow.ellipsis),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                _showInstantOwnerFinderMatchDialog(context, ref, item);
                              },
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
                                      onPressed: () async {
                                        final encodedName = Uri.encodeComponent(locker.name);
                                        final url = Uri.parse(
                                          'https://map.kakao.com/link/map/$encodedName,${locker.latitude},${locker.longitude}',
                                        );
                                        if (await canLaunchUrl(url)) {
                                          await launchUrl(url, mode: LaunchMode.externalApplication);
                                        }
                                      },
                                      child: const Text('카카오맵', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF15803D),
                                      ),
                                      onPressed: () async {
                                        final url = Uri.parse(
                                          'https://www.google.com/maps/search/?api=1&query=${locker.latitude},${locker.longitude}',
                                        );
                                        if (await canLaunchUrl(url)) {
                                          await launchUrl(url, mode: LaunchMode.externalApplication);
                                        }
                                      },
                                      child: const Text('구글맵', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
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
