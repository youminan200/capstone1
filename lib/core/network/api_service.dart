import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

class ApiAuthException implements Exception {
  final String message;
  final int statusCode;

  ApiAuthException(this.message, {this.statusCode = 401});

  @override
  String toString() => message;
}

class SyncInboxSnapshot {
  final List<ClaimEntity> claims;
  final List<ChatMessageEntity> incomingChats;

  const SyncInboxSnapshot({
    required this.claims,
    required this.incomingChats,
  });
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  String? _sessionToken;
  String? get sessionToken => _sessionToken;
  bool get hasSession => _sessionToken != null && _sessionToken!.isNotEmpty;

  void clearSession() {
    _sessionToken = null;
  }

  /// 저장된 세션 토큰을 복원하고 서버에서 유효성을 검증합니다.
  Future<bool> restoreSession(String token) async {
    if (token.trim().isEmpty) return false;
    _sessionToken = token.trim();
    if (!usesCloudSyncApi) return true;
    try {
      final res = await _dio.get('/api/sync', queryParameters: {'limit': 1});
      if (res.statusCode == 200 && res.data is Map && res.data['authenticated'] == true) {
        return true;
      }
      _sessionToken = null;
      return false;
    } catch (_) {
      // 오프라인일 때는 토큰 유지하여 로컬 세션 복원 가능
      return true;
    }
  }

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

