import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/utils/web_notifier.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';

/// 알림 내역 화면
class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifs = ref.watch(notificationsProvider);
    final dateFormat = DateFormat('MM월 dd일 HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('알림 내역'),
        actions: [
          if (kIsWeb)
            IconButton(
              tooltip: '웹 브라우저 실시간 알림 허용',
              icon: const Icon(Icons.notifications_active_outlined, color: AppColors.primary),
              onPressed: () async {
                final perm = await WebNotifier.requestPermission();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      perm == 'granted'
                          ? '웹 실시간 알림이 켜졌습니다! 앱 요청 도착 시 팝업으로 알려드립니다.'
                          : '브라우저 알림 권한 상태: $perm',
                    ),
                  ),
                );
              },
            ),
          TextButton(
            onPressed: () {
              ref.read(notificationsProvider.notifier).state = notifs.map((n) {
                return n.copyWithRead();
              }).toList();
            },
            child: const Text('모두 읽음', style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
      body: notifs.isEmpty
          ? const Center(
              child: Text('알림 내역이 비어 있습니다.', style: TextStyle(color: AppColors.textSecondary)),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: notifs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final notif = notifs[index];
                return Card(
                  color: notif.isRead ? Colors.white : const Color(0xFFF7F4FD),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      backgroundColor: notif.isRead ? const Color(0xFFE5E7EB) : AppColors.primaryContainer,
                      child: Icon(
                        Icons.notifications_active_outlined,
                        color: notif.isRead ? AppColors.textSecondary : AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            notif.title,
                            style: TextStyle(
                              fontWeight: notif.isRead ? FontWeight.normal : FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          dateFormat.format(notif.createdAt),
                          style: const TextStyle(fontSize: 11, color: AppColors.textHint),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        notif.message,
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                    onTap: () {
                      if (notif.targetRoute != null) {
                        context.push(notif.targetRoute!);
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}



/// 관리자용 통계 대시보드 및 신고 처리 상세 화면
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  // 모의 신고 목록
  final List<Map<String, dynamic>> _reports = [
    {
      'id': 'rep-1',
      'title': '허위 등록 및 영리 목적 광고 의심',
      'itemTitle': '최신 아이폰 15 프로 미개봉 습득',
      'reporter': '김민수',
      'targetUser': '악성유저A',
      'date': '2026-10-01 11:20',
      'status': '처리대기',
      'content': '연락처로 전화해보니 통신사 폰 가입 영업을 유도합니다.',
    },
    {
      'id': 'rep-2',
      'title': '분실물 수령 시 금전 요구',
      'itemTitle': '갤럭시 버즈 2 프로',
      'reporter': '이지원',
      'targetUser': '보관자B',
      'date': '2026-09-30 18:45',
      'status': '처리완료',
      'content': '사례금으로 50만원을 주지 않으면 경찰서에 안 넘기겠다고 협박합니다.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (!user.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('접근 제한')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 56, color: AppColors.error),
                const SizedBox(height: 16),
                const Text(
                  '관리자 권한이 필요합니다',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  '일반 사용자 계정에서는 관리자 관제 화면에 접근할 수 없습니다.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => context.go('/main'),
                  child: const Text('메인 화면으로 이동'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('관리자 관제 대시보드'),
        actions: [
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () => context.go('/login'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 핵심 지표 통계 요약 카드 그리드
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: '총 등록 물품',
                    value: '1,248건',
                    icon: Icons.inventory_2,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    title: 'AI 매칭 성공',
                    value: '842건',
                    icon: Icons.auto_awesome,
                    color: const Color(0xFF00C853),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: '평균 반환 소요시간',
                    value: '6.4시간',
                    icon: Icons.timer,
                    color: const Color(0xFFFF9100),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    title: '접수된 신고건',
                    value: '${_reports.length}건',
                    icon: Icons.shield,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // AI 매칭 및 반환율 차트 시각화 (Custom Container Chart)
            const Text(
              '주간 분실물 AI 매칭 및 반환 추이',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildBarColumn('월', 40, 28),
                      _buildBarColumn('화', 55, 42),
                      _buildBarColumn('수', 70, 58),
                      _buildBarColumn('목', 85, 75),
                      _buildBarColumn('금', 95, 88),
                      _buildBarColumn('토', 60, 50),
                      _buildBarColumn('일', 45, 38),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Legend(color: AppColors.primary, label: '등록 건수'),
                      SizedBox(width: 16),
                      _Legend(color: Color(0xFF00C853), label: '매칭 반환 성공'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // 신고 접수 및 처리 관리 리스트
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '부정 사용자 및 허위 물품 신고 접수',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                Text(
                  '미처리 ${_reports.where((r) => r['status'] == '처리대기').length}건',
                  style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),

            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _reports.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final report = _reports[index];
                final isPending = report['status'] == '처리대기';

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isPending ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                report['status'],
                                style: TextStyle(
                                  color: isPending ? AppColors.error : AppColors.success,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                report['title'],
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('관련 물품: ${report['itemTitle']}', style: const TextStyle(fontSize: 13, color: AppColors.textPrimary)),
                        const SizedBox(height: 4),
                        Text('신고자: ${report['reporter']} ➔ 피신고자: ${report['targetUser']}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        const SizedBox(height: 8),
                        Text(
                          report['content'],
                          style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
                        ),
                        if (isPending) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      report['status'] = '기각됨';
                                    });
                                  },
                                  child: const Text('신고 기각'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                                  onPressed: () {
                                    setState(() {
                                      report['status'] = '처리완료(이용제한)';
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('해당 유저의 계정이 영구 정지 처리되었습니다.')),
                                    );
                                  },
                                  child: const Text('계정 제재/삭제'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildBarColumn(String day, double height1, double height2) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(width: 10, height: height1, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 3),
            Container(width: 10, height: height2, decoration: BoxDecoration(color: const Color(0xFF00C853), borderRadius: BorderRadius.circular(4))),
          ],
        ),
        const SizedBox(height: 8),
        Text(day, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;

  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }
}
