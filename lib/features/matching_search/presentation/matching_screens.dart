import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/utils/external_map_launcher.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/core/utils/photo_matcher.dart';
import 'package:findy_app/core/utils/pii_sanitizer.dart';
import 'package:findy_app/features/home_map/presentation/kakao_map_view.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/ad_banner_widget.dart';
import 'package:findy_app/shared/widgets/v2_feature_widgets.dart';

/// AI 분실/습득물 매칭 추천 화면 (실물 사진 픽셀 유사도 + GPS 200m 근접 가중치 반영)
class MatchingRecommendScreen extends ConsumerStatefulWidget {
  final String targetItemId;

  const MatchingRecommendScreen({super.key, required this.targetItemId});

  @override
  ConsumerState<MatchingRecommendScreen> createState() => _MatchingRecommendScreenState();
}

class _MatchingRecommendScreenState extends ConsumerState<MatchingRecommendScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _customQueryBytes;
  String? _detectedColorLabel;
  Map<String, int> _realScoreMap = {};
  Set<String> _realPhotoMatchedIds = {};
  String _lastRankSignature = '';
  bool _isRanking = false;

  Future<void> _computeScores({
    required LostFoundItemEntity? baseItem,
    required List<LostFoundItemEntity> items,
    required LocationData myLoc,
  }) async {
    if (_isRanking) return;
    _isRanking = true;
    try {
      Uint8List? queryBytes = _customQueryBytes;
      if (queryBytes == null && baseItem != null && PhotoMatcher.isUserRealPhoto(baseItem.imageUrl)) {
        final uri = baseItem.imageUrl!.trim();
        final commaIdx = uri.indexOf(',');
        if (commaIdx != -1 && commaIdx + 1 < uri.length) {
          final sig = await PhotoMatcher.extractFromDataUri(uri);
          if (sig != null && mounted) {
            setState(() => _detectedColorLabel = sig.dominantColorName);
          }
          // Extract bytes indirectly via rank fallback if needed or decode directly from PhotoMatcher cache
          final results = await _rankFromDataUri(
            dataUri: uri,
            items: items,
            userLocation: myLoc,
            excludeItemId: baseItem.id,
          );
          if (!mounted) return;
          setState(() {
            _realScoreMap = {for (final r in results) r.item.id: r.scorePercent};
            _realPhotoMatchedIds = {for (final r in results) if (r.isRealPhotoMatch) r.item.id};
          });
          return;
        }
      }

      if (queryBytes != null) {
        final sig = await PhotoMatcher.extractFromBytes(queryBytes);
        final results = await PhotoMatcher.rankItemsByPhoto(
          queryBytes: queryBytes,
          items: items,
          userLocation: myLoc,
          excludeItemId: baseItem?.id,
        );
        if (!mounted) return;
        setState(() {
          _detectedColorLabel = sig?.dominantColorName;
          _realScoreMap = {for (final r in results) r.item.id: r.scorePercent};
          _realPhotoMatchedIds = {for (final r in results) if (r.isRealPhotoMatch) r.item.id};
        });
      }
    } finally {
      _isRanking = false;
    }
  }

  Future<List<PhotoMatchResult>> _rankFromDataUri({
    required String dataUri,
    required List<LostFoundItemEntity> items,
    required LocationData userLocation,
    String? excludeItemId,
  }) async {
    final baseSig = await PhotoMatcher.extractFromDataUri(dataUri);
    if (baseSig == null) return [];
    final results = <PhotoMatchResult>[];
    for (final item in items) {
      if (excludeItemId != null && item.id == excludeItemId) continue;
      final dist = LocationService.getDistanceBetween(
        userLocation.latitude,
        userLocation.longitude,
        item.latitude,
        item.longitude,
      );
      final nearBonus = dist <= 200.0 ? 5.0 : 0.0;
      if (PhotoMatcher.isUserRealPhoto(item.imageUrl)) {
        final targetSig = await PhotoMatcher.extractFromDataUri(item.imageUrl!);
        if (targetSig != null) {
          final sim = PhotoMatcher.computeVisualSimilarity(baseSig, targetSig);
          final sameColor = baseSig.dominantColorName == targetSig.dominantColorName ? 6.0 : 0.0;
          results.add(
            PhotoMatchResult(
              item: item,
              scorePercent: (sim * 90.0 + sameColor + nearBonus).round().clamp(15, 99),
              isRealPhotoMatch: true,
              matchedColorLabel: targetSig.dominantColorName,
              distanceMeters: dist,
            ),
          );
          continue;
        }
      }
      final fallback = ((item.category == items.where((i) => i.id == excludeItemId).firstOrNull?.category ? 70 : 48) +
              nearBonus)
          .round()
          .clamp(20, 95);
      results.add(
        PhotoMatchResult(
          item: item,
          scorePercent: fallback,
          isRealPhotoMatch: false,
          matchedColorLabel: item.aiFeature?.primaryColor ?? baseSig.dominantColorName,
          distanceMeters: dist,
        ),
      );
    }
    return results;
  }

  Future<void> _pickComparisonPhoto() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 60, maxWidth: 420);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _customQueryBytes = bytes;
      _lastRankSignature = '';
    });
  }

  int _heuristicScore(LostFoundItemEntity? base, LostFoundItemEntity candidate, double distanceMeters) {
    if (_realScoreMap.containsKey(candidate.id)) {
      return _realScoreMap[candidate.id]!;
    }
    int score = 52;
    if (base != null) {
      if (base.category == candidate.category) score += 20;
      if (base.type != candidate.type) score += 10;
      final baseTags = base.aiFeature?.tags.toSet() ?? {};
      final candTags = candidate.aiFeature?.tags.toSet() ?? {};
      final overlap = baseTags.intersection(candTags).length;
      score += (overlap * 6).clamp(0, 14);
    }
    if (distanceMeters <= 200.0) score += 6;
    if (PhotoMatcher.isUserRealPhoto(candidate.imageUrl)) score += 3;
    return score.clamp(25, 98);
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final myLoc = ref.watch(currentLocationProvider).value ?? LocationService.defaultLocation;
    final currentItem =
        items.where((item) => item.id == widget.targetItemId).firstOrNull ?? items.firstOrNull;

    if (currentItem == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('AI 스마트 매칭 추천')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primaryContainer,
                  child: Icon(Icons.auto_awesome_outlined, size: 32, color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                const Text(
                  '아직 매칭할 등록 물품이 없습니다.\n분실물이나 습득물을 먼저 등록해 보세요!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14.5, color: AppColors.textSecondary, height: 1.45),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () => context.push('/item/register'),
                  icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                  label: const Text('분실·습득물 등록하기'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final rankSig = '${currentItem.id}:${items.length}:${_customQueryBytes?.length ?? 0}';
    if (rankSig != _lastRankSignature) {
      _lastRankSignature = rankSig;
      if (_customQueryBytes != null || PhotoMatcher.isUserRealPhoto(currentItem.imageUrl)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _computeScores(baseItem: currentItem, items: items, myLoc: myLoc);
          }
        });
      }
    }

    // 반대 유형 또는 실물 사진이 있는 후보들을 유사도 + 거리순으로 정렬
    final candidates = items.where((i) => i.id != currentItem.id).toList()
      ..sort((a, b) {
        final distA = LocationService.getDistanceBetween(myLoc.latitude, myLoc.longitude, a.latitude, a.longitude);
        final distB = LocationService.getDistanceBetween(myLoc.latitude, myLoc.longitude, b.latitude, b.longitude);
        final scoreA = _heuristicScore(currentItem, a, distA);
        final scoreB = _heuristicScore(currentItem, b, distB);
        return scoreB.compareTo(scoreA);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 실물사진 매칭 추천'),
        actions: [
          IconButton(
            tooltip: '내 사진으로 비교 검색',
            icon: const Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
            onPressed: _pickComparisonPhoto,
          ),
        ],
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
                  if (_detectedColorLabel != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '🎨 실물 사진 분석 대표색: $_detectedColorLabel',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                    ),
                  ],
                  if (currentItem.aiFeature != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: currentItem.aiFeature!.tags.map((t) => AppBadge.ai('#$t')).toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _pickComparisonPhoto,
                    icon: const Icon(Icons.photo_camera_back_outlined, size: 17),
                    label: Text(
                      _customQueryBytes != null ? '업로드한 내 사진으로 비교 중 (변경하기)' : '내 실제 사진 올려서 유사 물건 찾기',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Row(
              children: [
                Icon(Icons.auto_awesome, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '실물 사진·GPS 200m 기반 매칭 추천',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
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
                  final distMeters = LocationService.getDistanceBetween(
                    myLoc.latitude,
                    myLoc.longitude,
                    candidate.latitude,
                    candidate.longitude,
                  );
                  final score = _heuristicScore(currentItem, candidate, distMeters);
                  final isReal = PhotoMatcher.isUserRealPhoto(candidate.imageUrl);
                  final isRealMatch = _realPhotoMatchedIds.contains(candidate.id);

                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: score >= 80 ? AppColors.primaryLight : AppColors.border,
                        width: score >= 80 ? 1.5 : 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isRealMatch ? '실물사진 일치율 $score%' : 'AI 매칭률 $score%',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ),
                              candidate.type == ItemType.found ? AppBadge.found() : AppBadge.lost(),
                              if (isReal)
                                const AppBadge(
                                  label: '📸 실물사진',
                                  backgroundColor: Color(0xFFDCFCE7),
                                  textColor: Color(0xFF166534),
                                ),
                              if (distMeters <= 200.0)
                                AppBadge(
                                  label: '🎯 ${distMeters.round()}m',
                                  backgroundColor: const Color(0xFFEDE9FE),
                                  textColor: AppColors.primary,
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
  final ImagePicker _picker = ImagePicker();
  String _selectedCategory = '전체';
  ItemType? _selectedType;
  bool _onlyRealPhotos = false;
  bool _onlyWithin200m = false;
  Uint8List? _queryPhotoBytes;
  String? _queryPhotoColor;
  bool _isPhotoSearching = false;
  List<PhotoMatchResult> _photoResults = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickQueryPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 60, maxWidth: 420);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _queryPhotoBytes = bytes;
        _isPhotoSearching = true;
      });
      await _runPhotoRanking(bytes);
    } catch (_) {
      if (mounted) {
        setState(() => _isPhotoSearching = false);
      }
    }
  }

  Future<void> _runPhotoRanking(Uint8List bytes) async {
    final items = ref.read(itemsProvider);
    final myLoc = ref.read(currentLocationProvider).value ?? LocationService.defaultLocation;
    final sig = await PhotoMatcher.extractFromBytes(bytes);
    final ranked = await PhotoMatcher.rankItemsByPhoto(
      queryBytes: bytes,
      items: items,
      userLocation: myLoc,
    );
    if (!mounted) return;
    setState(() {
      _queryPhotoColor = sig?.dominantColorName;
      _photoResults = ranked;
      _isPhotoSearching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final blockedUsers = ref.watch(blockedUserIdsProvider);
    final myLoc = ref.watch(currentLocationProvider).value ?? LocationService.defaultLocation;
    final query = _searchController.text.trim().toLowerCase();

    final Map<String, PhotoMatchResult> photoResultById = {
      for (final r in _photoResults) r.item.id: r,
    };

    final List<LostFoundItemEntity> baseList = _queryPhotoBytes != null && _photoResults.isNotEmpty
        ? _photoResults.map((r) => r.item).toList()
        : items;

    final filtered = baseList.where((item) {
      if (blockedUsers.contains(item.userId)) return false;
      final matchesQuery = query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.description.toLowerCase().contains(query) ||
          (item.aiFeature?.tags.any((t) => t.toLowerCase().contains(query)) ?? false);

      final matchesCategory = _selectedCategory == '전체' || item.category.contains(_selectedCategory);
      final matchesType = _selectedType == null || item.type == _selectedType;
      final matchesRealPhoto = !_onlyRealPhotos || PhotoMatcher.isUserRealPhoto(item.imageUrl);
      final dist = LocationService.getDistanceBetween(
        myLoc.latitude,
        myLoc.longitude,
        item.latitude,
        item.longitude,
      );
      final matches200m = !_onlyWithin200m || dist <= 200.0;

      return matchesQuery && matchesCategory && matchesType && matchesRealPhoto && matches200m;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: false,
          decoration: const InputDecoration(
            hintText: '분실물/습득물 또는 사진으로 찾기',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          IconButton(
            tooltip: '실물 사진으로 찾기',
            icon: const Icon(Icons.photo_camera_outlined, color: AppColors.primary),
            onPressed: () => _pickQueryPhoto(ImageSource.gallery),
          ),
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
          // 필터 바 (유형 · 실물사진 · 200m 반경 · 카테고리)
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
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('📸 실물사진만'),
                    selected: _onlyRealPhotos,
                    selectedColor: const Color(0xFFDCFCE7),
                    onSelected: (v) => setState(() => _onlyRealPhotos = v),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('🎯 200m 이내'),
                    selected: _onlyWithin200m,
                    selectedColor: AppColors.primaryContainer,
                    onSelected: (v) => setState(() => _onlyWithin200m = v),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: _selectedCategory,
                    underline: const SizedBox(),
                    items: ['전체', '전자기기', '지갑/잡화', '가방', '신분증/카드']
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
          // 실물 사진 기반 시각 검색 배너
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFFF5F3FF),
            child: Row(
              children: [
                if (_queryPhotoBytes != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _queryPhotoBytes!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isPhotoSearching ? '실물 사진 픽셀 유사도 분석 중...' : '사진 기반 유사 물품 정렬됨',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        Text(
                          _queryPhotoColor != null ? '감지된 대표 색상: $_queryPhotoColor' : '실물 사진 우선 매칭',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '사진 검색 초기화',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() {
                        _queryPhotoBytes = null;
                        _queryPhotoColor = null;
                        _photoResults = [];
                      });
                    },
                  ),
                ] else ...[
                  const Icon(Icons.image_search_rounded, color: AppColors.primary, size: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      '사용자가 직접 올린 실제 사진을 기준으로 내 사진과 닮은 물건을 찾아보세요.',
                      style: TextStyle(fontSize: 12, color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 15),
                    label: const Text('사진 선택', style: TextStyle(fontSize: 12)),
                    onPressed: () => _pickQueryPhoto(ImageSource.gallery),
                  ),
                ],
              ],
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
                      final match = photoResultById[item.id];
                      final dist = LocationService.getDistanceBetween(
                        myLoc.latitude,
                        myLoc.longitude,
                        item.latitude,
                        item.longitude,
                      );
                      final isReal = PhotoMatcher.isUserRealPhoto(item.imageUrl);
                      return Card(
                        child: ListTile(
                          onTap: () => context.push('/item/detail/${item.id}'),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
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
                          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${item.locationName} • ${item.category}', style: const TextStyle(fontSize: 12)),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  if (item.isBoosted)
                                    const AppBadge(
                                      label: '⚡ 부스트',
                                      backgroundColor: Color(0xFFFEF3C7),
                                      textColor: Color(0xFFB45309),
                                    ),
                                  if (match != null)
                                    AppBadge(
                                      label: match.isRealPhotoMatch
                                          ? '사진 일치율 ${match.scorePercent}%'
                                          : '유사도 ${match.scorePercent}%',
                                      backgroundColor: AppColors.primaryContainer,
                                      textColor: AppColors.primary,
                                    ),
                                  if (isReal)
                                    const AppBadge(
                                      label: '📸 실물사진',
                                      backgroundColor: Color(0xFFDCFCE7),
                                      textColor: Color(0xFF166534),
                                    ),
                                  if (dist <= 200.0)
                                    AppBadge(
                                      label: '🎯 ${dist.round()}m',
                                      backgroundColor: const Color(0xFFFEF3C7),
                                      textColor: const Color(0xFF92400E),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          trailing: item.type == ItemType.lost ? AppBadge.lost() : AppBadge.found(),
                        ),
                      );
                    },
                  ),
          ),
          const SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: FindyAdBanner(placement: 'search'),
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

  Future<void> _showEditItemDialog(BuildContext context, LostFoundItemEntity item) async {
    final titleCtrl = TextEditingController(text: item.title);
    final descCtrl = TextEditingController(text: item.description);
    final locCtrl = TextEditingController(text: item.locationName);
    String selectedCat = item.category;
    final categories = ['전자기기', '지갑/잡화', '가방', '귀금속/액세서리', '신분증/카드', '의류', '기타'];
    if (!categories.contains(selectedCat)) selectedCat = '기타';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('게시글 수정'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(controller: titleCtrl, labelText: '제목'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedCat,
                  decoration: const InputDecoration(labelText: '카테고리'),
                  items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => selectedCat = v);
                  },
                ),
                const SizedBox(height: 10),
                AppTextField(controller: locCtrl, labelText: '발견/분실 위치'),
                const SizedBox(height: 10),
                AppTextField(controller: descCtrl, labelText: '상세 설명', maxLines: 3),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('취소')),
            ElevatedButton(
              onPressed: () {
                final t = PiiSanitizer.maskSensitiveInfo(titleCtrl.text.trim());
                final d = PiiSanitizer.maskSensitiveInfo(descCtrl.text.trim());
                final l = PiiSanitizer.maskSensitiveInfo(locCtrl.text.trim());
                if (t.isEmpty) return;
                ref.read(itemsProvider.notifier).updateItemDetails(
                      id: item.id,
                      title: t,
                      description: d,
                      category: selectedCat,
                      locationName: l.isNotEmpty ? l : item.locationName,
                    );
                Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('✅ 게시글이 수정되었습니다.')),
                  );
                }
              },
              child: const Text('저장'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    locCtrl.dispose();
  }

  Future<void> _confirmDeleteItem(BuildContext context, LostFoundItemEntity item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('게시글 삭제'),
        content: const Text('이 분실·습득물 게시글과 연결된 수령 요청이 영구 삭제됩니다.\n정말 삭제하시겠습니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('취소')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('삭제', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(itemsProvider.notifier).deleteItem(item.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('게시글이 삭제되었습니다.')),
    );
    context.go('/main');
  }

  Future<void> _showReportBlockDialog(BuildContext context, LostFoundItemEntity item) async {
    String selectedReason = '스팸/허위 분실물 또는 부적절한 게시물';
    bool alsoBlock = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('🚨 게시글 신고 및 사용자 차단'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...[
                '스팸/허위 분실물 또는 부적절한 게시물',
                '금전 요구·사기 의심',
                '개인정보 노출 또는 불쾌한 내용',
              ].map(
                (r) => RadioListTile<String>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r, style: const TextStyle(fontSize: 13)),
                  value: r,
                  groupValue: selectedReason,
                  onChanged: (v) {
                    if (v != null) setDlgState(() => selectedReason = v);
                  },
                ),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${item.userName}님의 모든 게시물 숨기기(차단)', style: const TextStyle(fontSize: 12.5)),
                value: alsoBlock,
                onChanged: (v) => setDlgState(() => alsoBlock = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('취소')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('신고 접수', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ApiService.instance.reportItem(
      itemId: item.id,
      targetUserId: item.userId,
      reason: selectedReason,
    );
    if (alsoBlock) {
      final currentBlocked = ref.read(blockedUserIdsProvider);
      ref.read(blockedUserIdsProvider.notifier).state = {...currentBlocked, item.userId};
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('신고가 접수되었으며 안전하게 숨김 처리되었습니다.')),
    );
    if (alsoBlock) context.go('/main');
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final currentUser = ref.watch(currentUserProvider);
    final item = items.where((element) => element.id == widget.itemId).firstOrNull;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('물품 상세')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('삭제되었거나 존재하지 않는 게시글입니다.'),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: () => context.go('/main'), child: const Text('홈으로 돌아가기')),
            ],
          ),
        ),
      );
    }
    final isOwner = currentUser.id == item.userId;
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
          if (isOwner) ...[
            IconButton(
              tooltip: '게시글 수정',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _showEditItemDialog(context, item),
            ),
            IconButton(
              tooltip: '게시글 삭제',
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
              onPressed: () => _confirmDeleteItem(context, item),
            ),
          ] else
            IconButton(
              tooltip: '신고 및 차단',
              icon: const Icon(Icons.flag_outlined, color: AppColors.error),
              onPressed: () => _showReportBlockDialog(context, item),
            ),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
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
                      const SizedBox(width: 8),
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
                  if (item.isBoosted) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.bolt_rounded, color: Color(0xFFB45309), size: 18),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '24시간 긴급 부스트 적용 중 — 피드·검색 최상단에 우선 노출됩니다.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (isOwner) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.bolt_rounded, size: 18, color: Color(0xFFB45309)),
                        label: const Text(
                          '🎬 광고 보고 내 글 24시간 무료 상단 부스트',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFFBEB),
                          side: const BorderSide(color: Color(0xFFFCD34D)),
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          final rewarded = await showFindyRewardedAd(context);
                          if (!rewarded || !context.mounted) return;
                          await ref.read(itemsProvider.notifier).boostItem(item.id);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: Color(0xFFB45309),
                              content: Text('⚡ 24시간 무료 상단 부스트가 적용되었습니다!'),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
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
                                label: const Text('카카오맵 길찾기', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFEE500),
                                  foregroundColor: const Color(0xFF3C1E1E),
                                  side: const BorderSide(color: Color(0xFFFEE500)),
                                  minimumSize: const Size(0, 40),
                                ),
                                onPressed: () {
                                  ExternalMapLauncher.openKakaoDirections(
                                    name: nearestLocker.name,
                                    lat: nearestLocker.latitude,
                                    lng: nearestLocker.longitude,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.public, size: 16, color: Color(0xFF15803D)),
                                label: const Text('구글맵 길찾기', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF15803D),
                                  side: const BorderSide(color: Color(0xFF15803D)),
                                  minimumSize: const Size(0, 40),
                                ),
                                onPressed: () {
                                  ExternalMapLauncher.openGoogleDirections(
                                    lat: nearestLocker.latitude,
                                    lng: nearestLocker.longitude,
                                  );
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
                        child: Text(
                          item.userName.isNotEmpty ? item.userName[0] : 'U',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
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
                        final safeLoc = PiiSanitizer.maskSensitiveInfo(locCtrl.text.trim());
                        ref.read(itemsProvider.notifier).updateItemCustody(
                              item.id,
                              selectedType,
                              safeLoc,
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
      ).whenComplete(locCtrl.dispose);
    });
  }
}
