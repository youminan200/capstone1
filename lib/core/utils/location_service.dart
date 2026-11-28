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

/// 위치 서비스 및 전국 지역/GPS 검색 헬퍼
class LocationService {
  LocationService._();

  // 기본 기준 위치
  static const LocationData defaultLocation = LocationData(
    latitude: 36.3504,
    longitude: 127.3845,
    addressName: '대전광역시 서구 둔산동 부근',
  );

  // 대한민국 전국 한눈에 보기 기준 좌표
  static const LocationData koreaCenterLocation = LocationData(
    latitude: 36.35,
    longitude: 127.80,
    addressName: '대한민국 전국 (지도를 확대하면 분실물·보관함 표시)',
  );

  // 전국 사용자가 원터치로 고를 수 있는 주요 지역 프리셋 목록
  static const List<LocationData> popularPresets = [
    LocationData(latitude: 37.4979, longitude: 127.0276, addressName: '서울 강남구 강남역/테헤란로'),
    LocationData(latitude: 37.5563, longitude: 126.9226, addressName: '서울 마포구 홍대입구역'),
    LocationData(latitude: 37.5612, longitude: 126.9852, addressName: '서울 중구 명동/서울역'),
    LocationData(latitude: 37.5133, longitude: 127.1001, addressName: '서울 송파구 잠실역/롯데월드'),
    LocationData(latitude: 37.5216, longitude: 126.9242, addressName: '서울 영등포구 여의도역'),
    LocationData(latitude: 37.3948, longitude: 127.1119, addressName: '경기 성남시 분당구 판교역'),
    LocationData(latitude: 37.2659, longitude: 127.0001, addressName: '경기 수원시 팔달구 수원역'),
    LocationData(latitude: 37.3929, longitude: 126.6348, addressName: '인천 연수구 송도/센트럴파크'),
    LocationData(latitude: 37.4895, longitude: 126.7244, addressName: '인천 부평구 부평역'),
    LocationData(latitude: 36.3504, longitude: 127.3845, addressName: '대전 서구 둔산동/시청역'),
    LocationData(latitude: 36.3622, longitude: 127.3562, addressName: '대전 유성구 궁동/충남대'),
    LocationData(latitude: 36.4856, longitude: 127.2602, addressName: '세종특별자치시 나성동/정부세종청사'),
    LocationData(latitude: 35.1578, longitude: 129.0591, addressName: '부산 부산진구 서면역'),
    LocationData(latitude: 35.1631, longitude: 129.1586, addressName: '부산 해운대구 해운대역'),
    LocationData(latitude: 35.8648, longitude: 128.5933, addressName: '대구 중구 동성로/반월당역'),
    LocationData(latitude: 35.1531, longitude: 126.8495, addressName: '광주 서구 상무지구/상무역'),
    LocationData(latitude: 35.5396, longitude: 129.3389, addressName: '울산 남구 삼산동/터미널'),
    LocationData(latitude: 37.8849, longitude: 127.7171, addressName: '강원 춘천시 춘천역'),
    LocationData(latitude: 37.7636, longitude: 128.8989, addressName: '강원 강릉시 강릉역'),
    LocationData(latitude: 36.6357, longitude: 127.4888, addressName: '충북 청주시 상당구 성안길'),
    LocationData(latitude: 36.7945, longitude: 127.1045, addressName: '충남 천안·아산 천안아산역'),
    LocationData(latitude: 35.8147, longitude: 127.1526, addressName: '전북 전주시 완산구 한옥마을'),
    LocationData(latitude: 34.7530, longitude: 127.7491, addressName: '전남 여수시 여수엑스포역'),
    LocationData(latitude: 36.0568, longitude: 129.3782, addressName: '경북 포항시 북구 영일대'),
    LocationData(latitude: 35.2206, longitude: 128.6836, addressName: '경남 창원시 성산구 상남동'),
    LocationData(latitude: 33.5066, longitude: 126.4929, addressName: '제주 제주시 제주국제공항/시청'),
  ];

  /// 검색어(시/구/동/역/랜드마크)로 전국 어느 지역이든 실제 GPS 좌표 검색
  static Future<LocationData?> searchLocationByQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();

    // 1. 주요 지역 프리셋 즉시 매칭 (가장 빠르고 정확)
    for (final preset in popularPresets) {
      final addrLower = preset.addressName.toLowerCase();
      if (addrLower.contains(lower)) {
        return preset;
      }
      final tokens = lower.split(RegExp(r'\s+')).where((t) => t.length >= 2);
      if (tokens.isNotEmpty && tokens.every((t) => addrLower.contains(t))) {
        return preset;
      }
    }

