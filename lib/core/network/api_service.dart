import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:findy_app/features/shared/domain/entities.dart';

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  /// 실제 배포된 Findy 공식 웹앱 도메인
  static const String officialWebUrl = 'https://findy-1.vercel.app';

  static String get baseUrl {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.contains('vercel.app')) {
        return officialWebUrl;
      }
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
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
      return '$officialWebUrl/#/admin';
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
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
      return false;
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
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
      return {
        'id': id ?? 'user-${DateTime.now().millisecondsSinceEpoch}',
        'username': username,
        'email': email,
      };
    }
    try {
      final response = await _dio.post(
        '/register',
        data: {
          'id': id ?? 'user-${DateTime.now().millisecondsSinceEpoch}',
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
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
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

  /// 전체 물품 목록 가져오기
  Future<List<LostFoundItemEntity>> fetchItems({String? userId}) async {
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
      return [];
    }
    try {
      final response = await _dio.get(
        '/items',
        queryParameters: userId != null ? {'userId': userId} : null,
      );
      if (response.statusCode == 200 && response.data is List) {
        final list = response.data as List;
        return list.map((json) {
          final map = json as Map<String, dynamic>;
          final isFound = (map['type'] ?? 'found') == 'found';
          return LostFoundItemEntity(
            id: map['id']?.toString() ?? 'item-${DateTime.now().millisecondsSinceEpoch}',
            title: map['title']?.toString() ?? map['name']?.toString() ?? '물품',
            description: map['description']?.toString() ?? '',
            type: isFound ? ItemType.found : ItemType.lost,
            status: _parseStatus(map['status']?.toString()),
            category: map['category']?.toString() ?? '기타',
            imageUrl: map['photoUri']?.toString().isNotEmpty == true
                ? map['photoUri'].toString()
                : (map['imageUrl']?.toString().isNotEmpty == true ? map['imageUrl'].toString() : null),
            locationName: map['areaName']?.toString() ?? '위치 미지정',
            latitude: (map['latitude'] as num?)?.toDouble() ?? 36.3504,
            longitude: (map['longitude'] as num?)?.toDouble() ?? 127.3845,
            date: map['timestamp'] != null
                ? DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int)
                : DateTime.now(),
            userId: map['userId']?.toString() ?? 'unknown',
            userName: map['userName']?.toString() ?? '사용자',
            custodyType: _parseCustodyType(map['custodyType']?.toString(), isFound),
            custodyLocation: map['custodyLocation']?.toString() ?? '',
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('[ApiService] Fetch items error: $e');
    }
    return [];
  }

  /// 물품 단건 등록
  Future<bool> createItem(LostFoundItemEntity item) async {
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
      return true;
    }
    try {
      final response = await _dio.post(
        '/items',
        data: {
          'id': item.id,
          'userId': item.userId,
          'userName': item.userName,
          'name': item.title,
          'title': item.title,
          'description': item.description,
          'type': item.type == ItemType.found ? 'found' : 'lost',
          'status': item.status.name,
          'category': item.category,
          'areaName': item.locationName,
          'latitude': item.latitude,
          'longitude': item.longitude,
          'timestamp': item.date.millisecondsSinceEpoch,
          'photoUri': item.imageUrl,
          'isFavorite': false,
          'custodyType': item.custodyType.name,
          'custodyLocation': item.custodyLocation,
        },
      );
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Create item error: $e');
      return false;
    }
  }

  /// 유저 물품 전체 동기화
  Future<bool> syncItems(String userId, List<LostFoundItemEntity> items) async {
    if (kIsWeb && Uri.base.host.contains('vercel.app')) {
      return true;
    }
    try {
      final response = await _dio.post(
        '/items/sync',
        data: {
          'userId': userId,
          'items': items.map((item) => {
            'id': item.id,
            'userName': item.userName,
            'name': item.title,
            'title': item.title,
            'description': item.description,
            'type': item.type == ItemType.found ? 'found' : 'lost',
            'status': item.status.name,
            'category': item.category,
            'areaName': item.locationName,
            'latitude': item.latitude,
            'longitude': item.longitude,
            'timestamp': item.date.millisecondsSinceEpoch,
            'photoUri': item.imageUrl,
            'isFavorite': false,
            'custodyType': item.custodyType.name,
            'custodyLocation': item.custodyLocation,
          }).toList(),
        },
      );
      return response.statusCode == 200 && response.data['success'] == true;
    } catch (e) {
      debugPrint('[ApiService] Sync items error: $e');
      return false;
    }
  }

  static CustodyType _parseCustodyType(String? raw, bool isFound) {
    switch (raw) {
      case 'police':
        return CustodyType.police;
      case 'lostCenter':
        return CustodyType.lostCenter;
      case 'store':
        return CustodyType.store;
      case 'searching':
        return CustodyType.searching;
      case 'finder':
        return CustodyType.finder;
      default:
        return isFound ? CustodyType.finder : CustodyType.searching;
    }
  }

  static ItemStatus _parseStatus(String? status) {
    switch (status) {
      case 'matching':
        return ItemStatus.matching;
      case 'claimed':
        return ItemStatus.claimed;
      case 'completed':
      case 'returned':
        return ItemStatus.returned;
      default:
        return ItemStatus.registered;
    }
  }
}
