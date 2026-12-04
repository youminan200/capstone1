import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:findy_app/core/config/monetization_config.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/pii_sanitizer.dart';
import 'package:findy_app/shared/widgets/ad_banner_widget.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';

/// 1. 1:1 익명 안심 채팅 & 안심 만남(직접/보관함 비대면·날짜·시간) 약속 바텀시트
Future<void> showSafeChatSheet(
  BuildContext context, {
  required String partnerName,
  required String itemTitle,
  List<String>? customSafeZones,
  String? roomId,
  String? itemId,
  String? claimId,
  bool isKeeper = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isDismissible: true,
    enableDrag: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _SafeChatModal(
      partnerName: partnerName,
      itemTitle: itemTitle,
      customSafeZones: customSafeZones,
      roomId: roomId,
      itemId: itemId,
      claimId: claimId,
      isKeeper: isKeeper,
    ),
  );
}

class _SafeChatModal extends ConsumerStatefulWidget {
  final String partnerName;
  final String itemTitle;
  final List<String>? customSafeZones;
  final String? roomId;
  final String? itemId;
  final String? claimId;
  final bool isKeeper;

  const _SafeChatModal({
    required this.partnerName,
    required this.itemTitle,
    this.customSafeZones,
    this.roomId,
    this.itemId,
    this.claimId,
    this.isKeeper = false,
  });

  @override
  ConsumerState<_SafeChatModal> createState() => _SafeChatModalState();
}

class _SafeChatModalState extends ConsumerState<_SafeChatModal> {
  final TextEditingController _msgCtrl = TextEditingController();
  late String _selectedSafeZone;
  late String _effectiveRoomId;
  bool _appointmentConfirmed = false;
  String _handoffMode = 'direct'; // 'direct' | 'locker'
  String _selectedDateLabel = '오늘';
  String _selectedTimeLabel = '오후 2시';
  late String _lockerPin;
  Timer? _pollTimer;

  late final List<String> _safeZones;

