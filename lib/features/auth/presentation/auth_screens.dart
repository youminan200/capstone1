import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:findy_app/core/theme/app_theme.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/utils/app_update_checker.dart';
import 'package:findy_app/core/utils/local_cache.dart';
import 'package:findy_app/core/utils/pii_sanitizer.dart';
import 'package:findy_app/core/utils/session_store.dart';
import 'package:findy_app/features/shared/domain/entities.dart';
import 'package:findy_app/features/shared/presentation/providers.dart';
import 'package:findy_app/shared/widgets/common_widgets.dart';
import 'package:findy_app/shared/widgets/feedback_dialog.dart';
import 'package:findy_app/shared/widgets/v2_feature_widgets.dart';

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
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateChecker.checkOnce(context);
        _tryAutoLogin();
      }
    });
  }

  Future<void> _tryAutoLogin() async {
    final saved = await SessionStore.readSession();
    if (saved == null || !mounted) return;
    final restored = await ApiService.instance.restoreSession(saved.token);
    if (!restored || !mounted) {
      await SessionStore.clearSession();
      return;
    }
    ref.read(currentUserProvider.notifier).state = saved.user;
    ref.read(itemsProvider.notifier).loadFromDb();
    ref.read(claimsProvider.notifier).loadFromDb();
    if (mounted) {
      context.go('/main');
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('아이디(이메일)와 비밀번호를 모두 입력해 주세요.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    Future<void> completeLogin(UserEntity loggedUser, String snackText) async {
      final token = ApiService.instance.sessionToken ?? '';
      if (token.isNotEmpty) {
        await SessionStore.saveSession(token: token, user: loggedUser);
      }
      ref.read(currentUserProvider.notifier).state = loggedUser;
      ref.read(itemsProvider.notifier).loadFromDb();
      ref.read(claimsProvider.notifier).loadFromDb();
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(snackText)),
      );
      context.go('/main');
    }

    try {
      final dbUser = await ApiService.instance.login(
        username: email,
        password: password,
      );

      if (dbUser != null) {
        final loggedUser = UserEntity(
          id: dbUser['id']?.toString() ?? 'user-${DateTime.now().millisecondsSinceEpoch}',
          email: dbUser['email']?.toString() ?? email,
          name: dbUser['username']?.toString() ?? email,
          trustScore: 100,
          isAdmin: false,
        );
        await completeLogin(loggedUser, 'DB 보안 인증 성공! ${loggedUser.name}님 환영합니다.');
        return;
      }
    } on ApiAuthException catch (e) {
      final isBuiltInDemo = email.toLowerCase() == 'user@findy.kr' && password == 'password123';
      if (e.statusCode == 401 && isBuiltInDemo) {
        try {
          final seeded = await ApiService.instance.register(
            id: 'user-demo-1',
            username: '민경훈',
            email: 'user@findy.kr',
            password: 'password123',
          );
          if (seeded != null) {
            final demoUser = UserEntity(
              id: seeded['id']?.toString() ?? 'user-demo-1',
              email: seeded['email']?.toString() ?? 'user@findy.kr',
              name: seeded['username']?.toString() ?? '민경훈',
              trustScore: 98,
              isAdmin: false,
            );
            await completeLogin(demoUser, '체험용 계정으로 안전하게 로그인했습니다.');
            return;
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppColors.error, content: Text(e.message)),
      );
      return;
    } catch (e) {
      debugPrint('[Login] Network/offline check: $e');
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    // 오프라인 상태에서도 체험용 계정 또는 로컬 등록 계정은 이메일+비밀번호가 정확히 일치할 때만 허용
    final accounts = ref.read(registeredUsersProvider);
    final matchedAccount = accounts
        .where(
          (a) =>
              a.user.email.toLowerCase() == email.toLowerCase() &&
              a.password.isNotEmpty &&
              a.password == password,
        )
        .firstOrNull;

    if (matchedAccount != null) {
      await completeLogin(matchedAccount.user, '${matchedAccount.user.name}님 오프라인 세션으로 로그인했습니다.');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.error,
        content: Text('아이디 또는 비밀번호가 일치하지 않거나 서버에 연결할 수 없습니다.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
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
                        size: 40,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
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
                  const SizedBox(height: 28),
                  // 로그인 계정 힌트 및 원클릭 자동 입력 배너
                  InkWell(
                    onTap: () {
                      setState(() {
                        _emailController.text = 'user@findy.kr';
                        _passwordController.text = 'password123';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('체험용 계정(user@findy.kr)이 자동 입력되었습니다. [로그인하기]를 눌러주세요!'),
                          backgroundColor: AppColors.primary,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lightbulb_outline_rounded, color: AppColors.primary, size: 20),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '빠른 로그인 힌트 (터치 시 자동 입력)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'user@findy.kr  /  password123',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '자동입력',
                              style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    controller: _emailController,
                    labelText: '이메일 또는 아이디',
                    hintText: '예: user@findy.kr',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _passwordController,
                    labelText: '비밀번호',
                    hintText: '8자리 이상 영문/숫자',
                    prefixIcon: Icons.lock_outline,
                    obscureText: _obscurePassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppColors.textHint,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          _emailController.text = 'user@findy.kr';
                          _passwordController.text = 'password123';
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('체험용 계정(user@findy.kr / password123)이 입력되었습니다.'),
                          ),
                        );
                      },
                      child: const Text('체험 계정 자동 입력', style: TextStyle(color: AppColors.primary, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(height: 14),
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
                  const SizedBox(height: 20),
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse('${ApiService.officialWebUrl}/privacy.html');
                        final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                        if (!launched) {
                          await launchUrl(uri, mode: LaunchMode.platformDefault);
                        }
                      },
                      icon: const Icon(Icons.lock_outline_rounded, size: 17),
                      label: const Text('개인정보처리방침 및 보안 안내 보기', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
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
  bool _agreedToPrivacy = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('회원가입'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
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
              labelText: '휴대폰 번호 (선택)',
              hintText: '010-0000-0000',
              prefixIcon: Icons.phone_android_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _passwordController,
              labelText: '비밀번호',
              hintText: '8자리 이상 영문+숫자 조합',
              prefixIcon: Icons.lock_outline,
              obscureText: true,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _agreedToPrivacy,
                    onChanged: (v) => setState(() => _agreedToPrivacy = v ?? false),
                  ),
                  const Expanded(
                    child: Text(
                      '개인정보 수집·이용 및 개인정보처리방침 동의 (필수)',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final uri = Uri.parse('${ApiService.officialWebUrl}/privacy.html');
                      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                      if (!launched) {
                        await launchUrl(uri, mode: LaunchMode.platformDefault);
                      }
                    },
                    child: const Text('보기', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              text: '가입 완료하고 시작하기',
              isLoading: _isSubmitting,
              onPressed: () async {
                final name = _nameController.text.trim();
                final email = _emailController.text.trim();
                final password = _passwordController.text.trim();

                if (name.length < 2) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('이름(닉네임)은 2자 이상 입력해 주세요.')),
                  );
                  return;
                }
                final emailError = PiiSanitizer.validateEmail(email);
                if (emailError != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(emailError)),
                  );
                  return;
                }
                final pwError = PiiSanitizer.validatePasswordStrength(password);
                if (pwError != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(pwError)),
                  );
                  return;
                }
                if (!_agreedToPrivacy) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('개인정보처리방침에 동의해야 회원가입을 진행할 수 있습니다.')),
                  );
                  return;
                }

                setState(() => _isSubmitting = true);
                final newUser = UserEntity(
                  id: 'user-${DateTime.now().millisecondsSinceEpoch}',
                  email: email,
                  name: name,
                  phoneNumber: _phoneController.text.trim(),
                  trustScore: 100,
                  isAdmin: false,
                );

                try {
                  final created = await ApiService.instance.register(
                    username: name,
                    password: password,
                    email: newUser.email,
                    id: newUser.id,
                  );
                  if (created == null) {
                    throw Exception('회원가입 응답을 확인할 수 없습니다.');
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  setState(() => _isSubmitting = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.error,
                      content: Text(e.toString().replaceFirst('Exception: ', '')),
                    ),
                  );
                  return;
                }

                final token = ApiService.instance.sessionToken ?? '';
                if (token.isNotEmpty) {
                  await SessionStore.saveSession(token: token, user: newUser);
                }
                ref.read(registeredUsersProvider.notifier).registerUser(newUser, password);
                ref.read(currentUserProvider.notifier).state = newUser;
                ref.read(itemsProvider.notifier).loadFromDb();
                ref.read(claimsProvider.notifier).loadFromDb();

                if (!context.mounted) return;
                setState(() => _isSubmitting = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name님 환영합니다! 보안 회원가입이 완료되었습니다.')),
                );

                context.go('/main');
              },
            ),
                ],
              ),
            ),
          ),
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
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.home_outlined, color: AppColors.primary),
          tooltip: '메인 화면으로 이동',
          onPressed: () => context.go('/main'),
        ),
        title: const Text('내 정보 및 프로필 수정'),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/main'),
            icon: const Icon(Icons.arrow_back_rounded, size: 16, color: AppColors.primary),
            label: const Text('메인으로', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary)),
          ),
        ],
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
            // v2.0 스마트 QR 분실방지 스티커 발급 & 습득자 감사 사례 포인트 리워드 섹션
            SmartQrAndRewardSection(userName: user.name),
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
              text: '변경사항 저장 및 메인 화면으로 이동',
              icon: Icons.check_circle_outline,
              onPressed: () {
                ref.read(currentUserProvider.notifier).state = user.copyWith(
                  name: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : user.name,
                  phoneNumber: _phoneController.text.trim(),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('프로필 정보가 저장되었습니다. 메인 화면으로 이동합니다.'),
                    backgroundColor: AppColors.primary,
                  ),
                );
                context.go('/main');
              },
            ),
            const SizedBox(height: 12),
            AppButton(
              text: '앱 메인 화면으로 돌아가기',
              isOutlined: true,
              icon: Icons.home_rounded,
              onPressed: () => context.go('/main'),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '개인정보 및 계정 관리',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '🛡️ 개인정보·보안 보호 적용 현황',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF166534),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '• HTTPS/TLS 전송 암호화 및 평문 HTTP 차단\n'
                          '• 비밀번호 scrypt 단방향 해시 & HMAC 세션 토큰 인증\n'
                          '• 게시글·채팅 민감정보(전화/카드/주민번호) 자동 마스킹',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF15803D), height: 1.45),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (kIsWeb) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.android_rounded, size: 18, color: Color(0xFF15803D)),
                        label: const Text(
                          'Android 앱 (APK) 다운로드',
                          style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold),
                        ),
                        onPressed: () async {
                          final uri = Uri.parse('${ApiService.officialWebUrl}/download.html');
                          final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                          if (!launched) {
                            await launchUrl(uri, mode: LaunchMode.platformDefault);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.system_update_outlined, size: 18, color: AppColors.primary),
                        label: const Text(
                          '앱 업데이트 확인 (현재 v${AppUpdateChecker.currentVersion})',
                          style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => AppUpdateChecker.checkAndPrompt(context, silentIfUpToDate: false),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                      label: const Text('개인정보처리방침 보기'),
                      onPressed: () async {
                        final uri = Uri.parse('${ApiService.officialWebUrl}/privacy.html');
                        final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
                        if (!launched) {
                          await launchUrl(uri, mode: LaunchMode.platformDefault);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text('로그아웃'),
                      onPressed: () {
                        ApiService.instance.clearSession();
                        SessionStore.clearSession();
                        LocalCache.clearSensitive();
                        ref.read(claimsProvider.notifier).clearLocalSession();
                        ref.read(currentUserProvider.notifier).state = const UserEntity(
                          id: 'user-guest',
                          email: 'guest@findy.kr',
                          name: '게스트',
                          trustScore: 100,
                          isAdmin: false,
                        );
                        context.go('/login');
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      icon: const Icon(Icons.delete_forever_outlined, size: 18, color: AppColors.error),
                      label: const Text(
                        '회원 탈퇴 (계정 및 데이터 삭제)',
                        style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            title: const Text('회원 탈퇴 및 데이터 삭제'),
                            content: const Text(
                              '계정 정보와 내가 등록한 분실·습득물, 수령 요청 및 채팅 내역이 영구 삭제되며 복구할 수 없습니다.\n정말 탈퇴하시겠습니까?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('취소'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('영구 삭제', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true || !context.mounted) return;

                        await ApiService.instance.deleteAccount(
                          userId: user.id,
                          email: user.email,
                        );
                        ApiService.instance.clearSession();
                        await SessionStore.clearSession();
                        LocalCache.clearSensitive();
                        ref.read(claimsProvider.notifier).clearLocalSession();
                        ref.read(registeredUsersProvider.notifier).removeUser(user.id);
                        ref.read(currentUserProvider.notifier).state = const UserEntity(
                          id: 'user-guest',
                          email: 'guest@findy.kr',
                          name: '게스트',
                          trustScore: 100,
                          isAdmin: false,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('계정과 관련 데이터가 모두 삭제되었습니다.'),
                          ),
                        );
                        context.go('/login');
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
