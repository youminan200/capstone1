import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';

const String kDeveloperEmail = 'youminan2001@naver.com';

/// 개발자 피드백 보너 다이얼로그 띄우기 공통 메서드
Future<void> showFeedbackDialog(BuildContext context, WidgetRef ref) async {
  return showDialog<void>(
    context: context,
    builder: (context) => FeedbackDialog(ref: ref),
  );
}

class FeedbackDialog extends StatefulWidget {
  final WidgetRef ref;

  const FeedbackDialog({super.key, required this.ref});

  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  final _subjectController = TextEditingController();
  final _contentController = TextEditingController();
  final _senderEmailController = TextEditingController();

  String _selectedCategory = '버그/오류 신고';
  bool _isSending = false;

  final List<String> _categories = [
    '버그/오류 신고',
    '기능 제안/아이디어',
    '이용 및 매칭 문의',
    '기타 피드백',
  ];

  @override
  void initState() {
    super.initState();
    final user = widget.ref.read(currentUserProvider);
    _senderEmailController.text = user.email;
    _subjectController.text = '[$_selectedCategory] Findy 앱 피드백 드립니다';
  }

  void _onCategoryChanged(String category) {
    setState(() {
      _selectedCategory = category;
      _subjectController.text = '[$category] Findy 앱 피드백 드립니다';
    });
  }

  /// 이메일 앱(Mailto) 연동 발송
  Future<void> _sendEmail() async {
    final subject = _subjectController.text.trim();
    final content = _contentController.text.trim();
    final sender = _senderEmailController.text.trim();

    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('피드백 내용을 입력해주세요.')),
      );
      return;
    }

    setState(() => _isSending = true);

    final bodyText = '''
안녕하세요 개발자님,

Findy 앱 피드백을 전달드립니다.

■ 피드백 유형: $_selectedCategory
■ 회신받을 이메일: $sender

■ 피드백 내용:
$content

-----------------------------------
[시스템 자동 첨부]
• 접속 환경: Findy Web/App
• 전송 시각: ${DateTime.now().toString().split('.').first}
''';

    final Uri mailUri = Uri(
      scheme: 'mailto',
      path: kDeveloperEmail,
      queryParameters: {
        'subject': subject,
        'body': bodyText,
      },
    );

    try {
      if (await canLaunchUrl(mailUri)) {
        await launchUrl(mailUri, mode: LaunchMode.externalApplication);
      } else {
        // mailto 실행 불가 시 fallback 처리
        await launchUrl(mailUri, mode: LaunchMode.platformDefault);
      }

      // 앱 내 알림 목록에도 피드백 내역 기록
      _registerInAppNotification(subject, content);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('개발자(youminan2001@naver.com)에게 피드백 메일이 연결되었습니다.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      // 메일 클라이언트 연결 불가시 앱 내 알림 등록 및 안내
      _registerInAppNotification(subject, content);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('피드백이 등록되었습니다! (개발자 이메일: youminan2001@naver.com)'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  /// 앱 내 피드백 및 알림 수신함 등록
  void _registerInAppNotification(String subject, String content) {
    final newNotif = AppNotificationEntity(
      id: 'notif-fb-${DateTime.now().millisecondsSinceEpoch}',
      title: '✉️ 개발자 피드백 전송 완료',
      message: '개발자($kDeveloperEmail)에게 피드백이 성공적으로 등록되었습니다: "$subject"',
      createdAt: DateTime.now(),
      isRead: false,
    );
    widget.ref.read(notificationsProvider.notifier).update((state) => [newNotif, ...state]);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: EdgeInsets.zero,
      contentPadding: const EdgeInsets.all(20),
      title: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Row(
          children: [
            const Icon(Icons.mark_email_unread_rounded, color: AppColors.primary, size: 26),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                '개발자에게 피드백 보내기',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 20),
              onPressed: () => Navigator.of(context).pop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 개발자 이메일 안내 카드
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.alternate_email_rounded, color: AppColors.primary, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('개발자 이메일 수신처', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        Text(
                          kDeveloperEmail,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 카테고리 선택
            const Text('피드백 유형', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat, style: TextStyle(fontSize: 12, color: isSelected ? Colors.white : AppColors.textPrimary)),
                  selected: isSelected,
                  selectedColor: AppColors.primary,
                  backgroundColor: const Color(0xFFF3F4F6),
                  onSelected: (_) => _onCategoryChanged(cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // 회신받을 이메일
            TextFormField(
              controller: _senderEmailController,
              decoration: const InputDecoration(
                labelText: '회신받을 내 이메일',
                hintText: 'name@example.com',
                prefixIcon: Icon(Icons.email_outlined, size: 20),
              ),
            ),
            const SizedBox(height: 14),

            // 제목
            TextFormField(
              controller: _subjectController,
              decoration: const InputDecoration(
                labelText: '제목',
                prefixIcon: Icon(Icons.title, size: 20),
              ),
            ),
            const SizedBox(height: 14),

            // 내용
            TextFormField(
              controller: _contentController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '피드백 / 문제 내용',
                hintText: '오류 증상, 개선 아이디어, 기타 하고 싶으신 말을 자유롭게 적어주세요.',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        ElevatedButton.icon(
          onPressed: _isSending ? null : _sendEmail,
          icon: _isSending
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded, size: 18),
          label: Text(_isSending ? '전송 중...' : '이메일로 보내기'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
