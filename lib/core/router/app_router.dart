import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:findy_app/features/admin_notifications/presentation/admin_screens.dart';
import 'package:findy_app/features/auth/presentation/auth_screens.dart';
import 'package:findy_app/features/claim_process/presentation/claim_screens.dart';
import 'package:findy_app/features/home_map/presentation/home_map_screens.dart';
import 'package:findy_app/features/item_registration/presentation/item_register_screens.dart';
import 'package:findy_app/features/matching_search/presentation/matching_screens.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>();

/// GoRouter 기반 중앙 라우팅 설정
final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/login',
  routes: [
    // 1. 인증/프로필
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/profile/edit',
      builder: (context, state) => const ProfileEditScreen(),
    ),

    // 2. 바텀 네비게이션 쉘 (메인 대시보드, 지도, 물건등록, 수령관리, 프로필)
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) {
        return MainNavigationShell(child: child);
      },
      routes: [
        GoRoute(
          path: '/main',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/main/map',
          builder: (context, state) => const MapExploreScreen(),
        ),
        GoRoute(
          path: '/item/register',
          builder: (context, state) => const ItemRegisterScreen(),
        ),
        GoRoute(
          path: '/claims/status',
          builder: (context, state) => const ClaimManagementScreen(),
        ),
        GoRoute(
          path: '/profile/edit',
          builder: (context, state) => const ProfileEditScreen(),
        ),
      ],
    ),


    // 4. 매칭 및 검색
    GoRoute(
      path: '/matching/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? 'item-1';
        return MatchingRecommendScreen(targetItemId: id);
      },
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) => const SearchResultScreen(),
    ),
    GoRoute(
      path: '/item/detail/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? 'item-1';
        return ItemDetailScreen(itemId: id);
      },
    ),

    // 5. 수령 프로세스
    GoRoute(
      path: '/claim/request/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? 'item-1';
        return ClaimRequestScreen(itemId: id);
      },
    ),
    GoRoute(
      path: '/claims/status',
      builder: (context, state) => const ClaimManagementScreen(),
    ),
    GoRoute(
      path: '/claim/verify/:claimId',
      builder: (context, state) {
        final claimId = state.pathParameters['claimId'] ?? 'claim-1';
        return ReturnVerifyScreen(claimId: claimId);
      },
    ),

    // 6. 기타 (알림, 관리자 대시보드)
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationScreen(),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminDashboardScreen(),
    ),
  ],
);