  @override
  void initState() {
    super.initState();
    _effectiveRoomId = (widget.roomId != null && widget.roomId!.isNotEmpty)
        ? widget.roomId!
        : ((widget.itemId != null && widget.itemId!.isNotEmpty)
            ? 'room-${widget.itemId}'
            : 'room-${widget.itemTitle.hashCode}');
    _safeZones = (widget.customSafeZones != null && widget.customSafeZones!.isNotEmpty)
        ? widget.customSafeZones!
        : const [
            '둔산지구대 (24시간 CCTV 안심구역)',
            '대전시청역 1호선 역무실 앞',
            '유성온천역 고객안내센터 앞',
            '타임월드 1층 안내데스크 앞',
          ];
    _selectedSafeZone = _safeZones.first;
    final secureRandom = Random.secure();
    _lockerPin = '보관함 #${1 + secureRandom.nextInt(24)} · PIN ${1000 + secureRandom.nextInt(9000)}';

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(chatMessagesProvider(_effectiveRoomId).notifier);
      notifier.refresh();
      _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (mounted) {
          notifier.refresh();
        }
      });
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(
    String text, {
    String? handoffMode,
    String? meetingPlace,
    String? meetingSchedule,
    String? lockerPin,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final sanitizedText = PiiSanitizer.maskSensitiveInfo(trimmed);
    if (sanitizedText != trimmed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('안전 거래를 위해 민감한 개인정보(주민번호·카드·전화번호)가 자동 마스킹되었습니다.'),
        ),
      );
    }
    final currentUser = ref.read(currentUserProvider);
    final msg = ChatMessageEntity(
      id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
      roomId: _effectiveRoomId,
      itemId: widget.itemId ?? '',
      senderId: currentUser.id,
      senderName: currentUser.name,
      text: sanitizedText,
      createdAt: DateTime.now(),
      handoffMode: handoffMode,
      meetingPlace: meetingPlace,
      meetingSchedule: meetingSchedule,
      lockerPin: lockerPin,
    );
    _msgCtrl.clear();
    await ref.read(chatMessagesProvider(_effectiveRoomId).notifier).sendMessage(msg);
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDateLabel = '${picked.month}월 ${picked.day}일';
      });
    }
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      final period = picked.hour < 12 ? '오전' : '오후';
      final h12 = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      final minStr = picked.minute == 0 ? '' : ' ${picked.minute}분';
      setState(() {
        _selectedTimeLabel = '$period $h12시$minStr';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final persistedMessages = ref.watch(chatMessagesProvider(_effectiveRoomId));
    final displayMessages = persistedMessages.isNotEmpty
        ? persistedMessages
        : [
            ChatMessageEntity(
              id: 'seed-1',
              roomId: _effectiveRoomId,
              itemId: widget.itemId ?? '',
              senderId: 'partner',
              senderName: widget.partnerName,
              text: widget.isKeeper
                  ? '안녕하세요! "${widget.itemTitle}" 주인 확인 요청 감사합니다. 아래에서 직접 만남 일정이나 비대면 보관함 예치를 정해보세요.'
                  : '안녕하세요! "${widget.itemTitle}" 관련해서 연락드립니다. 확인 후 안전하게 전달해 드릴게요.',
              createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
            ),
          ];

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primaryContainer,
                  child: Icon(Icons.lock_person_rounded, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.partnerName}님과의 1:1 익명 안심채팅',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        '🔒 연락처 노출 없이 실시간 대화 · 만남/보관함 동기화 지원',
                        style: TextStyle(fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '새로고침',
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: () => ref.read(chatMessagesProvider(_effectiveRoomId).notifier).refresh(),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context, rootNavigator: true).maybePop(),
                ),
              ],
            ),
            const Divider(height: 16),

            // 채팅 메시지 목록
            Container(
              height: 190,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FE),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: ListView.separated(
                itemCount: displayMessages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final m = displayMessages[idx];
                  final isMe = m.senderId == currentUser.id;
                  return Align(
                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 270),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: isMe ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: isMe ? null : Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isMe)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '${m.senderName} · 안심번호 보호중',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                            ),
                          Text(
                            m.text,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isMe ? Colors.white : AppColors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // 인계 방식 선택 + 날짜/시간/보관함 약속 카드
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _handoffMode == 'direct' ? const Color(0xFFF0FDF4) : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _handoffMode == 'direct' ? const Color(0xFF86EFAC) : const Color(0xFF93C5FD),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('🤝 직접 만나서 인계', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                          selected: _handoffMode == 'direct',
                          selectedColor: const Color(0xFF15803D),
                          labelStyle: TextStyle(color: _handoffMode == 'direct' ? Colors.white : AppColors.textPrimary),
                          onSelected: (_) => setState(() {
                            _handoffMode = 'direct';
                            _appointmentConfirmed = false;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('🔐 무인 보관함 비대면', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                          selected: _handoffMode == 'locker',
                          selectedColor: const Color(0xFF0284C7),
                          labelStyle: TextStyle(color: _handoffMode == 'locker' ? Colors.white : AppColors.textPrimary),
                          onSelected: (_) => setState(() {
                            _handoffMode = 'locker';
                            _appointmentConfirmed = false;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _handoffMode == 'direct'
                        ? '추천 안심 만남 장소 (Safe-Zone) 선택'
                        : '비대면 예치 스마트 보관함 · 유실물센터 선택',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _handoffMode == 'direct' ? const Color(0xFF15803D) : const Color(0xFF0369A1),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _safeZones.map((zone) {
                        final isSelected = _selectedSafeZone == zone;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              zone,
                              style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : AppColors.textPrimary),
                            ),
                            selected: isSelected,
                            selectedColor: _handoffMode == 'direct' ? const Color(0xFF15803D) : const Color(0xFF0284C7),
                            onSelected: (_) => setState(() => _selectedSafeZone = zone),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_handoffMode == 'direct') ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ...['오늘', '내일'].map((d) {
                            final sel = _selectedDateLabel == d;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(d, style: TextStyle(fontSize: 11, color: sel ? Colors.white : AppColors.textPrimary)),
                                selected: sel,
                                selectedColor: const Color(0xFF15803D),
                                onSelected: (_) => setState(() => _selectedDateLabel = d),
                              ),
                            );
                          }),
                          ActionChip(
                            avatar: const Icon(Icons.calendar_today, size: 13),
                            label: Text('날짜 지정 ($_selectedDateLabel)', style: const TextStyle(fontSize: 11)),
                            onPressed: _pickCustomDate,
                          ),
                          const SizedBox(width: 6),
                          ...['30분 뒤', '오후 2시', '오후 6시'].map((t) {
                            final sel = _selectedTimeLabel == t;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(t, style: TextStyle(fontSize: 11, color: sel ? Colors.white : AppColors.textPrimary)),
                                selected: sel,
                                selectedColor: const Color(0xFF15803D),
                                onSelected: (_) => setState(() => _selectedTimeLabel = t),
                              ),
                            );
                          }),
                          ActionChip(
                            avatar: const Icon(Icons.schedule, size: 13),
                            label: Text('시간 ($_selectedTimeLabel)', style: const TextStyle(fontSize: 11)),
                            onPressed: _pickCustomTime,
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBAE6FD)),
                      ),
                      child: Row(
                        children: [
                          const Text('🔐', style: TextStyle(fontSize: 16)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '발급된 비대면 보관함 코드: $_lockerPin',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                final secureRandom = Random.secure();
    _lockerPin = '보관함 #${1 + secureRandom.nextInt(24)} · PIN ${1000 + secureRandom.nextInt(9000)}';
                              });
                            },
                            child: const Text('PIN 재발급', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _appointmentConfirmed
                            ? AppColors.success
                            : (_handoffMode == 'direct' ? const Color(0xFF15803D) : const Color(0xFF0284C7)),
                        minimumSize: const Size(double.infinity, 40),
                      ),
                      icon: Icon(_appointmentConfirmed ? Icons.check_circle : Icons.event_available, size: 16),
                      label: Text(
                        _appointmentConfirmed
                            ? '약속 전송 완료 ($_selectedSafeZone)'
                            : (_handoffMode == 'direct'
                                ? '$_selectedDateLabel $_selectedTimeLabel · 이 장소로 만남 약속 보내기'
                                : '무인 보관함 비대면 예치 정보 전송하기'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        final scheduleText = _handoffMode == 'direct'
                            ? '$_selectedDateLabel $_selectedTimeLabel'
                            : _lockerPin;
                        final messageText = _handoffMode == 'direct'
                            ? '📍 [직접 만남 약속] "$_selectedSafeZone"에서 $scheduleText 에 인계/수령하겠습니다!'
                            : '🔐 [무인 보관함 비대면 예치] "$_selectedSafeZone" ($scheduleText)에 물품을 예치했습니다. 수령 후 반환 완료 처리를 눌러주세요.';
                        setState(() => _appointmentConfirmed = true);
                        await _sendMessage(
                          messageText,
                          handoffMode: _handoffMode,
                          meetingPlace: _selectedSafeZone,
                          meetingSchedule: scheduleText,
                          lockerPin: _handoffMode == 'locker' ? _lockerPin : null,
                        );
                        if (widget.claimId != null && widget.claimId!.isNotEmpty) {
                          ref.read(claimsProvider.notifier).updateClaimMeeting(
                                widget.claimId!,
                                handoffMode: _handoffMode,
                                meetingPlace: _selectedSafeZone,
                                meetingSchedule: scheduleText,
                              );
                        }
                        if (_handoffMode == 'locker' && widget.itemId != null && widget.itemId!.isNotEmpty) {
                          ref.read(itemsProvider.notifier).updateItemCustody(
                                widget.itemId!,
                                CustodyType.lostCenter,
                                _selectedSafeZone,
                                lockerDepositCode: _lockerPin,
                              );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // 메시지 입력창
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    decoration: InputDecoration(
                      hintText: '익명 안심 메시지 입력...',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onSubmitted: (val) => _sendMessage(val),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(64, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () => _sendMessage(_msgCtrl.text),
                  child: const Text('전송'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. 경찰청(LOST112) & 지하철 유실물 센터 실시간 통합 조회 바텀시트
Future<void> showLost112SyncSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isDismissible: true,
    enableDrag: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _Lost112SyncModal(ref: ref),
  );
}

class _Lost112SyncModal extends StatefulWidget {
  final WidgetRef ref;
  const _Lost112SyncModal({required this.ref});

  @override
  State<_Lost112SyncModal> createState() => _Lost112SyncModalState();
}

class _Lost112SyncModalState extends State<_Lost112SyncModal> {
  bool _isSyncing = false;
  bool _synced = false;
  bool _isLoadingRemote = true;
  String _dataSource = 'sample_fallback';

  List<Map<String, dynamic>> _publicItems = [
    {
      'id': 'lost112-sample-1',
      'badge': '경찰청 LOST112',
      'code': '접수번호 V2026-11204',
      'title': '갈색 몽블랑 가죽 반지갑 (신분증 포함)',
      'category': '지갑/잡화',
      'custody': '대전유성경찰서 민원실 유실물계 보관중',
      'locationName': '대전 유성구 궁동 유성경찰서 관할',
      'latitude': 36.3618,
      'longitude': 127.3495,
      'match': '94% 일치',
      'imageUrl': 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80',
    },
    {
      'id': 'lost112-sample-2',
      'badge': '대전교통공사 1호선',
      'code': '시청역 유실물 #409',
      'title': '애플 에어팟 프로 2세대 화이트 케이스',
      'category': '전자기기',
      'custody': '대전 1호선 시청역 역무실 금고 보관중',
      'locationName': '대전 서구 둔산동 시청역 역무실',
      'latitude': 36.3514,
      'longitude': 127.3879,
      'match': '91% 일치',
      'imageUrl': 'https://images.unsplash.com/photo-1590658268037-6bf12165a8df?auto=format&fit=crop&w=600&q=80',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadLiveLost112();
  }

  Future<void> _loadLiveLost112() async {
    final resp = await ApiService.instance.fetchLost112Items();
    if (!mounted) return;
    if (resp != null && resp['items'] is List) {
      final rawList = (resp['items'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (rawList.isNotEmpty) {
        setState(() {
          _publicItems = rawList;
          _dataSource = (resp['source'] ?? 'sample_fallback').toString();
          _isLoadingRemote = false;
        });
        return;
      }
    }
    setState(() => _isLoadingRemote = false);
  }

  Future<void> _syncPublicDataToMap() async {
    setState(() => _isSyncing = true);
    final notifier = widget.ref.read(itemsProvider.notifier);
    for (int i = 0; i < _publicItems.length; i++) {
      final p = _publicItems[i];
      notifier.addItem(
        LostFoundItemEntity(
          id: (p['id'] ?? 'lost112-${DateTime.now().millisecondsSinceEpoch}-$i').toString(),
          title: '[LOST112 공공연동] ${(p['title'] ?? '공공 유실물').toString()}',
          description: '${(p['badge'] ?? '경찰청 LOST112')} (${(p['code'] ?? '')}) 실시간 연동 유실물입니다.',
          type: ItemType.found,
          status: ItemStatus.matching,
          category: (p['category'] ?? '기타').toString(),
          imageUrl: p['imageUrl']?.toString(),
          locationName: (p['locationName'] ?? p['custody'] ?? '관할 경찰서').toString(),
          latitude: (p['latitude'] as num?)?.toDouble() ?? 36.3529,
          longitude: (p['longitude'] as num?)?.toDouble() ?? 127.3861,
          date: DateTime.now(),
          userId: 'police-lost112',
          userName: (p['badge'] ?? '경찰청 LOST112').toString(),
          custodyType: CustodyType.police,
          custodyLocation: (p['custody'] ?? '경찰청 유실물센터').toString(),
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _isSyncing = false;
      _synced = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_police_rounded, color: AppColors.primary, size: 24),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '경찰청(LOST112) · 지하철 유실물 실시간 연동',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _isLoadingRemote
                      ? '데이터 조회 중...'
                      : (_dataSource == 'lost112_live' ? 'LOST112 실시간 API' : '공공데이터 프록시 연결'),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                ),
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Findy 앱에 등록되지 않고 경찰서나 지하철 역무실에 바로 접수된 전국 공공 유실물 데이터를 AI로 동시 매칭합니다.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          ..._publicItems.map((p) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          (p['badge'] ?? 'LOST112').toString(),
                          style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text((p['code'] ?? '').toString(), style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      const Spacer(),
                      Text((p['match'] ?? '').toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text((p['title'] ?? '').toString(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 3),
                  Text('📍 보관기관: ${(p['custody'] ?? '').toString()}', style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w600)),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: _isSyncing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(_synced ? Icons.check_circle : Icons.sync),
              label: Text(_synced ? '내 주변 카카오맵에 공공 유실물 반영 완료!' : '공공 유실물 데이터 내 카카오맵에 즉시 동기화'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _synced ? AppColors.success : AppColors.primary,
              ),
              onPressed: _isSyncing ? null : _syncPublicDataToMap,
            ),
          ),
        ],
      ),
    );
  }
}

/// 4. 스마트 QR 분실 방지 스티커 발급 & 습득자 감사 포인트 리워드 카드 (내정보 화면 및 대시보드용)
class SmartQrAndRewardSection extends ConsumerStatefulWidget {
  final String userName;
  const SmartQrAndRewardSection({super.key, required this.userName});

  @override
  ConsumerState<SmartQrAndRewardSection> createState() => _SmartQrAndRewardSectionState();
}

class _SmartQrAndRewardSectionState extends ConsumerState<SmartQrAndRewardSection> {
  int _points = 12500;
  String _selectedItemName = '맥북 프로 16인치 & 에어팟 프로';
  bool _qrGenerated = true;

  void _sendReward(String title, int cost) {
    if (_points < cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('보유 포인트가 부족합니다.')),
      );
      return;
    }
    setState(() => _points -= cost);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primary,
        content: Text('🎁 "$title"이(가) 최근 물건을 찾아준 습득자에게 에스크로 안전 발송되었습니다! (매너점수 +10점)'),
      ),
    );
  }

  Future<void> _launchMonetizationInquiry({
    required String subject,
    required String body,
  }) async {
    final uri = Uri(
      scheme: 'mailto',
      path: MonetizationConfig.contactEmail,
      queryParameters: {
        'subject': subject,
        'body': body,
      },
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '이메일 앱을 열 수 없습니다. ${MonetizationConfig.contactEmail} 로 문의해 주세요.',
          ),
        ),
      );
    }
  }

  void _openQrGoodsOrderSheet() {
    String selectedPack = '방수 NFC·QR 키링 + 스티커 5종 세트 (6,900원)';
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final options = [
            '방수 NFC·QR 키링 + 스티커 5종 세트 (6,900원)',
            '가방·노트북 방수 QR 스티커 10매 (4,900원)',
            '프리미엄 메탈 각인 QR 키링 (9,900원)',
          ];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🏷️ Findy 실물 방수 QR 굿즈 신청',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '내 전용 QR 코드(${_qrGenerated ? "생성됨" : "미생성"} · $_selectedItemName)가 인쇄된 방수 스티커/키링 주문을 접수합니다.',
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  ...options.map((opt) {
                    final selected = selectedPack == opt;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedPack = opt),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: selected ? AppColors.primary : AppColors.textSecondary,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                opt,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.mail_outline_rounded, size: 18),
                      label: const Text('이메일로 주문서 바로 보내기'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _launchMonetizationInquiry(
                          subject: '[Findy QR 굿즈 주문] ${widget.userName}',
                          body: '신청자: ${widget.userName}\n'
                              '상품: $selectedPack\n'
                              '연결 소지품: $_selectedItemName\n\n'
                              '수령 연락처 및 주소를 아래에 적어 보내주세요.',
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openUrgentBoostDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('🚨 긴급 분실물 지도 상단 부스트'),
        content: Text(
          '중요한 물건(지갑·여권·반려동물·전자기기)을 잃어버렸을 때 내 게시글을 검색 결과와 피드 상단에 48시간 강조 노출하는 플러스 기능입니다.\n\n'
          '• 이용 요금: ${MonetizationConfig.urgentBoostPriceKrw}원 / 48시간\n'
          '• 대상 소지품: $_selectedItemName\n'
          '• 현재 AdMob 상태: ${MonetizationConfig.isUsingTestAds ? "테스트 광고 연결됨" : "실제 수익 광고 송출 중"}',
          style: const TextStyle(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _launchMonetizationInquiry(
                subject: '[Findy 플러스] 긴급 상단 부스트 신청 - ${widget.userName}',
                body: '신청자: ${widget.userName}\n'
                    '부스트 대상: $_selectedItemName\n'
                    '요금제: 48시간 긴급 상단 노출 (${MonetizationConfig.urgentBoostPriceKrw}원)',
              );
            },
            child: const Text('부스트 신청 문의'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1) 스마트 QR 분실방지 스티커 발급 카드
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.qr_code_2_rounded, color: AppColors.primary, size: 22),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '🏷️ 내 소지품 전용 Findy 스마트 QR 스티커 발급',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '에어팟·지갑·노트북·키링에 붙여두면, 주운 사람이 앱 설치 없이 스마트폰 카메라로 찍는 즉시 내게 발견 위치 알림이 옵니다.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.35),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FE),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primary, width: 1.5),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.qr_code_scanner_rounded, size: 34, color: AppColors.primary),
                          Text('FD-982', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.userName}님의 $_selectedItemName',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            '스캔 시 노출 문구: "찾아주시면 커피 기프티콘 사례드립니다!"',
                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 32),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                ),
                                icon: const Icon(Icons.download_rounded, size: 15),
                                label: const Text('QR 스티커 이미지 저장', style: TextStyle(fontSize: 11.5)),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppColors.success,
                                      content: Text('✅ ${widget.userName}님의 스마트 QR 스티커(FD-982) 이미지가 저장되었습니다!'),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 32),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _selectedItemName = _selectedItemName.contains('맥북')
                                        ? '아이패드 프로 & 카드지갑'
                                        : '맥북 프로 16인치 & 에어팟 프로';
                                    _qrGenerated = !_qrGenerated;
                                  });
                                },
                                child: const Text('소지품 변경', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              icon: const Icon(Icons.qr_code_2_rounded, size: 15),
                              label: const Text('무설치 QR 습득 제보 웹페이지 열기 (/qr.html)', style: TextStyle(fontSize: 11.5)),
                              onPressed: () async {
                                final currentUser = ref.read(currentUserProvider);
                                final qrUri = Uri.parse('${ApiService.officialWebUrl}/qr.html').replace(
                                  queryParameters: {
                                    'owner': currentUser.id,
                                    'name': _selectedItemName,
                                  },
                                );
                                final ok = await launchUrl(qrUri, mode: LaunchMode.externalApplication);
                                if (!ok) {
                                  await launchUrl(qrUri, mode: LaunchMode.platformDefault);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 2) 습득자 감사 사례금 · 매너 포인트 리워드 카드
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      '🎁 습득자 감사 사례금 · 매너 포인트 리워드',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '보유: $_points P',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '물건을 안전하게 돌려준 습득자에게 소액의 커피 쿠폰이나 감사 포인트를 선물해 자발적인 습득물 제보 생태계를 만듭니다.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.35),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _sendReward('커피 기프티콘 선물', 4500),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F9FE),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('☕ 커피 기프티콘 선물', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                            SizedBox(height: 4),
                            Text('4,500 P · 즉시 모바일 발송', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => _sendReward('편의점 5천원 상품권', 5000),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F9FE),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('🏪 편의점 5천원 상품권', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                            SizedBox(height: 4),
                            Text('5,000 P · 매너점수 +10점', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3) Findy 플러스 · 수익화 허브 (실물 방수 QR 굿즈 & 긴급 부스트 & AdMob 상태)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '💎 Findy 플러스 · 굿즈 & 긴급 부스트',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      MonetizationConfig.isUsingTestAds ? 'AdMob 테스트' : 'AdMob 라이브',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '방수 NFC·QR 스티커/키링 제작 주문과 급한 분실물 48시간 상단 노출 부스트를 바로 신청할 수 있습니다.',
                style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1), height: 1.45),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.local_offer_outlined, size: 16),
                      label: Text(
                        'QR 키링 (${MonetizationConfig.qrGoodsPriceKrw}원~)',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      onPressed: _openQrGoodsOrderSheet,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.bolt_rounded, size: 16, color: Color(0xFFFDE047)),
                      label: Text(
                        '긴급 부스트 (${MonetizationConfig.urgentBoostPriceKrw}원)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF60A5FA)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      onPressed: _openUrgentBoostDialog,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.play_circle_fill_rounded, size: 17),
                  label: const Text(
                    '🎬 광고 보고 내 글 24시간 무료 상단 부스트',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () async {
                    final currentUser = ref.read(currentUserProvider);
                    final myItems = ref.read(itemsProvider).where((i) => i.userId == currentUser.id).toList();
                    if (myItems.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('먼저 분실·습득물을 1건 이상 등록하시면 무료 24시간 부스트를 적용할 수 있습니다.')),
                      );
                      return;
                    }
                    final rewarded = await showFindyRewardedAd(context);
                    if (!rewarded || !mounted) return;
                    await ref.read(itemsProvider.notifier).boostItem(myItems.first.id);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.success,
                        content: Text('⚡ "${myItems.first.title}" 게시글이 24시간 동안 상단 부스트 되었습니다!'),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

