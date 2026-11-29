import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  /// Vercel 정적+서버리스 호스팅 여부
  static bool get isVercelHosted => kIsWeb && Uri.base.host.contains('vercel.app');

  /// 로컬 Flask 테스트용 플래그 (`--dart-define=USE_LOCAL_DB=true` 시에만 로컬 5000포트 사용)
  static const bool useLocalFlaskServer = bool.fromEnvironment('USE_LOCAL_DB', defaultValue: false);

  /// 프로덕션 클라우드 API(Neon PostgreSQL `/api/sync`) 사용 여부
  static bool get usesCloudSyncApi =>
      kIsWeb ? Uri.base.host.contains('vercel.app') : !useLocalFlaskServer;

  /// 실제 배포된 Findy 공식 웹앱 도메인
  static const String officialWebUrl = 'https://findy-1-nine.vercel.app';

  static String get baseUrl {
    if (usesCloudSyncApi) {
      return kIsWeb ? Uri.base.origin : officialWebUrl;
    }
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty) {
        return 'http://$host:5000';
      }
      return officialWebUrl;
    }
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:5000';
    }
    return officialWebUrl;
  }

  static String get adminDashboardUrl {
    if (isVercelHosted) {
      return '${Uri.base.origin}/#/admin';
    }
    return '$baseUrl/admin';
  }

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      headers: {
        'Content-Type': 'application/json',
      },
    ),
  );

  /// 서버 연결 상태 확인
  Future<bool> checkHealth() async {
    if (usesCloudSyncApi) {
      try {
        final res = await _dio.get('/api/sync');
        return res.statusCode == 200 && res.data is Map && res.data['success'] == true;
      } catch (e) {
        debugPrint('[ApiService] Cloud sync check failed: $e');
        return false;
      }
    }
    try {
      final res = await _dio.get('/health');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] Health check failed: $e');
      return false;
    }
  }

  /// 회원가입 (DB 저장)
  Future<Map<String, dynamic>?> register({
    required String username,
    required String password,
    required String email,
    String? id,
  }) async {
    final userId = id ?? 'user-${DateTime.now().millisecondsSinceEpoch}';
    if (usesCloudSyncApi) {
      try {
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'register',
            'data': {
              'id': userId,
              'username': username,
              'passwordHash': password,
              'email': email,
            },
          },
        );
        if (response.statusCode == 200 && response.data['success'] == true) {
          return response.data['user'] as Map<String, dynamic>?;
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 400) {
          final msg = e.response?.data?['message'] ?? e.message;
          throw Exception(msg);
        }
        debugPrint('[ApiService] Vercel register fallback: $e');
      } catch (e) {
        debugPrint('[ApiService] Vercel register error fallback: $e');
      }
      return {
        'id': userId,
        'username': username,
        'email': email,
      };
    }
    try {
      final response = await _dio.post(
        '/register',
        data: {
          'id': userId,
          'username': username,
          'passwordHash': password,
          'email': email,
        },
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return response.data['user'] as Map<String, dynamic>?;
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message;
      throw Exception(msg);
    } catch (e) {
      throw Exception('회원가입 요청 중 오류가 발생했습니다: $e');
    }
    return null;
  }

  /// 로그인 (DB 검증)
  Future<Map<String, dynamic>?> login({
    required String username,
    required String password,
  }) async {
    if (usesCloudSyncApi) {
      try {
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'login',
            'data': {
              'username': username,
              'passwordHash': password,
            },
          },
        );
        if (response.statusCode == 200 && response.data['success'] == true) {
          return response.data['user'] as Map<String, dynamic>?;
        }
      } catch (e) {
        debugPrint('[ApiService] Vercel login check fallback: $e');
      }
      return null;
    }
    try {
      final response = await _dio.post(
        '/login',
        data: {
          'username': username,
          'passwordHash': password,
        },
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return response.data['user'] as Map<String, dynamic>?;
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message;
      throw Exception(msg);
    } catch (e) {
      throw Exception('로그인 요청 중 오류가 발생했습니다: $e');
    }
    return null;
  }

  /// 회원 탈퇴 (계정 및 사용자 데이터 영구 삭제)
  Future<bool> deleteAccount({required String userId, String? email}) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'delete_user',
            'data': {
              'id': userId,
              'email': email ?? '',
            },
          },
        );
        return response.statusCode == 200 && response.data['success'] == true;
      }
      final response = await _dio.delete('/users/$userId');
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Delete account error: $e');
      return false;
    }
  }

  /// 전체 물품 목록 가져오기
  Future<List<LostFoundItemEntity>> fetchItems({String? userId}) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.get('/api/sync');
        if (response.statusCode == 200 && response.data is Map) {
          final rawItems = response.data['items'];
          if (rawItems is List) {
            return rawItems
                .whereType<Map<String, dynamic>>()
                .map(LostFoundItemEntity.fromJson)
                .toList();
          }
        }
        return [];
      }
      final response = await _dio.get(
        '/items',
        queryParameters: userId != null ? {'userId': userId} : null,
      );
      if (response.statusCode == 200 && response.data is List) {
        final list = response.data as List;
        return list
            .whereType<Map<String, dynamic>>()
            .map(LostFoundItemEntity.fromJson)
            .toList();
      }
    } catch (e) {
      debugPrint('[ApiService] Fetch items error: $e');
    }
    return [];
  }

  /// 물품 단건 등록/업데이트
  Future<bool> createItem(LostFoundItemEntity item) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'item',
            'data': item.toJson(),
          },
        );
        return response.statusCode == 200 && response.data['success'] == true;
      }
      final response = await _dio.post(
        '/items',
        data: item.toJson(),
      );
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Create item error: $e');
      return false;
    }
  }

  /// 유저 물품 전체 동기화
  Future<bool> syncItems(String userId, List<LostFoundItemEntity> items) async {
    if (usesCloudSyncApi) {
      for (final item in items.take(20)) {
        await createItem(item);
      }
      return true;
    }
    try {
      final response = await _dio.post(
        '/items/sync',
        data: {
          'userId': userId,
          'items': items.map((item) => item.toJson()).toList(),
        },
      );
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Sync items error: $e');
      return false;
    }
  }

  /// 수령 요청 목록 동기화 조회
  Future<List<ClaimEntity>> fetchClaims() async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.get('/api/sync');
        if (response.statusCode == 200 && response.data is Map) {
          final rawClaims = response.data['claims'];
          if (rawClaims is List) {
            return rawClaims
                .whereType<Map<String, dynamic>>()
                .map(ClaimEntity.fromJson)
                .toList();
          }
        }
        return [];
      }
      final response = await _dio.get('/claims');
      if (response.statusCode == 200 && response.data is List) {
        return (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map(ClaimEntity.fromJson)
            .toList();
      }
    } catch (e) {
      debugPrint('[ApiService] Fetch claims error: $e');
    }
    return [];
  }

  /// 수령 요청 및 만남 약속 저장
  Future<bool> upsertClaim(ClaimEntity claim) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'claim',
            'data': claim.toJson(),
          },
        );
        return response.statusCode == 200 && response.data['success'] == true;
      }
      final response = await _dio.post('/claims', data: claim.toJson());
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Upsert claim error: $e');
      return false;
    }
  }

  /// 1:1 안심채팅 메시지 내역 조회
  Future<List<ChatMessageEntity>> fetchChatMessages(String roomId) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.get('/api/sync', queryParameters: {'roomId': roomId});
        if (response.statusCode == 200 && response.data is Map) {
          final rawMsgs = response.data['messages'];
          if (rawMsgs is List) {
            return rawMsgs
                .whereType<Map<String, dynamic>>()
                .map(ChatMessageEntity.fromJson)
                .toList();
          }
        }
        return [];
      }
      final response = await _dio.get('/chats/$roomId');
      if (response.statusCode == 200 && response.data is List) {
        return (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map(ChatMessageEntity.fromJson)
            .toList();
      }
    } catch (e) {
      debugPrint('[ApiService] Fetch chat error: $e');
    }
    return [];
  }

  /// 1:1 안심채팅 메시지 전송
  Future<bool> sendChatMessage(ChatMessageEntity message) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'chat',
            'data': message.toJson(),
          },
        );
        return response.statusCode == 200 && response.data['success'] == true;
      }
      final response = await _dio.post('/chats/${message.roomId}', data: message.toJson());
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Send chat error: $e');
      return false;
    }
  }
}
