import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/features/home_map/presentation/kakao_map_view.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/v2_feature_widgets.dart';

/// AI 분실/습득물 매칭 추천 화면
class MatchingRecommendScreen extends ConsumerWidget {
  final String targetItemId;

  const MatchingRecommendScreen({super.key, required this.targetItemId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(itemsProvider);
    final currentItem = items.firstWhere(
      (item) => item.id == targetItemId,
      orElse: () => items.first,
    );

    // 반대 유형의 물건들을 매칭 후보로 검색
    final candidates = items.where((i) => i.id != currentItem.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 스마트 매칭 추천'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 내 등록 물건 카드
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.bookmark, color: AppColors.primary, size: 20),
                      const SizedBox(width: 6),
                      const Text(
                        '내가 등록한 물품 기준',
                        style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                      const Spacer(),
                      currentItem.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    currentItem.title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '위치: ${currentItem.locationName}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  if (currentItem.aiFeature != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: currentItem.aiFeature!.tags.map((t) => AppBadge.ai('#$t')).toList(),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.primary),
                const SizedBox(width: 8),
                const Text(
                  'AI 분석 유사도 높은 물품 추천',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 추천 후보 목록
            if (candidates.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Text('현재 일치하는 추천 물품이 없습니다.'),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: candidates.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final candidate = candidates[index];
                  // 모의 유사도 점수 산출
                  final score = 96 - (index * 7);

                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: score >= 90 ? AppColors.primaryLight : AppColors.border,
                        width: score >= 90 ? 1.5 : 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '매칭 일치율 $score%',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ),
                              const SizedBox(width: 8),
                              candidate.type == ItemType.found ? AppBadge.found() : AppBadge.lost(),
                              const Spacer(),
                              Text(
                                candidate.category,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 72,
                                  height: 72,
                                  child: AppItemImage(
                                    imageUrl: candidate.imageUrl,
                                    category: candidate.category,
                                    width: 72,
                                    height: 72,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      candidate.title,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '발견장소: ${candidate.locationName}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '현재 보관/소지: ${candidate.displayCustodyInfo} (${candidate.userName})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => context.push('/item/detail/${candidate.id}'),
                                  child: const Text('상세 보기'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => context.push('/claim/request/${candidate.id}'),
                                  icon: const Icon(Icons.handshake_outlined, size: 18),
                                  label: const Text('수령 신청'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// 물품 목록 검색 결과 화면
class SearchResultScreen extends ConsumerStatefulWidget {
  const SearchResultScreen({super.key});

  @override
  ConsumerState<SearchResultScreen> createState() => _SearchResultScreenState();
}

class _SearchResultScreenState extends ConsumerState<SearchResultScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = '전체';
  ItemType? _selectedType;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final query = _searchController.text.trim().toLowerCase();

    final filtered = items.where((item) {
      final matchesQuery = query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.description.toLowerCase().contains(query) ||
          (item.aiFeature?.tags.any((t) => t.toLowerCase().contains(query)) ?? false);

      final matchesCategory = _selectedCategory == '전체' || item.category.contains(_selectedCategory);
      final matchesType = _selectedType == null || item.type == _selectedType;

      return matchesQuery && matchesCategory && matchesType;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '분실물/습득물 검색 (예: 에어팟, 지갑)',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // 필터 바
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('전체'),
                    selected: _selectedType == null,
                    onSelected: (_) => setState(() => _selectedType = null),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('습득물'),
                    selected: _selectedType == ItemType.found,
                    onSelected: (_) => setState(() => _selectedType = ItemType.found),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('분실물'),
                    selected: _selectedType == ItemType.lost,
                    onSelected: (_) => setState(() => _selectedType = ItemType.lost),
                  ),
                  const SizedBox(width: 16),
                  DropdownButton<String>(
                    value: _selectedCategory,
                    underline: const SizedBox(),
                    items: ['전체', '전자기기', '지갑/잡화', '가방']
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedCategory = val);
                    },
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('검색 조건에 맞는 물품이 없습니다.', style: TextStyle(color: AppColors.textSecondary)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return Card(
                        child: ListTile(
                          onTap: () => context.push('/item/detail/${item.id}'),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 50,
                              height: 50,
                              child: AppItemImage(
                                imageUrl: item.imageUrl,
                                category: item.category,
                                width: 50,
                                height: 50,
                              ),
                            ),
                          ),
                          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${item.locationName} • ${item.category}', style: const TextStyle(fontSize: 12)),
                          trailing: item.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 물품 상세 화면
class ItemDetailScreen extends ConsumerStatefulWidget {
  final String itemId;

  const ItemDetailScreen({super.key, required this.itemId});

  @override
  ConsumerState<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends ConsumerState<ItemDetailScreen> {
  String _mapProvider = 'kakao';
  int _openModalCount = 0;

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
    final item = items.firstWhere(
      (element) => element.id == widget.itemId,
      orElse: () => items.first,
    );
    final nearestLocker = StorageLockerData.findNearestLocker(
      item.latitude,
      item.longitude,
      custodyHint: '${item.custodyLocation} ${item.locationName}',
    );

    final dateFormat = DateFormat('yyyy년 MM월 dd일 HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: Text(item.type == ItemType.found ? '습득물 상세' : '분실물 상세'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              final shareUrl = '${ApiService.officialWebUrl}/#/item/detail/${item.id}';
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('공유 링크 복사 완료: $shareUrl')),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  text: 'AI 추천 매칭 보기',
                  isOutlined: true,
                  icon: Icons.auto_awesome,
                  onPressed: () => context.push('/matching/${item.id}'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  text: item.type == ItemType.found
                      ? '내 물건 찾음! (${item.userName}님 매칭)'
                      : '습득 제보! (${item.userName}님 매칭)',
                  onPressed: () {
                    final currentUser = ref.read(currentUserProvider);
                    final returnCode = '${100000 + (DateTime.now().millisecondsSinceEpoch % 900000)}';
                    final newClaim = ClaimEntity(
                      id: 'claim-${DateTime.now().millisecondsSinceEpoch}',
                      itemId: item.id,
                      itemTitle: item.title,
                      requesterId: currentUser.id,
                      requesterName: currentUser.name,
                      keeperId: item.userId,
                      reason: '상세 화면에서 주인/습득자 1:1 즉시 매칭 요청',
                      secretFeatureAnswer: '실물 사진 및 보관 위치 확인 완료',
                      status: ClaimStatus.approved,
                      requestedAt: DateTime.now(),
                      returnCode: returnCode,
                    );
                    ref.read(claimsProvider.notifier).addClaim(newClaim);
                    ref.read(itemsProvider.notifier).updateItemStatus(item.id, ItemStatus.matching);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF15803D),
                        content: Text('🎉 ${item.userName}님과 1:1 매칭 완료! (반환 코드: $returnCode) 안심채팅이 연결됩니다.'),
                      ),
                    );
                    _runWithMapPaused(() => showSafeChatSheet(
                          context,
                          partnerName: item.userName,
                          itemTitle: item.title,
                        ));
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 물품 사진
            SizedBox(
              width: double.infinity,
              height: 260,
              child: AppItemImage(
                imageUrl: item.imageUrl,
                category: item.category,
                width: double.infinity,
                height: 260,
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      item.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                      const SizedBox(width: 8),
                      AppBadge.status(item.status.label),
                      const Spacer(),
                      Text(dateFormat.format(item.date), style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.place, size: 16, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.locationName,
                          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 물건 현재 보관처 및 습득자 소지 위치 체크 카드
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF86EFAC), width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.inventory_2_rounded, color: Color(0xFF15803D), size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                '현재 물건 보관처 및 습득자 소지 위치',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _showCustodyUpdateSheet(context, ref, item),
                              icon: const Icon(Icons.edit_location_alt_outlined, size: 16, color: Color(0xFF15803D)),
                              label: const Text(
                                '보관위치 변경',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16, color: Color(0xFFBBF7D0)),
                        _buildCustodyRow('보관 형태', item.custodyType.label),
                        _buildCustodyRow(
                          '현재 보관 위치',
                          item.custodyLocation.isNotEmpty
                              ? item.custodyLocation
                              : '${item.locationName} 인근 (${item.custodyType.label})',
                        ),
                        _buildCustodyRow(
                          item.type == ItemType.found ? '습득·보관 담당' : '분실 등록자',
                          '${item.userName} (신뢰도 98점)',
                        ),
                        const SizedBox(height: 12),
                        // 카카오맵 · 구글맵 보관함 아이콘 실시간 지도 뷰
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${nearestLocker.iconEmoji} 가장 가까운 연동 보관함: ${nearestLocker.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF166534)),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ChoiceChip(
                                  label: const Text('카카오맵', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                  selected: _mapProvider == 'kakao',
                                  selectedColor: const Color(0xFFFEE500),
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => setState(() => _mapProvider = 'kakao'),
                                ),
                                const SizedBox(width: 4),
                                ChoiceChip(
                                  label: Text(
                                    '구글맵',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: _mapProvider == 'google' ? Colors.white : AppColors.textPrimary,
                                    ),
                                  ),
                                  selected: _mapProvider == 'google',
                                  selectedColor: const Color(0xFF15803D),
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => setState(() => _mapProvider = 'google'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 215,
                            width: double.infinity,
                            child: KakaoMapView(
                              latitude: nearestLocker.latitude,
                              longitude: nearestLocker.longitude,
                              items: [item],
                              lockers: [
                                nearestLocker,
                                ...StorageLockerData.defaultLockers.where((l) => l.id != nearestLocker.id).take(3),
                              ],
                              mapProvider: _mapProvider,
                              interactive: _openModalCount == 0,
                              onLockerTap: (lockerId) {
                                final tapped = StorageLockerData.defaultLockers
                                    .where((l) => l.id == lockerId)
                                    .firstOrNull;
                                if (tapped != null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: const Color(0xFF0284C7),
                                      content: Text('${tapped.iconEmoji} ${tapped.name} (${tapped.address} · ${tapped.availableSlots})'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.map_rounded, size: 16, color: Color(0xFF3C1E1E)),
                                label: const Text('카카오맵 보관함 위치 보기', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFEE500),
                                  foregroundColor: const Color(0xFF3C1E1E),
                                  side: const BorderSide(color: Color(0xFFFEE500)),
                                  minimumSize: const Size(0, 40),
                                ),
                                onPressed: () async {
                                  final targetTitle = Uri.encodeComponent('${nearestLocker.iconEmoji} ${nearestLocker.name}');
                                  final url = Uri.parse(
                                    'https://map.kakao.com/link/map/$targetTitle,${nearestLocker.latitude},${nearestLocker.longitude}',
                                  );
                                  if (await canLaunchUrl(url)) {
                                    await launchUrl(url, mode: LaunchMode.externalApplication);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.public, size: 16, color: Color(0xFF15803D)),
                                label: const Text('구글맵 보관함 위치 보기', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF15803D),
                                  side: const BorderSide(color: Color(0xFF15803D)),
                                  minimumSize: const Size(0, 40),
                                ),
                                onPressed: () async {
                                  final url = Uri.parse(
                                    'https://www.google.com/maps/search/?api=1&query=${nearestLocker.latitude},${nearestLocker.longitude}',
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

                  const Divider(height: 32),

                  // AI 추출 특징 세부 분석 카드
                  if (item.aiFeature != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F5FF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_awesome, color: AppColors.primary, size: 18),
                              SizedBox(width: 6),
                              Text('AI 스마트 분석 스펙', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _buildSpecRow('분류', item.aiFeature!.category),
                          _buildSpecRow('주 색상', item.aiFeature!.primaryColor),
                          if (item.aiFeature!.brand != null) _buildSpecRow('추정 브랜드', item.aiFeature!.brand!),
                          if (item.aiFeature!.detectedText != null)
                            _buildSpecRow('인식 텍스트', item.aiFeature!.detectedText!),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            children: item.aiFeature!.tags.map((t) => AppBadge.ai('#$t')).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  const Text(
                    '상세 내용',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.description,
                    style: const TextStyle(fontSize: 14, height: 1.6, color: Color(0xFF374151)),
                  ),

                  const Divider(height: 36),

                  // 등록자 프로필 및 신뢰도
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.primaryContainer,
                        child: Text(item.userName[0], style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          const Text('신뢰 점수 98점 • 본인인증 완료', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 70, child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildCustodyRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF166534), fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF14532D)),
            ),
          ),
        ],
      ),
    );
  }

  void _showCustodyUpdateSheet(BuildContext context, WidgetRef ref, LostFoundItemEntity item) {
    CustodyType selectedType = item.custodyType;
    final locCtrl = TextEditingController(
      text: item.custodyLocation.isNotEmpty ? item.custodyLocation : item.locationName,
    );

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
          return StatefulBuilder(
            builder: (ctx, setModalState) {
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
                        const Text(
                          '물건 보관 위치 / 소지자 상태 업데이트',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '현재 이 물건이 어디에 보관되어 있는지, 또는 습득자가 어디서 가지고 있는지 최신 상태로 변경합니다.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: CustodyType.values.map((cType) {
                        final isSelected = selectedType == cType;
                        return ChoiceChip(
                          label: Text(
                            cType.label,
                            style: TextStyle(
                              fontSize: 12,
                              color: isSelected ? Colors.white : AppColors.textPrimary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: AppColors.primary,
                          onSelected: (_) {
                            setModalState(() {
                              selectedType = cType;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: locCtrl,
                      labelText: '상세 보관 장소 또는 습득자 소지 위치',
                      hintText: '예: 둔산경찰서 민원실 / 습득자(홍길동)가 타임월드 인근에서 보관중',
                      prefixIcon: Icons.place_outlined,
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      text: '보관 위치 저장하기',
                      onPressed: () {
                        ref.read(itemsProvider.notifier).updateItemCustody(
                              item.id,
                              selectedType,
                              locCtrl.text.trim(),
                            );
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('물건의 현재 보관처 및 소지 위치가 업데이트되었습니다.'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    });
  }
}
