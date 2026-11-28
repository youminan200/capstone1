import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:dio/dio.dart';

/// GPS 위치 모델
class LocationData {
  final double latitude;
  final double longitude;
  final String addressName;

  const LocationData({
    required this.latitude,
    required this.longitude,
    required this.addressName,
  });
}

/// 위치 서비스 및 GPS 권한 처리 헬퍼
class LocationService {
  LocationService._();

  // 기본 기준 위치
  static const LocationData defaultLocation = LocationData(
    latitude: 36.3504,
    longitude: 127.3845,
    addressName: '대전광역시 서구 둔산동 부근',
  );

  // 사용자가 원터치로 고를 수 있는 대표 지역 프리셋 목록
  static const List<LocationData> popularPresets = [
    LocationData(latitude: 36.3504, longitude: 127.3845, addressName: '대전 서구 둔산동/시청'),
    LocationData(latitude: 36.3622, longitude: 127.3562, addressName: '대전 유성구 봉명동/충남대'),
    LocationData(latitude: 37.4979, longitude: 127.0276, addressName: '서울 강남구 강남역/테헤란로'),
    LocationData(latitude: 37.5563, longitude: 126.9226, addressName: '서울 마포구 홍대입구역'),
    LocationData(latitude: 37.5665, longitude: 126.9780, addressName: '서울 중구 명동/서울시청'),
    LocationData(latitude: 37.5133, longitude: 127.1001, addressName: '서울 송파구 잠실역/롯데월드'),
    LocationData(latitude: 37.3948, longitude: 127.1119, addressName: '경기 성남시 분당구 판교역'),
    LocationData(latitude: 35.1796, longitude: 129.0756, addressName: '부산 해운대/서면 센트럴'),
    LocationData(latitude: 35.8714, longitude: 128.6014, addressName: '대구 동성로/중구'),
    LocationData(latitude: 35.1595, longitude: 126.8526, addressName: '광주 상무지구/서구'),
  ];

