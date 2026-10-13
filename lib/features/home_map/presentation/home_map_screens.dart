import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/feedback_dialog.dart';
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

              // 빠른 바로가기 그리드
              Row(
                children: [
                  Expanded(
                    child: _QuickActionCard(
                      title: '내 주변 지도',
                      subtitle: '반경 3km 내 습득물',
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
                child: Container(
                  width: 80,
                  height: 80,
                  color: AppColors.primaryContainer,
                  child: item.imageUrl != null
                      ? Image.network(
                          item.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: AppColors.primary),
                        )
                      : const Icon(Icons.image, color: AppColors.primary),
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
                    if (item.aiFeature != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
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

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final filteredItems = _selectedFilter == null ? items : items.where((i) => i.type == _selectedFilter).toList();
    final currentLocationAsync = ref.watch(currentLocationProvider);
    final myLocation = currentLocationAsync.value ?? LocationService.defaultLocation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('주변 분실·습득 지도'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.map_outlined, size: 18, color: AppColors.primary),
            label: const Text('지도 API 설정', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
            onPressed: () => _showKakaoMapConfigDialog(context),
          ),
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
                  SnackBar(content: Text('GPS 현재 위치로 갱신되었습니다: ${loc.addressName}')),
                );
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // 실제 카카오 지도 JS SDK 타일 뷰 (인터랙티브 웹 맵)
          Positioned.fill(
            child: KakaoMapView(
              latitude: myLocation.latitude,
              longitude: myLocation.longitude,
              items: filteredItems,
              onMarkerTap: (itemId) {
                final found = items.where((i) => i.id == itemId).firstOrNull;
                if (found != null) {
                  setState(() => _focusedItem = found);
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
                      border: Border.all(color: const Color(0xFF2979FF).withValues(alpha: 0.3)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.near_me, size: 16, color: Color(0xFF2979FF)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                myLocation.addressName,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const Text(
                                '터치하여 내 실제 위치 직접 변경 / 프리셋 선택',
                                style: TextStyle(fontSize: 10, color: Color(0xFF2979FF)),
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
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('전체 물품'),
                        selected: _selectedFilter == null,
                        onSelected: (_) => setState(() => _selectedFilter = null),
                        selectedColor: AppColors.primaryContainer,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('습득물만'),
                        selected: _selectedFilter == ItemType.found,
                        onSelected: (_) => setState(() => _selectedFilter = ItemType.found),
                        selectedColor: const Color(0xFFE8F5E9),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('분실물만'),
                        selected: _selectedFilter == ItemType.lost,
                        onSelected: (_) => setState(() => _selectedFilter = ItemType.lost),
                        selectedColor: const Color(0xFFFFEBEE),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 하단 선택된 마커 미리보기 카드 (현위치로부터 거리 실시간 표시)
          if (_focusedItem != null) ...[
            Positioned(
              bottom: 20,
              left: 16,
              right: 16,
              child: Builder(builder: (context) {
                final distMeters = LocationService.getDistanceBetween(
                  myLocation.latitude,
                  myLocation.longitude,
                  _focusedItem!.latitude,
                  _focusedItem!.longitude,
                );
                final distStr = distMeters < 1000
                    ? '${distMeters.toInt()}m'
                    : '${(distMeters / 1000).toStringAsFixed(1)}km';

                return Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            _focusedItem!.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _focusedItem!.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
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
                            IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: () => setState(() => _focusedItem = null),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _focusedItem!.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: AppButton(
                                text: '상세 정보 보기',
                                height: 44,
                                onPressed: () => context.push('/item/detail/${_focusedItem!.id}'),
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
          ],
        ],
      ),
    );
  }

  void _showLocationSelectSheet(BuildContext context, WidgetRef ref, LocationData currentLoc) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final textCtrl = TextEditingController(text: currentLoc.addressName);
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('내 실제 위치 설정', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              const Text('현재 계신 실제 주소나 동/역 이름을 직접 입력하거나 아래 주요 지역을 선택하세요:', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: textCtrl,
                      decoration: InputDecoration(
                        hintText: '예: 서울시 마포구 연남동, 대전 유성구 등',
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
                    onPressed: () {
                      final customName = textCtrl.text.trim();
                      if (customName.isNotEmpty) {
                        ref.read(currentLocationProvider.notifier).setManualLocation(
                              LocationData(
                                latitude: currentLoc.latitude,
                                longitude: currentLoc.longitude,
                                addressName: customName,
                              ),
                            );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('내 위치가 "$customName"(으)로 적용되었습니다.')),
                        );
                      }
                    },
                    child: const Text('적용'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('빠른 지역 프리셋 선택', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: LocationService.popularPresets.map((preset) {
                  final isSelected = currentLoc.addressName == preset.addressName;
                  return ActionChip(
                    avatar: Icon(Icons.place, size: 14, color: isSelected ? Colors.white : AppColors.primary),
                    label: Text(preset.addressName.split(' ').take(2).join(' ')),
                    backgroundColor: isSelected ? AppColors.primary : Colors.white,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    onPressed: () {
                      ref.read(currentLocationProvider.notifier).setManualLocation(preset);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('내 위치가 "${preset.addressName}"(으)로 즉시 변경되었습니다.')),
                      );
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.my_location),
                label: const Text('기기 실제 GPS로 자동 감지 재시도'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 46)),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await ref.read(currentLocationProvider.notifier).refreshLocation();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showKakaoMapConfigDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.map_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Text('지도 API 연동 관리'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE500).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFEE500)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF3C1E1E), size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '카카오 지도 SDK 연동틀이 준비되었습니다.',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF3C1E1E)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '1. developers.kakao.com 접속\n2. 앱 생성 후 JavaScript 키 복사\n3. 플랫폼 Web 등록 (http://192.168.0.5:5050)\n4. 발급받은 키를 전달해주시면 바로 지도 타일 활성화 완료!',
              style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paintRoad = Paint()
      ..color = Colors.white
      ..strokeWidth = 24
      ..strokeCap = StrokeCap.round;

    final paintSubRoad = Paint()
      ..color = const Color(0xFFD8DEE9)
      ..strokeWidth = 10;

    // 모의 도로망 그리기
    canvas.drawLine(Offset(0, size.height * 0.4), Offset(size.width, size.height * 0.4), paintRoad);
    canvas.drawLine(Offset(size.width * 0.45, 0), Offset(size.width * 0.45, size.height), paintRoad);
    canvas.drawLine(Offset(0, size.height * 0.7), Offset(size.width, size.height * 0.65), paintSubRoad);
    canvas.drawLine(Offset(size.width * 0.75, 0), Offset(size.width * 0.8, size.height), paintSubRoad);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