    // 자주 쓰는 단축 키워드 매핑
    final keywordMap = <String, LocationData>{
      '홍대': popularPresets[1],
      '명동': popularPresets[2],
      '서울역': popularPresets[2],
      '잠실': popularPresets[3],
      '여의도': popularPresets[4],
      '판교': popularPresets[5],
      '분당': popularPresets[5],
      '수원': popularPresets[6],
      '송도': popularPresets[7],
      '부평': popularPresets[8],
      '인천': popularPresets[7],
      '둔산': popularPresets[9],
      '대전시청': popularPresets[9],
      '충남대': popularPresets[10],
      '유성': popularPresets[10],
      '대전': popularPresets[9],
      '세종': popularPresets[11],
      '서면': popularPresets[12],
      '해운대': popularPresets[13],
      '부산': popularPresets[12],
      '동성로': popularPresets[14],
      '대구': popularPresets[14],
      '상무': popularPresets[15],
      '광주': popularPresets[15],
      '울산': popularPresets[16],
      '춘천': popularPresets[17],
      '강릉': popularPresets[18],
      '청주': popularPresets[19],
      '천안': popularPresets[20],
      '아산': popularPresets[20],
      '전주': popularPresets[21],
      '여수': popularPresets[22],
      '포항': popularPresets[23],
      '창원': popularPresets[24],
      '제주': popularPresets[25],
      '강남': popularPresets[0],
      '서울': popularPresets[0],
    };
    for (final entry in keywordMap.entries) {
      if (lower.contains(entry.key)) {
        return entry.value;
      }
    }

    // 2. 그 외 전국 세부 읍/면/동/도로명/역명은 OpenStreetMap Nominatim 지오코딩으로 실시간 조회
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          headers: {'Accept-Language': 'ko-KR,ko;q=0.9'},
        ),
      );
      final res = await dio.get(
        'https://nominatim.openstreetmap.org/search?format=json&countrycodes=kr&limit=1&q=${Uri.encodeComponent(trimmed)}',
      );
      if (res.statusCode == 200) {
        final list = res.data is String ? jsonDecode(res.data as String) : res.data;
        if (list is List && list.isNotEmpty) {
          final first = list.first as Map<String, dynamic>;
          final lat = double.tryParse(first['lat'].toString());
          final lng = double.tryParse(first['lon'].toString());
          if (lat != null && lng != null) {
            final resolvedName = await reverseGeocodeAddress(lat, lng);
            return LocationData(
              latitude: lat,
              longitude: lng,
              addressName: resolvedName.contains('현재 위치') ? trimmed : resolvedName,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Region search fallback failed: $e');
    }

    return null;
  }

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

    try {
      final ipLoc = await _fetchIpLocation();
      if (ipLoc != null) {
        return ipLoc;
      }
    } catch (e) {
      debugPrint('IP location fallback failed: $e');
    }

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

  static String _formatKoreanRegion(String city, String region, double lat, double lng) {
    final lower = '${city.toLowerCase()} ${region.toLowerCase()}';
    if (lower.contains('daejeon')) return '대전광역시 일대';
    if (lower.contains('seoul')) return '서울특별시 일대';
    if (lower.contains('busan')) return '부산광역시 일대';
    if (lower.contains('daegu')) return '대구광역시 일대';
    if (lower.contains('incheon')) return '인천광역시 일대';
    if (lower.contains('gwangju')) return '광주광역시 일대';
    if (lower.contains('ulsan')) return '울산광역시 일대';
    if (lower.contains('sejong')) return '세종특별자치시 일대';
    if (lower.contains('jeju')) return '제주특별자치도 일대';
    if (lower.contains('gyeonggi') || lower.contains('seongnam') || lower.contains('suwon')) {
      return '경기도 $city 일대';
    }
    if (city.isNotEmpty) return '$city $region (현재 접속 위치)';
    return _getApproximateAddress(lat, lng);
  }

  static String _getApproximateAddress(double lat, double lng) {
    for (final preset in popularPresets) {
      if ((lat - preset.latitude).abs() < 0.045 && (lng - preset.longitude).abs() < 0.045) {
        return preset.addressName;
      }
    }
    return '현재 위치 (위도: ${lat.toStringAsFixed(3)}, 경도: ${lng.toStringAsFixed(3)})';
  }

  static double getDistanceBetween(double lat1, double lng1, double lat2, double lng2) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }
}
