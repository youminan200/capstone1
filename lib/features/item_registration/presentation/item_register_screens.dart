import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/location_service.dart';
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
  bool _isAnalyzing = false;

  ItemType _itemType = ItemType.found;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  double _currentLatitude = LocationService.defaultLocation.latitude;
  double _currentLongitude = LocationService.defaultLocation.longitude;
  bool _isFetchingLocation = false;
  String _selectedCategory = '전자기기';

  @override
  void initState() {
    super.initState();
    final activeLoc = ref.read(currentLocationProvider).value ?? LocationService.defaultLocation;
    _currentLatitude = activeLoc.latitude;
    _currentLongitude = activeLoc.longitude;
    _locationController.text = activeLoc.addressName;
  }

  Future<void> _fetchCurrentLocation() async {
    setState(() => _isFetchingLocation = true);
    final loc = await LocationService.getCurrentLocation();
    if (mounted) {
      setState(() {
        _isFetchingLocation = false;
        _currentLatitude = loc.latitude;
        _currentLongitude = loc.longitude;
        _locationController.text = loc.addressName;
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
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() {
          _selectedImage = picked;
          _isAnalyzing = true;
        });

        // AI Vision & OCR 특징 추출 시뮬레이션
        await Future.delayed(const Duration(milliseconds: 1400));
        if (!mounted) return;

        setState(() {
          _isAnalyzing = false;
          _aiConfidence = 0.96;
          _titleController.text = '애플 정품 맥세이프 카드지갑 (스페셜 딥퍼플)';
          _descriptionController.text = '가죽 재질의 카드지갑이며 후면에 약간의 스크래치가 있습니다.';
          _selectedCategory = '지갑/잡화';
          _brandController.text = 'Apple';
          _colorController.text = '미드나잇 퍼플';
          _tagsController.text = '가죽, 맥세이프, 카드지갑, 마그네틱';
          _detectedOcrText = 'iPhone Leather Wallet with MagSafe';
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primary,
            content: Row(
              children: [
                Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 20),
                SizedBox(width: 8),
                Text('AI가 사진에서 물건의 특징을 자동 추출했습니다!'),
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

    final newItem = LostFoundItemEntity(
      id: 'item-${DateTime.now().millisecondsSinceEpoch}',
      title: _titleController.text,
      description: _descriptionController.text,
      type: _itemType,
      status: ItemStatus.registered,
      category: _selectedCategory,
      imageUrl: _selectedImage != null
          ? 'https://images.unsplash.com/photo-1627123424574-724758594e93?w=500'
          : null,
      locationName: _locationController.text,
      latitude: _currentLatitude,
      longitude: _currentLongitude,
      date: DateTime.now(),
      userId: currentUser.id,
      userName: currentUser.name,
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

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.success, size: 28),
            SizedBox(width: 8),
            Text('등록 완료!'),
          ],
        ),
        content: const Text(
          '물건이 성공적으로 등록되었습니다.\nAI 매칭 엔진이 일치하는 물품을 찾는 즉시 알림을 보내드립니다.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/main');
            },
            child: const Text('확인'),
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
            SegmentedButton<ItemType>(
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
              onSelectionChanged: (set) => setState(() => _itemType = set.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: _itemType == ItemType.found ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                selectedForegroundColor: _itemType == ItemType.found ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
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
            AppTextField(
              controller: _locationController,
              labelText: _itemType == ItemType.found ? '습득 장소' : '분실 추정 장소',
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