  late final Dio _dio = _createDio();

  Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 8),
        headers: {
          'Content-Type': 'application/json',
        },
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _sessionToken;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
    return dio;
  }

  String _extractErrorMessage(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    return e.message ?? fallback;
  }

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
          final token = response.data['token']?.toString();
          if (token != null && token.isNotEmpty) {
            _sessionToken = token;
          }
          return response.data['user'] as Map<String, dynamic>?;
        }
      } on DioException catch (e) {
        final status = e.response?.statusCode ?? 0;
        if (status == 400 || status == 401 || status == 403 || status == 409 || status == 429) {
          throw ApiAuthException(
            _extractErrorMessage(e, '회원가입 요청이 거부되었습니다.'),
            statusCode: status,
          );
        }
        debugPrint('[ApiService] Vercel register network error: $e');
        throw Exception('서버에 연결할 수 없습니다. 네트워크 상태를 확인해 주세요.');
      }
      return null;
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
        final token = response.data['token']?.toString();
        if (token != null && token.isNotEmpty) {
          _sessionToken = token;
        }
        return response.data['user'] as Map<String, dynamic>?;
      }
    } on DioException catch (e) {
      throw ApiAuthException(
        _extractErrorMessage(e, '회원가입에 실패했습니다.'),
        statusCode: e.response?.statusCode ?? 400,
      );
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
          final token = response.data['token']?.toString();
          if (token != null && token.isNotEmpty) {
            _sessionToken = token;
          }
          return response.data['user'] as Map<String, dynamic>?;
        }
      } on DioException catch (e) {
        final status = e.response?.statusCode ?? 0;
        if (status == 400 || status == 401 || status == 403 || status == 429) {
          throw ApiAuthException(
            _extractErrorMessage(e, '아이디 또는 비밀번호가 일치하지 않습니다.'),
            statusCode: status,
          );
        }
        debugPrint('[ApiService] Vercel login network error: $e');
        throw Exception('서버에 연결할 수 없습니다.');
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
        final token = response.data['token']?.toString();
        if (token != null && token.isNotEmpty) {
          _sessionToken = token;
        }
        return response.data['user'] as Map<String, dynamic>?;
      }
    } on DioException catch (e) {
      throw ApiAuthException(
        _extractErrorMessage(e, '로그인에 실패했습니다.'),
        statusCode: e.response?.statusCode ?? 401,
      );
    } catch (e) {
      throw Exception('로그인 요청 중 오류가 발생했습니다: $e');
    }
    return null;
  }

  /// 회원 탈퇴 (계정 및 사용자 데이터 영구 삭제)
  Future<bool> deleteAccount({required String userId, String? email}) async {
    try {
      if (usesCloudSyncApi) {
        if (!hasSession) {
          debugPrint('[ApiService] Delete account blocked: missing active session token');
          return false;
        }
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
        final ok = response.statusCode == 200 && response.data['success'] == true;
        if (ok) clearSession();
        return ok;
      }
      final response = await _dio.delete('/users/$userId');
      final ok = response.statusCode == 200 && response.data['success'] == true;
      if (ok) clearSession();
      return ok;
    } catch (e) {
      debugPrint('[ApiService] Delete account error: $e');
      return false;
    }
  }

  /// AI 멀티모달(Gemini Vision) 실물 사진 분석
  Future<Map<String, dynamic>?> analyzePhoto({
    required String imageDataUri,
    required String itemType,
    required String categoryHint,
    String? locationHint,
  }) async {
    try {
      final url = usesCloudSyncApi ? '/api/analyze' : '$officialWebUrl/api/analyze';
      final response = await _dio.post(
        url,
        data: {
          'imageDataUri': imageDataUri,
          'itemType': itemType,
          'categoryHint': categoryHint,
          'locationHint': locationHint ?? '',
        },
        options: Options(receiveTimeout: const Duration(seconds: 12)),
      );
      if (response.statusCode == 200 && response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
    } catch (e) {
      debugPrint('[ApiService] Analyze photo fallback: $e');
    }
    return null;
  }

  /// 물품 삭제
  Future<bool> deleteItem(String itemId) async {
    try {
      if (usesCloudSyncApi) {
        if (!hasSession) return false;
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'delete_item',
            'data': {'id': itemId},
          },
        );
        return response.statusCode == 200 && response.data['success'] == true;
      }
      final response = await _dio.delete('/items/$itemId');
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Delete item error: $e');
      return false;
    }
  }

  /// 물품 24시간 상단 부스트 (무료 보상형 광고 시청 또는 플러스)
  Future<int?> boostItem(String itemId) async {
    try {
      if (usesCloudSyncApi) {
        if (!hasSession) return null;
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'boost_item',
            'data': {'id': itemId},
          },
        );
        if (response.statusCode == 200 && response.data['success'] == true) {
          return (response.data['boostedUntil'] as num?)?.toInt();
        }
        return null;
      }
      return DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch;
    } catch (e) {
      debugPrint('[ApiService] Boost item error: $e');
      return null;
    }
  }

  /// 게시글/사용자 신고
  Future<bool> reportItem({
    required String itemId,
    required String targetUserId,
    required String reason,
  }) async {
    try {
      if (usesCloudSyncApi) {
        if (!hasSession) return false;
        final response = await _dio.post(
          '/api/sync',
          data: {
            'kind': 'report',
            'data': {
              'itemId': itemId,
              'targetUserId': targetUserId,
              'reason': reason,
            },
          },
        );
        return response.statusCode == 200 && response.data['success'] == true;
      }
      return true;
    } catch (e) {
      debugPrint('[ApiService] Report item error: $e');
      return false;
    }
  }

  /// 경찰청 LOST112 공공 유실물 실시간 연동 프록시 조회
  Future<Map<String, dynamic>?> fetchLost112Items() async {
    try {
      final url = usesCloudSyncApi ? '/api/lost112' : '$officialWebUrl/api/lost112';
      final response = await _dio.get(url);
      if (response.statusCode == 200 && response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
    } catch (e) {
      debugPrint('[ApiService] LOST112 fetch error: $e');
    }
    return null;
  }

  /// 전체 물품 목록 가져오기 (네트워크 오류/비정상 응답 시 null 반환, 정상 빈 목록은 [] 반환)
  Future<List<LostFoundItemEntity>?> fetchItemsOrNull({
    String? userId,
    int limit = 80,
    int offset = 0,
  }) async {
    try {
      if (usesCloudSyncApi) {
        final response = await _dio.get(
          '/api/sync',
          queryParameters: {'limit': limit, 'offset': offset},
        );
        if (response.statusCode == 200 && response.data is Map) {
          final rawItems = response.data['items'];
          if (rawItems is List) {
            return rawItems
                .whereType<Map<String, dynamic>>()
                .map(LostFoundItemEntity.fromJson)
                .toList();
          }
          return const [];
        }
        return null;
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
    return null;
  }

  /// 전체 물품 목록 가져오기 (페이징 지원)
  Future<List<LostFoundItemEntity>> fetchItems({
    String? userId,
    int limit = 80,
    int offset = 0,
  }) async {
    return await fetchItemsOrNull(userId: userId, limit: limit, offset: offset) ?? [];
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

  /// 실시간 알림용 수령 요청 + 수신 1:1 채팅 스냅샷 조회
  Future<SyncInboxSnapshot?> fetchInboxSnapshot() async {
    try {
      if (usesCloudSyncApi) {
        if (!hasSession) return null;
        final response = await _dio.get('/api/sync');
        if (response.statusCode == 200 && response.data is Map) {
          final rawClaims = response.data['claims'];
          final rawChats = response.data['incomingChats'];
          final claims = rawClaims is List
              ? rawClaims.whereType<Map<String, dynamic>>().map(ClaimEntity.fromJson).toList()
              : <ClaimEntity>[];
          final chats = rawChats is List
              ? rawChats.whereType<Map<String, dynamic>>().map(ChatMessageEntity.fromJson).toList()
              : <ChatMessageEntity>[];
          return SyncInboxSnapshot(claims: claims, incomingChats: chats);
        }
        return null;
      }
      final claims = await fetchClaims();
      return SyncInboxSnapshot(claims: claims, incomingChats: const []);
    } catch (e) {
      debugPrint('[ApiService] Fetch inbox snapshot error: $e');
      return null;
    }
  }

  /// 수령 요청 목록 동기화 조회 (네트워크 오류/미인증 시 null 반환)
  Future<List<ClaimEntity>?> fetchClaimsOrNull() async {
    try {
      if (usesCloudSyncApi) {
        if (!hasSession) return null;
        final response = await _dio.get('/api/sync');
        if (response.statusCode == 200 && response.data is Map) {
          final rawClaims = response.data['claims'];
          if (rawClaims is List) {
            return rawClaims
                .whereType<Map<String, dynamic>>()
                .map(ClaimEntity.fromJson)
                .toList();
          }
          return const [];
        }
        return null;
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
    return null;
  }

  /// 수령 요청 목록 동기화 조회
  Future<List<ClaimEntity>> fetchClaims() async {
    return await fetchClaimsOrNull() ?? [];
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
