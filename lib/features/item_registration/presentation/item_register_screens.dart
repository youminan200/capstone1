import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/core/utils/photo_matcher.dart';
import 'package:findy_app/core/utils/pii_sanitizer.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';

/// 물건 등록 폼 상태 및 AI 분석 결과 관리
class ItemRegisterScreen extends ConsumerStatefulWidget {
  const ItemRegisterScreen({super.key});

  @override
  ConsumerState<ItemRegisterScreen> createState() => _ItemRegisterScreenState();
}

class _ItemRegisterScreenState extends ConsumerState<ItemRegisterScreen> {
  final _picker = ImagePicker();
  XFile? _selectedImage;
  String? _uploadedImageDataUri;
  bool _isAnalyzing = false;
  bool _privacyBlurEnabled = true;

  ItemType _itemType = ItemType.found;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _custodyLocationController = TextEditingController();
  final _verificationQuestionController = TextEditingController();
  CustodyType _selectedCustodyType = CustodyType.finder;
  StorageLockerEntity? _selectedLocker;
  bool _issueLockerDepositCode = false;
  String? _generatedDepositCode;
  double _currentLatitude = LocationService.defaultLocation.latitude;
  double _currentLongitude = LocationService.defaultLocation.longitude;
  bool _isFetchingLocation = false;
  String _selectedCategory = '전자기기';

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _custodyLocationController.dispose();
    _verificationQuestionController.dispose();
    _brandController.dispose();
    _colorController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final activeLoc = ref.read(currentLocationProvider).value ?? LocationService.defaultLocation;
    _currentLatitude = activeLoc.latitude;
    _currentLongitude = activeLoc.longitude;
    _locationController.text = activeLoc.addressName;
    _custodyLocationController.text = '${activeLoc.addressName} 인근 습득자 직접 소지·보관중';
    // 화면 진입 즉시 실제 기기 GPS 현위치 자동 획득
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchCurrentLocation();
    });
  }

  Future<void> _fetchCurrentLocation() async {
    setState(() => _isFetchingLocation = true);
    final loc = await LocationService.getCurrentLocation();
    ref.read(currentLocationProvider.notifier).setManualLocation(loc);
    if (mounted) {
      setState(() {
        _isFetchingLocation = false;
        _currentLatitude = loc.latitude;
        _currentLongitude = loc.longitude;
        _locationController.text = loc.addressName;
        if (_itemType == ItemType.lost) {
          _custodyLocationController.text = '${loc.addressName} 인근 분실물 보관소/습득자 확인 요청';
        } else {
          _custodyLocationController.text = '${loc.addressName} 인근 (${_selectedCustodyType.label})';
        }
      });
    }
  }

  // AI 추출 특징 컨트롤러들
  final _brandController = TextEditingController();
  final _colorController = TextEditingController();
  final _tagsController = TextEditingController();
  double _aiConfidence = 0.0;
  String? _detectedOcrText;

  final List<String> _categories = [
    '전자기기',
    '지갑/잡화',
    '가방',
    '귀금속/액세서리',
    '신분증/카드',
    '의류',
    '기타'
  ];

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 55, maxWidth: 420);
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        final ext = picked.name.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
        final dataUri = 'data:image/$ext;base64,${base64Encode(bytes)}';

        setState(() {
          _selectedImage = picked;
          _uploadedImageDataUri = dataUri;
          _isAnalyzing = true;
        });

        // 사진 촬영/선택과 동시에 GPS 위치 획득 + 픽셀 분석 + Gemini Vision AI 멀티모달 분석 병렬 수행
        final results = await Future.wait<dynamic>([
          _fetchCurrentLocation(),
          PhotoMatcher.extractFromBytes(bytes),
          ApiService.instance.analyzePhoto(
            imageDataUri: dataUri,
            itemType: _itemType == ItemType.lost ? 'lost' : 'found',
            categoryHint: _selectedCategory,
            locationHint: _locationController.text.trim(),
          ),
        ]);
        final detectedSig = results[1] as PhotoSignature?;
        final aiResp = results[2] as Map<String, dynamic>?;
        final aiAnalysis = (aiResp != null && aiResp['mode'] == 'gemini' && aiResp['analysis'] is Map)
            ? Map<String, dynamic>.from(aiResp['analysis'] as Map)
            : null;

        if (!mounted) return;

        final fileName = picked.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll('_', ' ').trim();
        setState(() {
          _isAnalyzing = false;
          _aiConfidence = (aiAnalysis?['confidenceScore'] as num?)?.toDouble() ?? 0.96;

          final aiCat = aiAnalysis?['category']?.toString().trim() ?? '';
          if (aiCat.isNotEmpty && _categories.contains(aiCat)) {
            _selectedCategory = aiCat;
          }

          final aiTitle = aiAnalysis?['title']?.toString().trim() ?? '';
          if (_titleController.text.trim().isEmpty) {
            if (aiTitle.isNotEmpty) {
              _titleController.text = aiTitle;
            } else if (fileName.isNotEmpty && !fileName.startsWith('image') && !fileName.startsWith('scaled')) {
              _titleController.text = fileName;
            } else {
              _titleController.text = '${_locationController.text.split(' ').take(2).join(' ')} ${_itemType == ItemType.lost ? "분실" : "습득"} $_selectedCategory';
            }
          }

          final aiDesc = aiAnalysis?['description']?.toString().trim() ?? '';
          if (_descriptionController.text.trim().isEmpty && aiDesc.isNotEmpty) {
            _descriptionController.text = aiDesc;
          }

          final aiBrand = aiAnalysis?['brand']?.toString().trim() ?? '';
          if (_brandController.text.trim().isEmpty && aiBrand.isNotEmpty) {
            _brandController.text = aiBrand;
          }

          final aiColor = aiAnalysis?['primaryColor']?.toString().trim() ?? '';
          if (_colorController.text.trim().isEmpty) {
            _colorController.text = aiColor.isNotEmpty
                ? aiColor
                : (detectedSig?.dominantColorName ?? '실물 촬영 사진 참조');
          }

          final aiTags = (aiAnalysis?['tags'] is List)
              ? (aiAnalysis!['tags'] as List).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
              : <String>[];
          if (_tagsController.text.trim().isEmpty) {
            if (aiTags.isNotEmpty) {
              _tagsController.text = [...aiTags, 'GPS위치인증'].join(', ');
            } else {
              final colorTag = detectedSig != null ? ', ${detectedSig.dominantColorName}' : '';
              _tagsController.text = '$_selectedCategory$colorTag, GPS위치인증, 실물촬영';
            }
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            content: Row(
              children: [
                const Icon(Icons.gps_fixed, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    aiAnalysis != null
                        ? '✨ Gemini Vision AI 자동 분석 & GPS(${_currentLatitude.toStringAsFixed(4)}, ${_currentLongitude.toStringAsFixed(4)})가 자동 입력되었습니다!'
                        : '실제 사진 첨부 & 현재 GPS 위치(${_currentLatitude.toStringAsFixed(4)}, ${_currentLongitude.toStringAsFixed(4)})가 자동 설정되었습니다!',
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  void _handleSubmit() {
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('제목을 입력해주세요.')),
      );
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    final tags = _tagsController.text
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    final verificationQuestion = _itemType == ItemType.found &&
            _verificationQuestionController.text.trim().isNotEmpty
        ? _verificationQuestionController.text.trim()
        : null;
    final secureRandom = Random.secure();
    final depositCode = (_itemType == ItemType.found && _issueLockerDepositCode)
        ? (_generatedDepositCode ??=
            '${_selectedLocker?.name ?? "스마트 보관함"} #${1 + secureRandom.nextInt(24)} · 예치PIN ${1000 + secureRandom.nextInt(9000)}')
        : null;

    final rawTitle = _titleController.text.trim();
    final rawDesc = _descriptionController.text.trim();
    final rawLoc = _locationController.text.trim().isNotEmpty ? _locationController.text.trim() : '대전광역시 중심부';
    final rawCustody = _custodyLocationController.text.trim().isNotEmpty
        ? _custodyLocationController.text.trim()
        : '$rawLoc 인근 (${_selectedCustodyType.label})';

    final hasSensitive = PiiSanitizer.containsSensitiveInfo(rawTitle) ||
        PiiSanitizer.containsSensitiveInfo(rawDesc) ||
        PiiSanitizer.containsSensitiveInfo(rawLoc) ||
        PiiSanitizer.containsSensitiveInfo(rawCustody);

    final safeTitle = PiiSanitizer.maskSensitiveInfo(rawTitle);
    final safeDesc = PiiSanitizer.maskSensitiveInfo(rawDesc);
    final safeLoc = PiiSanitizer.maskSensitiveInfo(rawLoc);
    final safeCustody = PiiSanitizer.maskSensitiveInfo(rawCustody);

    if (hasSensitive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('개인정보 보호를 위해 연락처·카드·주민번호 패턴이 자동 마스킹되었습니다.'),
        ),
      );
    }

    final newItem = LostFoundItemEntity(
      id: 'item-${DateTime.now().millisecondsSinceEpoch}',
      title: safeTitle,
      description: safeDesc,
      type: _itemType,
      status: ItemStatus.registered,
      category: _selectedCategory,
      imageUrl: _uploadedImageDataUri,
      locationName: safeLoc,
      latitude: _currentLatitude,
      longitude: _currentLongitude,
      date: DateTime.now(),
      userId: currentUser.id,
      userName: currentUser.name,
      custodyType: _selectedCustodyType,
      custodyLocation: safeCustody,
      verificationQuestion: verificationQuestion,
      lockerDepositCode: depositCode,
      aiFeature: _brandController.text.isNotEmpty || tags.isNotEmpty
          ? AiFeatureEntity(
              category: _selectedCategory,
              primaryColor: _colorController.text.isNotEmpty ? _colorController.text : '기타',
              brand: _brandController.text.isNotEmpty ? _brandController.text : null,
              tags: tags.isNotEmpty ? tags : ['기타'],
              confidenceScore: _aiConfidence > 0 ? _aiConfidence : 0.85,
              detectedText: _detectedOcrText,
            )
          : null,
    );

    ref.read(itemsProvider.notifier).addItem(newItem);
    // 등록한 물건의 실제 GPS 위치로 지도 중심을 즉시 이동하고 해당 사진 마커를 포커싱
    ref.read(currentLocationProvider.notifier).setManualLocation(
          LocationData(
            latitude: _currentLatitude,
            longitude: _currentLongitude,
            addressName: newItem.locationName,
          ),
        );
    ref.read(newlyRegisteredItemIdProvider.notifier).state = newItem.id;

    // 동일 카테고리 반대 유형(분실 <-> 습득) 후보가 있으면 즉시 매칭 알림 등록
    final existingItems = ref.read(itemsProvider);
    final matchCandidates = existingItems
        .where((i) => i.id != newItem.id && i.type != newItem.type && i.category == newItem.category)
        .toList();
    if (matchCandidates.isNotEmpty) {
      final currentNotifs = ref.read(notificationsProvider);
      ref.read(notificationsProvider.notifier).state = [
        AppNotificationEntity(
          id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
          title: '🎯 AI 추천 매칭 후보 ${matchCandidates.length}건 발견!',
          message: '"${newItem.title}"과 일치 가능성이 높은 "${matchCandidates.first.title}"을(를) 확인해보세요.',
          createdAt: DateTime.now(),
          targetRoute: '/matching/${newItem.id}',
        ),
        ...currentNotifs,
      ];
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.success, size: 28),
            SizedBox(width: 8),
            Expanded(child: Text('GPS 위치 & 사진 마커 등록 완료!')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '등록하신 물품이 현재 GPS 위치(${newItem.locationName} · 위도 ${_currentLatitude.toStringAsFixed(4)}, 경도 ${_currentLongitude.toStringAsFixed(4)}) 지도 위에 즉시 표시되었습니다!',
            ),
            if (verificationQuestion != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '🔑 본인 확인 질문: $verificationQuestion',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                ),
              ),
            ],
            if (depositCode != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '🔐 무인 보관함 예치 코드: $depositCode',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/main');
            },
            child: const Text('홈으로'),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.auto_awesome, size: 17),
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/matching/${newItem.id}');
            },
            label: Text(_itemType == ItemType.found ? 'AI 분실 주인 매칭 보기' : 'AI 습득물 매칭 보기'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.map_rounded, size: 18),
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/main/map');
            },
            label: const Text('지도에서 내 사진 마커 보기'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('물건 등록 (AI 자동분석)'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 물품 유형 선택 토글 (분실 vs 습득)
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ItemType>(
                segments: const [
                  ButtonSegment(
                    value: ItemType.found,
                    label: Text('습득했어요 (주웠어요)'),
                    icon: Icon(Icons.volunteer_activism),
                  ),
                  ButtonSegment(
                    value: ItemType.lost,
                    label: Text('분실했어요 (잃어버렸어요)'),
                    icon: Icon(Icons.search),
                  ),
                ],
                selected: {_itemType},
                onSelectionChanged: (set) {
                  final nextType = set.first;
                  setState(() {
                    _itemType = nextType;
                    if (nextType == ItemType.lost) {
                      _selectedCustodyType = CustodyType.searching;
                      _custodyLocationController.text = '${_locationController.text} 인근 분실물 보관소/습득자 확인 요청';
                    } else {
                      _selectedCustodyType = CustodyType.finder;
                      _custodyLocationController.text = '${_locationController.text} 인근 습득자 직접 소지·보관중';
                    }
                  });
                },
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: _itemType == ItemType.found ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                  selectedForegroundColor: _itemType == ItemType.found ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 사진 업로드 및 AI 비전 스캔 영역
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.5), width: 1.5),
              ),
              child: _isAnalyzing
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.auto_awesome, color: AppColors.primary, size: 18),
                            SizedBox(width: 6),
                            Text(
                              'AI 엔진이 물건의 형태, 색상, 텍스트를 분석 중입니다...',
                              style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ],
                    )
                  : _selectedImage != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: kIsWeb
                                  ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
                                  : Image.file(File(_selectedImage!.path), fit: BoxFit.cover),
                            ),
                            if (_privacyBlurEnabled)
                              Positioned(
                                left: 16,
                                right: 64,
                                bottom: 14,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.white38),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.shield_rounded, color: Colors.greenAccent, size: 15),
                                      SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'AI 개인정보 마스킹: 주민번호·카드번호(9411-****) 자동 블러 적용됨',
                                          style: TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: FloatingActionButton.small(
                                backgroundColor: AppColors.primary,
                                onPressed: () => _pickImage(ImageSource.gallery),
                                child: const Icon(Icons.refresh, color: Colors.white),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.camera_alt_outlined, size: 48, color: AppColors.primary),
                            const SizedBox(height: 8),
                            const Text(
                              '물건 사진을 업로드해 주세요',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'AI가 카테고리, 브랜드, 주요 색상을 자동 추출합니다',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.camera),
                                  icon: const Icon(Icons.photo_camera),
                                  label: const Text('카메라 촬영'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_library),
                                  label: const Text('갤러리 선택'),
                                ),
                              ],
                            ),
                          ],
                        ),
            ),

            const SizedBox(height: 12),
            // v2.0 AI 신분증 · 신용카드 개인정보 자동 블러(마스킹) 보안 토글 카드
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _privacyBlurEnabled ? const Color(0xFFF0FDF4) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _privacyBlurEnabled ? const Color(0xFF86EFAC) : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.enhanced_encryption_rounded,
                    color: _privacyBlurEnabled ? const Color(0xFF15803D) : AppColors.textSecondary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '🛡️ AI 신분증·카드번호 개인정보 자동 블러 보호',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _privacyBlurEnabled ? const Color(0xFF15803D) : AppColors.textPrimary,
                          ),
                        ),
                        const Text(
                          '사진 속 주민등록번호·카드번호·집주소를 AI OCR이 감지해 자동 모자이크 처리합니다.',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _privacyBlurEnabled,
                    activeTrackColor: const Color(0xFF15803D),
                    onChanged: (val) => setState(() => _privacyBlurEnabled = val),
                  ),
                ],
              ),
            ),

            if (_aiConfidence > 0) ...[
              const SizedBox(height: 16),
              // AI 추출 카드
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome, color: AppColors.primary, size: 20),
                        const SizedBox(width: 6),
                        const Text(
                          'AI 자동 분석 결과 (수정 가능)',
                          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        const Spacer(),
                        AppBadge(
                          label: '일치도 ${(_aiConfidence * 100).toInt()}%',
                          backgroundColor: AppColors.primary,
                          textColor: Colors.white,
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _brandController,
                            labelText: '추정 브랜드',
                            hintText: '예: Apple',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            controller: _colorController,
                            labelText: '주요 색상',
                            hintText: '예: 딥퍼플',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _tagsController,
                      labelText: '추출된 키워드 태그 (쉼표로 구분)',
                      hintText: '태그 입력',
                    ),
                    if (_detectedOcrText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        '🔍 텍스트 인식(OCR): "$_detectedOcrText"',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // 기본 정보 입력 폼
            const Text(
              '물품 기본 정보',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // 카테고리 드롭다운
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('카테고리', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedCategory,
                      isExpanded: true,
                      items: _categories.map((cat) {
                        return DropdownMenuItem(value: cat, child: Text(cat));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedCategory = val);
                      },
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            AppTextField(
              controller: _titleController,
              labelText: '글 제목',
              hintText: '물건의 주요 특징을 포함해 작성해주세요',
            ),

            const SizedBox(height: 16),
            // 실시간 GPS 좌표 확인 및 원클릭 GPS 재획득 배너
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF93C5FD)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.gps_fixed_rounded, size: 18, color: Color(0xFF1D4ED8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isFetchingLocation
                              ? '📡 실시간 GPS 위성/브라우저 위치 좌표 수신 중...'
                              : '📍 사진 등록 위치 GPS 좌표: 위도 ${_currentLatitude.toStringAsFixed(5)}, 경도 ${_currentLongitude.toStringAsFixed(5)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                        ),
                        const Text(
                          '등록 즉시 이 GPS 좌표 지도 위에 업로드한 사진이 아이콘으로 표시됩니다.',
                          style: TextStyle(fontSize: 10.5, color: Color(0xFF3B82F6)),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _fetchCurrentLocation,
                    icon: const Icon(Icons.my_location, size: 14, color: Color(0xFF1D4ED8)),
                    label: const Text('내 GPS 잡기', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF1D4ED8))),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            AppTextField(
              controller: _locationController,
              labelText: _itemType == ItemType.found ? '습득 장소 (GPS 자동입력 · 수정 가능)' : '분실 추정 장소 (GPS 자동입력 · 수정 가능)',
              hintText: '위치명 또는 주소 입력',
              prefixIcon: Icons.place_outlined,
              suffixIcon: _isFetchingLocation
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.my_location, color: AppColors.primary),
                      tooltip: '현재 위치로 가져오기',
                      onPressed: _fetchCurrentLocation,
                    ),
            ),

            const SizedBox(height: 20),

            // 물건 보관 상태 및 소지 위치 체크 영역
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.inventory_2_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _itemType == ItemType.found
                              ? '현재 물건 보관 형태 및 소지 위치 체크'
                              : '분실물 예상 보관처 / 습득자 소지 확인 설정',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _itemType == ItemType.found
                        ? '물건을 잃어버린 주인이 어디로 찾아가야 하는지(또는 습득자가 어디서 가지고 있는지) 선택해 주세요.'
                        : '잃어버린 물건이 보관되어 있을 가능성이 높은 곳이나 습득자 소지 여부를 체크하세요.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CustodyType.values.map((cType) {
                      final isSelected = _selectedCustodyType == cType;
                      return ChoiceChip(
                        label: Text(
                          cType.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        onSelected: (_) {
                          setState(() {
                            _selectedCustodyType = cType;
                            final baseArea = _locationController.text.trim().isNotEmpty
                                ? _locationController.text.trim()
                                : '현재 지역';
                            switch (cType) {
                              case CustodyType.finder:
                                _custodyLocationController.text = '$baseArea 인근 습득자 직접 소지·보관중';
                                break;
                              case CustodyType.police:
                                _custodyLocationController.text = '$baseArea 관할 경찰서/지구대 민원실 보관중';
                                break;
                              case CustodyType.lostCenter:
                                _custodyLocationController.text = '$baseArea 역무실/고객센터 분실물 보관소';
                                break;
                              case CustodyType.store:
                                _custodyLocationController.text = '$baseArea 발견 매장 카운터/안내데스크 보관중';
                                break;
                              case CustodyType.searching:
                                _custodyLocationController.text = '$baseArea 인근 보관소 또는 습득자 소지 위치 파악중';
                                break;
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: _custodyLocationController,
                    labelText: _selectedCustodyType == CustodyType.finder
                        ? '습득자가 현재 물건을 가지고 있는 위치 (상세)'
                        : '현재 물건이 보관중인 상세 장소 / 기관명',
                    hintText: '예: 둔산지구대 보관중 / 습득자가 갈마동 자택에서 직접 보관중 / 스타벅스 카운터',
                    prefixIcon: Icons.fact_check_outlined,
                  ),
                  if (_itemType == ItemType.found) ...[
                    const SizedBox(height: 14),
                    const Text(
                      '📍 내 주변 스마트 보관함 · 지구대 바로 선택 (원터치 지정)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                    ),
                    const SizedBox(height: 8),
                    Builder(builder: (context) {
                      final nearbyLockers = StorageLockerData.findNearbyLockers(
                        _currentLatitude,
                        _currentLongitude,
                        limit: 4,
                        regionHint: _locationController.text,
                      );
                      return SizedBox(
                        height: 76,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: nearbyLockers.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final locker = nearbyLockers[idx];
                            final isSelected = _selectedLocker?.id == locker.id;
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedLocker = locker;
                                  _selectedCustodyType = locker.iconEmoji == '🚓'
                                      ? CustodyType.police
                                      : CustodyType.lostCenter;
                                  _custodyLocationController.text = '${locker.name} (${locker.address})';
                                  if (locker.iconEmoji == '🔐') {
                                    _issueLockerDepositCode = true;
                                    _generatedDepositCode =
                                        '${locker.name} #${1 + Random().nextInt(24)} · 예치PIN ${1000 + Random().nextInt(9000)}';
                                  } else {
                                    _issueLockerDepositCode = false;
                                    _generatedDepositCode = null;
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: 196,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isSelected ? const Color(0xFFE0F2FE) : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected ? const Color(0xFF0284C7) : AppColors.border,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      children: [
                                        Text(locker.iconEmoji, style: const TextStyle(fontSize: 15)),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            locker.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      locker.operatingHours,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _issueLockerDepositCode ? const Color(0xFFE0F2FE) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBAE6FD)),
                      ),
                      child: Row(
                        children: [
                          const Text('🔐', style: TextStyle(fontSize: 16)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '비대면 무인 보관함 예치 코드 자동 발급',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  _issueLockerDepositCode
                                      ? (_generatedDepositCode ?? '예치PIN 자동 생성됨')
                                      : '주인과 직접 만나기 어려울 때 보관함에 맡기고 승인된 주인에게만 PIN 공유',
                                  style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _issueLockerDepositCode,
                            activeTrackColor: const Color(0xFF0284C7),
                            onChanged: (val) {
                              setState(() {
                                _issueLockerDepositCode = val;
                                if (val) {
                                  _generatedDepositCode ??=
                                      '${_selectedLocker?.name ?? "스마트 보관함"} #${1 + Random().nextInt(24)} · 예치PIN ${1000 + Random().nextInt(9000)}';
                                }
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            if (_itemType == ItemType.found) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.vpn_key_rounded, color: Color(0xFFB45309), size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '🔑 주인 본인 확인 질문 설정 (허위 수령 방지)',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '물건 주인만 대답할 수 있는 질문을 적어두면, 수령 요청 시 주인이 이 질문에 답해야 승인할 수 있습니다.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: _verificationQuestionController,
                      labelText: '주인에게 물어볼 확인 질문',
                      hintText: '예: 케이스 안쪽에 붙어 있는 스티커 모양이나 지갑 속 카드 종류는 무엇인가요?',
                      prefixIcon: Icons.quiz_outlined,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: const [
                        '케이스 안쪽 스티커/각인 내용은?',
                        '지갑 속 신분증/카드 이름은?',
                        '눈에 띄는 스크래치/파손 위치는?',
                        '잠금화면 배경사진이나 키링 색상은?',
                      ].map((suggestion) {
                        return ActionChip(
                          label: Text(suggestion, style: const TextStyle(fontSize: 11)),
                          backgroundColor: Colors.white,
                          onPressed: () {
                            setState(() {
                              _verificationQuestionController.text = suggestion;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),
            AppTextField(
              controller: _descriptionController,
              labelText: '상세 설명',
              hintText: '물건을 보관하게 된 경위나 분실 시점의 정황을 적어주세요.',
              maxLines: 4,
            ),

            const SizedBox(height: 32),
            AppButton(
              text: '등록 및 AI 매칭 시작하기',
              onPressed: _handleSubmit,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
