import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/locker_locations.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/v2_feature_widgets.dart';

/// 수령 요청서 작성 화면 (소유권 입증)
class ClaimRequestScreen extends ConsumerStatefulWidget {
  final String itemId;

  const ClaimRequestScreen({super.key, required this.itemId});

  @override
  ConsumerState<ClaimRequestScreen> createState() => _ClaimRequestScreenState();
}

class _ClaimRequestScreenState extends ConsumerState<ClaimRequestScreen> {
  final _reasonController = TextEditingController();
  final _secretAnswerController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _reasonController.dispose();
    _secretAnswerController.dispose();
    super.dispose();
  }

  void _submitClaim() {
    if (_reasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('소유자임을 증명할 수 있는 정황이나 사유를 입력해 주세요.')),
      );
      return;
    }

    final items = ref.read(itemsProvider);
    final targetItem =
        items.where((element) => element.id == widget.itemId).firstOrNull ?? items.firstOrNull;
    if (targetItem == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('대상 물품 정보를 찾을 수 없습니다.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    final currentUser = ref.read(currentUserProvider);

    // 6자리 고유 수령 인증 코드 생성
    final randomCode = (100000 + Random.secure().nextInt(900000)).toString();

    final newClaim = ClaimEntity(
      id: 'claim-${DateTime.now().millisecondsSinceEpoch}',
      itemId: targetItem.id,
      itemTitle: targetItem.title,
      requesterId: currentUser.id,
      requesterName: currentUser.name,
      keeperId: targetItem.userId,
      reason: _reasonController.text,
      secretFeatureAnswer: _secretAnswerController.text,
      status: ClaimStatus.pending,
      requestedAt: DateTime.now(),
      returnCode: randomCode,
    );

    ref.read(claimsProvider.notifier).addClaim(newClaim);

    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() => _isLoading = false);
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('수령 요청 완료'),
            content: Text(
              '습득자(${targetItem.userName}님)에게 수령 확인 요청을 전송했습니다.\n상대방이 승인하면 발급된 보안코드($randomCode)를 제시하여 물품을 인도받으실 수 있습니다.',
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/claims/status');
                },
                child: const Text('수령 현황 확인하기'),
              ),
            ],
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsProvider);
    final item = items.where((i) => i.id == widget.itemId).firstOrNull ?? items.firstOrNull;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('수령 신청 및 소유권 확인')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('대상 물품 정보를 불러올 수 없습니다.'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go('/main'),
                child: const Text('홈으로 돌아가기'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('수령 신청 및 소유권 확인'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, color: AppColors.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('대상 습득물', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '🔒 안전한 물품 반환을 위한 소유권 검증',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              '허위 수령 방지를 위해 오직 실제 소유자만 알 수 있는 특징을 보관자에게 제출합니다.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            AppTextField(
              controller: _reasonController,
              labelText: '분실 일시 및 상세 분실 정황 (필수)',
              hintText: '예: 10월 1일 오후 2시경 강남역 출구 근처에서 잃어버렸습니다.',
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            if (item.verificationQuestion != null && item.verificationQuestion!.trim().isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🔑 습득자가 등록한 본인 확인 질문',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.verificationQuestion!,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF78350F)),
                    ),
                  ],
                ),
              ),
            ],
            AppTextField(
              controller: _secretAnswerController,
              labelText: (item.verificationQuestion != null && item.verificationQuestion!.trim().isNotEmpty)
                  ? '위 확인 질문에 대한 답변 (필수 권장)'
                  : '나만 아는 비밀 특징 (선택/권장)',
              hintText: '예: 케이스 안쪽에 빨간색 작은 스티커가 붙어있음, 잠금화면 사진 등',
              maxLines: 3,
            ),
            const SizedBox(height: 32),
            AppButton(
              text: '수령 요청서 보내기',
              isLoading: _isLoading,
              onPressed: _submitClaim,
            ),
          ],
        ),
      ),
    );
  }
}

/// 내 수령 요청 현황 & 들어온 수령 요청 관리 (탭 화면)
class ClaimManagementScreen extends ConsumerWidget {
  const ClaimManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(claimsProvider);
    final currentUser = ref.watch(currentUserProvider);

