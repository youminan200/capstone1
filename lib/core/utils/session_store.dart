import 'dart:convert';
import 'package:findy_app/features/shared/domain/entities.dart';

import 'session_store_mobile.dart'
    if (dart.library.js_interop) 'session_store_web.dart' as impl;

/// 자동 로그인용 크로스 플랫폼(Android SharedPreferences / Web localStorage) 세션 저장소
class SavedSessionData {
  final String token;
  final UserEntity user;

  const SavedSessionData({
    required this.token,
    required this.user,
  });
}

class SessionStore {
  SessionStore._();

  static Future<void> saveSession({
    required String token,
    required UserEntity user,
  }) async {
    if (token.isEmpty) return;
    final payload = jsonEncode({
      'token': token,
      'user': {
        'id': user.id,
        'email': user.email,
        'name': user.name,
        'phoneNumber': user.phoneNumber,
        'trustScore': user.trustScore,
        'isAdmin': user.isAdmin,
      },
    });
    await impl.saveRawSession(payload);
  }

  static Future<SavedSessionData?> readSession() async {
    final raw = await impl.readRawSession();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final token = (decoded['token'] ?? '').toString();
      final u = decoded['user'];
      if (token.isEmpty || u is! Map<String, dynamic>) return null;
      final user = UserEntity(
        id: (u['id'] ?? '').toString(),
        email: (u['email'] ?? '').toString(),
        name: (u['name'] ?? '사용자').toString(),
        phoneNumber: u['phoneNumber']?.toString(),
        trustScore: (u['trustScore'] as num?)?.toInt() ?? 100,
        isAdmin: u['isAdmin'] == true,
      );
      if (user.id.isEmpty) return null;
      return SavedSessionData(token: token, user: user);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearSession() => impl.clearRawSession();
}

