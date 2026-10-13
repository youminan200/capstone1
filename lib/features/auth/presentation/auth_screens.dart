import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/feedback_dialog.dart';

/// 로그인 화면
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
  }

  void _handleLogin() {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이메일을 입력해 주세요.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      setState(() => _isLoading = false);

      final accounts = ref.read(registeredUsersProvider);
      final account = accounts.where((a) => a.user.email.toLowerCase() == email.toLowerCase()).firstOrNull;

      if (account != null) {
        // 일치하는 가입 회원 정보로 로그인 세션 갱신
        ref.read(currentUserProvider.notifier).state = account.user;
        context.go('/main');
      } else {
        // 등록된 이메일이 없는 경우, 입력한 이메일/닉네임으로 즉시 계정 연동 로그인
        final newUser = UserEntity(
          id: 'user-${DateTime.now().millisecondsSinceEpoch}',
          email: email,
          name: email.split('@').first,
          trustScore: 100,
          isAdmin: false,
        );
        ref.read(registeredUsersProvider.notifier).registerUser(newUser, password);
        ref.read(currentUserProvider.notifier).state = newUser;
        context.go('/main');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 30),
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.2),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.travel_explore_rounded,
                    size: 42,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Center(
                child: Text(
                  'Findy',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const Center(
                child: Text(
                  'AI 스마트 분실·습득물 매칭 플랫폼',
                  style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 48),
              AppTextField(
                controller: _emailController,
                labelText: '이메일 계정',
                hintText: 'name@example.com',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 18),
              AppTextField(
                controller: _passwordController,
                labelText: '비밀번호',
                hintText: '비밀번호를 입력해주세요',
                prefixIcon: Icons.lock_outline,
                obscureText: true,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {},
                  child: const Text('비밀번호를 잊으셨나요?', style: TextStyle(color: AppColors.primary)),
                ),
              ),
              const SizedBox(height: 24),
              AppButton(
                text: '로그인하기',
                isLoading: _isLoading,
                onPressed: _handleLogin,
              ),
              const SizedBox(height: 12),
              AppButton(
                text: '회원가입',
                isOutlined: true,
                onPressed: () => context.push('/register'),
              ),
              const SizedBox(height: 36),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      // 관리자 로그인 토글 모의
                      final user = ref.read(currentUserProvider);
                      ref.read(currentUserProvider.notifier).state = user.copyWith(
                        name: '시스템 관리자',
                      );
                      context.go('/admin');
                    },
                    icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                    label: const Text('관리자 대시보드로 이동', style: TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 회원가입 화면
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('회원가입'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            AppTextField(
              controller: _nameController,
              labelText: '이름 / 닉네임',
              hintText: '홍길동',
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _emailController,
              labelText: '이메일 주소',
              hintText: 'findy@example.com',
              prefixIcon: Icons.email_outlined,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _phoneController,
              labelText: '휴대폰 번호',
              hintText: '010-0000-0000',
              prefixIcon: Icons.phone_android_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _passwordController,
              labelText: '비밀번호',
              hintText: '8자리 이상 영문/숫자 조합',
              prefixIcon: Icons.lock_outline,
              obscureText: true,
            ),
            const SizedBox(height: 32),
            AppButton(
              text: '가입 완료하고 시작하기',
              onPressed: () {
                final name = _nameController.text.trim();
                final email = _emailController.text.trim();

                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('이름(닉네임)을 입력해주세요.')),
                  );
                  return;
                }

                final password = _passwordController.text.trim();
                final newUser = UserEntity(
                  id: 'user-${DateTime.now().millisecondsSinceEpoch}',
                  email: email.isNotEmpty ? email : 'user@findy.kr',
                  name: name,
                  phoneNumber: _phoneController.text.trim(),
                  trustScore: 100,
                  isAdmin: false,
                );

                // 회원 계정 저장소에 영구 등록 및 현재 로그인 세션 활성화
                ref.read(registeredUsersProvider.notifier).registerUser(newUser, password);
                ref.read(currentUserProvider.notifier).state = newUser;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name님 환영합니다! 회원가입이 완료되었습니다.')),
                );

                // 가입 완료 후 메인 대시보드로 바로 이동
                context.go('/main');
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 프로필 수정 화면
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _nameController = TextEditingController(text: user.name);
    _phoneController = TextEditingController(text: user.phoneNumber ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('프로필 수정'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 46,
                    backgroundColor: AppColors.primaryContainer,
                    child: Text(
                      user.name.isNotEmpty ? user.name[0] : 'U',
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.primary,
                      child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            AppTextField(
              controller: _nameController,
              labelText: '이름/닉네임',
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _phoneController,
              labelText: '연락처 (분실물 연락 시 사용)',
              prefixIcon: Icons.phone_outlined,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('내 신뢰도 점수', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      Text('${user.trustScore}점 (우수)', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    ],
                  ),
                  const Spacer(),
                  const AppBadge(label: '매너 인증', backgroundColor: Color(0xFFE8F5E9), textColor: Color(0xFF2E7D32)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // 개발자 피드백 & 문의 지원 카드
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFDDD6FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.mark_email_unread_rounded, color: AppColors.primary, size: 22),
                      const SizedBox(width: 8),
                      const Text(
                        '개발자 문의 및 피드백',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '사용 중 문제점이 발생하거나 제안하고 싶은 의견이 있으신가요?\n개발자에게 직접 피드백을 전달해보세요.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: const [
                      Icon(Icons.mail_outline, size: 14, color: AppColors.textSecondary),
                      SizedBox(width: 4),
                      Text('수신처: youminan2001@naver.com', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => showFeedbackDialog(context, ref),
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: const Text('개발자에게 피드백 보내기'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              text: '변경사항 저장',
              onPressed: () {
                ref.read(currentUserProvider.notifier).state = user.copyWith(
                  name: _nameController.text,
                  phoneNumber: _phoneController.text,
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('프로필 정보가 저장되었습니다.')),
                );
                context.pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}