    final sentClaims = claims.where((c) => c.requesterId == currentUser.id).toList();
    final receivedClaims = claims.where((c) => c.keeperId == currentUser.id).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('수령 관리'),
          bottom: const TabBar(
            indicatorColor: AppColors.primary,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            tabs: [
              Tab(text: '내 수령 요청 현황'),
              Tab(text: '나에게 온 요청'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildClaimList(context, ref, sentClaims, isSent: true),
            _buildClaimList(context, ref, receivedClaims, isSent: false),
          ],
        ),
      ),
    );
  }

  Widget _buildClaimList(BuildContext context, WidgetRef ref, List<ClaimEntity> list, {required bool isSent}) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isSent ? Icons.outbox : Icons.move_to_inbox, size: 56, color: AppColors.textHint),
            const SizedBox(height: 12),
            Text(
              isSent ? '보낸 수령 요청이 없습니다.' : '받은 수령 확인 요청이 없습니다.',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final claim = list[index];
        final items = ref.watch(itemsProvider);
        final matchedItem = items.where((i) => i.id == claim.itemId).firstOrNull;
        final regionalZones = matchedItem != null
            ? StorageLockerData.findNearbyLockers(
                matchedItem.latitude,
                matchedItem.longitude,
                limit: 4,
                regionHint: matchedItem.locationName,
              ).map((l) => '${l.iconEmoji} ${l.name} (${l.address})').toList()
            : null;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        claim.itemTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppBadge.status(claim.status.label),
                  ],
                ),
                const SizedBox(height: 8),
                Text('신청 내용: ${claim.reason}', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                if (claim.secretFeatureAnswer != null && claim.secretFeatureAnswer!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('비밀 특징 답변: ${claim.secretFeatureAnswer}', style: const TextStyle(fontSize: 12, color: AppColors.primary)),
                ],
                if (claim.meetingPlace != null && claim.meetingPlace!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: claim.handoffMode == 'locker' ? const Color(0xFFE0F2FE) : const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          claim.handoffMode == 'locker' ? '🔐 무인 보관함 비대면 인계 예약됨' : '🤝 직접 만남 약속 확정됨',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: claim.handoffMode == 'locker' ? const Color(0xFF0369A1) : const Color(0xFF15803D),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '장소: ${claim.meetingPlace}${(claim.meetingSchedule ?? '').isNotEmpty ? " · ${claim.meetingSchedule}" : ""}',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ],
                if (matchedItem?.lockerDepositCode != null && claim.status == ClaimStatus.approved) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF7DD3FC)),
                    ),
                    child: Text(
                      '🔐 보관함 예치 정보: ${matchedItem!.lockerDepositCode}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                    ),
                  ),
                ],
                const Divider(height: 20),
                if (isSent) ...[
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text('반환 확인 코드: ${claim.returnCode ?? "확인대기"}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            icon: const Icon(Icons.chat_bubble_outline, size: 15),
                            label: const Text('1:1 안심채팅·만남약속', style: TextStyle(fontSize: 12)),
                            onPressed: () => showSafeChatSheet(
                              context,
                              partnerName: matchedItem?.userName ?? '습득 보관자',
                              itemTitle: claim.itemTitle,
                              customSafeZones: regionalZones,
                              roomId: claim.id,
                              itemId: claim.itemId,
                              claimId: claim.id,
                              isKeeper: false,
                            ),
                          ),
                          if (claim.status == ClaimStatus.approved) ...[
                            const SizedBox(width: 6),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              onPressed: () => context.push('/claim/verify/${claim.id}'),
                              child: const Text('반환 완료 처리', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ] else ...[
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text('요청자: ${claim.requesterName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            icon: const Icon(Icons.chat_bubble_outline, size: 15),
                            label: const Text('안심채팅', style: TextStyle(fontSize: 12)),
                            onPressed: () => showSafeChatSheet(
                              context,
                              partnerName: claim.requesterName,
                              itemTitle: claim.itemTitle,
                              customSafeZones: regionalZones,
                              roomId: claim.id,
                              itemId: claim.itemId,
                              claimId: claim.id,
                              isKeeper: true,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (claim.status == ClaimStatus.pending) ...[
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              onPressed: () {
                                ref.read(claimsProvider.notifier).updateClaimStatus(claim.id, ClaimStatus.rejected);
                              },
                              child: const Text('반려', style: TextStyle(fontSize: 12)),
                            ),
                            const SizedBox(width: 6),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              onPressed: () {
                                ref.read(claimsProvider.notifier).updateClaimStatus(claim.id, ClaimStatus.approved);
                              },
                              child: const Text('승인하기', style: TextStyle(fontSize: 12)),
                            ),
                          ] else ...[
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              ),
                              onPressed: () => context.push('/claim/verify/${claim.id}'),
                              child: const Text('코드 검증/완료', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 반환 완료 확인 및 보안코드 검증 화면
class ReturnVerifyScreen extends ConsumerStatefulWidget {
  final String claimId;

  const ReturnVerifyScreen({super.key, required this.claimId});

  @override
  ConsumerState<ReturnVerifyScreen> createState() => _ReturnVerifyScreenState();
}

class _ReturnVerifyScreenState extends ConsumerState<ReturnVerifyScreen> {
  final _codeController = TextEditingController();
  bool _isSuccess = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _verifyCode(ClaimEntity claim) {
    if (_codeController.text.trim() == claim.returnCode) {
      setState(() => _isSuccess = true);
      ref.read(claimsProvider.notifier).updateClaimStatus(claim.id, ClaimStatus.completed);
      ref.read(itemsProvider.notifier).updateItemStatus(claim.itemId, ItemStatus.returned);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('인증 번호가 일치하지 않습니다. 다시 확인해 주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final claims = ref.watch(claimsProvider);
    final claim = claims.where((c) => c.id == widget.claimId).firstOrNull;
    if (claim == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('물품 반환 완료 인증')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('수령 요청 정보를 찾을 수 없습니다.'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go('/claims/status'),
                child: const Text('수령 목록으로 돌아가기'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('물품 반환 완료 인증'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _isSuccess
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.celebration, size: 72, color: AppColors.primary),
                    const SizedBox(height: 16),
                    const Text('물품 반환이 성공적으로 완료되었습니다!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text('소중한 물건이 주인을 찾았습니다. 감사의 매너 점수 +5점이 부여되었습니다.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 28),
                    AppButton(
                      text: '홈으로 돌아가기',
                      onPressed: () => context.go('/main'),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 64, color: AppColors.primary),
                    const SizedBox(height: 16),
                    Text(claim.itemTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text(
                      '수령자에게 부여된 6자리 반환 인증 코드를 확인 후 입력해 주세요.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    AppTextField(
                      controller: _codeController,
                      labelText: '인증 번호 6자리',
                      hintText: '수령자에게 전달받은 6자리 숫자 입력',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      text: '인증 및 반환 완료',
                      onPressed: () => _verifyCode(claim),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
