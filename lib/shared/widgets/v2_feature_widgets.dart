import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:findy_app/core/theme/app_theme.dart';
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
    _lockerPin = '보관함 #${1 + Random().nextInt(24)} · PIN ${1000 + Random().nextInt(9000)}';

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
    if (text.trim().isEmpty) return;
    final currentUser = ref.read(currentUserProvider);
    final msg = ChatMessageEntity(
      id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
      roomId: _effectiveRoomId,
      itemId: widget.itemId ?? '',
      senderId: currentUser.id,
      senderName: currentUser.name,
      text: text.trim(),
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
                                _lockerPin = '보관함 #${1 + Random().nextInt(24)} · PIN ${1000 + Random().nextInt(9000)}';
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

  final List<Map<String, String>> _publicItems = [
    {
      'badge': '경찰청 LOST112',
      'code': '접수번호 V2026-11204',
      'title': '갈색 몽블랑 가죽 반지갑 (신분증 포함)',
      'custody': '대전유성경찰서 민원실 유실물계 보관중',
      'match': '94% 일치',
    },
    {
      'badge': '대전교통공사 1호선',
      'code': '시청역 유실물 #409',
      'title': '애플 에어팟 프로 2세대 화이트 케이스',
      'custody': '대전 1호선 시청역 역무실 금고 보관중',
      'match': '91% 일치',
    },
    {
      'badge': '경찰청 LOST112',
      'code': '접수번호 V2026-11289',
      'title': '삼성 갤럭시 버즈2 프로 보라색 케이스',
      'custody': '대전둔산경찰서 둔산지구대 보관중',
      'match': '96% 일치',
    },
  ];

  Future<void> _syncPublicDataToMap() async {
    setState(() => _isSyncing = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final notifier = widget.ref.read(itemsProvider.notifier);
    notifier.addItem(
      LostFoundItemEntity(
        id: 'lost112-${DateTime.now().millisecondsSinceEpoch}',
        title: '[LOST112 공공연동] 갈색 몽블랑 가죽 반지갑',
        description: '경찰청 LOST112(접수번호 V2026-11204)에서 실시간 연동된 유실물입니다.',
        type: ItemType.found,
        status: ItemStatus.matching,
        category: '지갑/잡화',
        imageUrl: 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80',
        locationName: '대전 유성구 궁동 유성경찰서 관할',
        latitude: 36.3618,
        longitude: 127.3495,
        date: DateTime.now(),
        userId: 'police-lost112',
        userName: '경찰청 LOST112',
        custodyType: CustodyType.police,
        custodyLocation: '대전유성경찰서 민원실 유실물계 보관중 (042-608-0112)',
      ),
    );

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
                child: const Text(
                  'API 실시간 연결됨',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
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
                          p['badge']!,
                          style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(p['code']!, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      const Spacer(),
                      Text(p['match']!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(p['title']!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 3),
                  Text('📍 보관기관: ${p['custody']}', style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w600)),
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
class SmartQrAndRewardSection extends StatefulWidget {
  final String userName;
  const SmartQrAndRewardSection({super.key, required this.userName});

  @override
  State<SmartQrAndRewardSection> createState() => _SmartQrAndRewardSectionState();
}

class _SmartQrAndRewardSectionState extends State<SmartQrAndRewardSection> {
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
      ],
    );
  }
}