  /// 좌표를 바탕으로 실제 도로명/동/건물 주소를 역지오코딩(Reverse Geocoding)하여 반환
  static Future<String> reverseGeocodeAddress(double lat, double lng) async {
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
          headers: {'Accept-Language': 'ko-KR,ko;q=0.9'},
        ),
      );
      final res = await dio.get(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1',
      );
      if (res.statusCode == 200 && res.data != null) {
        final data = res.data is String ? jsonDecode(res.data as String) : res.data;
        final addr = data['address'] as Map<String, dynamic>?;
        if (addr != null) {
          final city = (addr['city'] ?? addr['province'] ?? addr['state'] ?? '').toString();
          final borough = (addr['borough'] ?? addr['county'] ?? addr['city_district'] ?? '').toString();
          final suburb = (addr['suburb'] ?? addr['quarter'] ?? addr['neighbourhood'] ?? addr['village'] ?? '').toString();
          final road = (addr['road'] ?? addr['pedestrian'] ?? '').toString();
          final building = (addr['amenity'] ?? addr['building'] ?? addr['shop'] ?? '').toString();
          final parts = [city, borough, suburb, road, building].where((s) => s.trim().isNotEmpty).toList();
          if (parts.isNotEmpty) {
            return parts.join(' ');
          }
        }
      }
    } catch (_) {}
    return _getApproximateAddress(lat, lng);
  }

  /// 기기의 실제 GPS 현위치를 획득 (실패 시 IP 기반 실제 사용자 위치로 자동 감지)
  static Future<LocationData> getCurrentLocation() async {
    // 1. 하드웨어/브라우저 고정밀 GPS 우선 시도
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }

        if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
          final Position position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 5),
            ),
          );

          final name = await reverseGeocodeAddress(position.latitude, position.longitude);
          return LocationData(
            latitude: position.latitude,
            longitude: position.longitude,
            addressName: name,
          );
        }
      }
    } catch (e) {
      debugPrint('GPS fetch failed or blocked (Safari HTTP etc): $e');
    }

    // 2. 하드웨어 GPS 실패 시 (HTTP 환경의 아이폰 Safari 등), 네트워크 IP 기반 현위치 자동 조회
    try {
      final ipLoc = await _fetchIpLocation();
      if (ipLoc != null) {
        return ipLoc;
      }
    } catch (e) {
      debugPrint('IP location fallback failed: $e');
    }

    // 3. 마지막 수단: 최근 기록 위치 또는 기본값
    try {
      final lastPos = await Geolocator.getLastKnownPosition();
      if (lastPos != null) {
        return LocationData(
          latitude: lastPos.latitude,
          longitude: lastPos.longitude,
          addressName: _getApproximateAddress(lastPos.latitude, lastPos.longitude),
        );
      }
    } catch (_) {}

    return defaultLocation;
  }

  /// IP 기반 자동 위치 감지
  static Future<LocationData?> _fetchIpLocation() async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 4),
        receiveTimeout: const Duration(seconds: 4),
      ),
    );

    try {
      final response = await dio.get('https://ipwho.is/');
      if (response.statusCode == 200) {
        final data = response.data is String ? jsonDecode(response.data as String) : response.data;
        if (data['success'] == true) {
          final double lat = (data['latitude'] as num).toDouble();
          final double lng = (data['longitude'] as num).toDouble();
          final String city = (data['city'] ?? '').toString();
          final String region = (data['region'] ?? '').toString();

          final String name = _formatKoreanRegion(city, region, lat, lng);
          return LocationData(
            latitude: lat,
            longitude: lng,
            addressName: name,
          );
        }
      }
    } catch (e) {
      debugPrint('ipwho.is error: $e');
    }
    return null;
  }

  /// 영문 지역명을 한국어 명칭으로 변환
  static String _formatKoreanRegion(String city, String region, double lat, double lng) {
    final lower = '${city.toLowerCase()} ${region.toLowerCase()}';
    if (lower.contains('daejeon')) {
      return '대전광역시 중심부';
    } else if (lower.contains('seoul')) {
      return '서울특별시 일대';
    } else if (lower.contains('busan')) {
      return '부산광역시 일대';
    } else if (lower.contains('daegu')) {
      return '대구광역시 일대';
    } else if (lower.contains('incheon')) {
      return '인천광역시 일대';
    } else if (lower.contains('gwangju')) {
      return '광주광역시 일대';
    } else if (lower.contains('gyeonggi') || lower.contains('seongnam') || lower.contains('suwon')) {
      return '경기도 $city 일대';
    } else if (city.isNotEmpty) {
      return '$city $region (현재 접속 위치)';
    }
    return _getApproximateAddress(lat, lng);
  }

  /// 좌표를 바탕으로 알기 쉬운 도로/지역명 표시
  static String _getApproximateAddress(double lat, double lng) {
    if ((lat - 36.3504).abs() < 0.1 && (lng - 127.3845).abs() < 0.1) {
      return '대전광역시 서구·유성구 일대';
    } else if ((lat - 37.4979).abs() < 0.05 && (lng - 127.0276).abs() < 0.05) {
      return '서울시 강남구 테헤란로 일대';
    } else if ((lat - 37.5665).abs() < 0.05 && (lng - 126.9780).abs() < 0.05) {
      return '서울시 중구 시청/명동 일대';
    } else if ((lat - 37.3948).abs() < 0.05 && (lng - 127.1119).abs() < 0.05) {
      return '경기도 성남시 분당구 판교역 일대';
    } else if ((lat - 35.1796).abs() < 0.1 && (lng - 129.0756).abs() < 0.1) {
      return '부산광역시 해운대·서면 일대';
    }
    return '현재 위치 (위도: ${lat.toStringAsFixed(3)}, 경도: ${lng.toStringAsFixed(3)})';
  }

  /// 두 지점 간의 거리(미터) 계산
  static double getDistanceBetween(double lat1, double lng1, double lat2, double lng2) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }
}
