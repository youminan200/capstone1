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

/// 1순위 시·도 및 2순위 주변 시·군·구 지역 그룹 모델
class ProvinceRegionGroup {
  final String code;
  final String label;
  final String shortLabel;
  final LocationData center;
  final List<LocationData> subRegions;

  const ProvinceRegionGroup({
    required this.code,
    required this.label,
    required this.shortLabel,
    required this.center,
    required this.subRegions,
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
    addressName: '대한민국 전지역 (시·도 및 지도를 확대하면 분실물·보관함 표시)',
  );

  /// 1순위(전지역 / 17개 시·도) -> 2순위(각 시·도별 주변 지역) 계층 데이터
  static const List<ProvinceRegionGroup> provinceGroups = [
    ProvinceRegionGroup(
      code: 'ALL',
      label: '🇰🇷 전지역',
      shortLabel: '전지역',
      center: koreaCenterLocation,
      subRegions: [],
    ),
    ProvinceRegionGroup(
      code: '서울',
      label: '서울특별시',
      shortLabel: '서울',
      center: LocationData(latitude: 37.5400, longitude: 126.9900, addressName: '서울특별시 주요 권역'),
      subRegions: [
        LocationData(latitude: 37.4979, longitude: 127.0276, addressName: '서울 강남구 강남역/테헤란로'),
        LocationData(latitude: 37.5563, longitude: 126.9226, addressName: '서울 마포구 홍대입구역'),
        LocationData(latitude: 37.5612, longitude: 126.9852, addressName: '서울 중구 명동/서울역'),
        LocationData(latitude: 37.5133, longitude: 127.1001, addressName: '서울 송파구 잠실역/롯데월드'),
        LocationData(latitude: 37.5216, longitude: 126.9242, addressName: '서울 영등포구 여의도역'),
        LocationData(latitude: 37.5404, longitude: 127.0692, addressName: '서울 광진구 건대입구역'),
      ],
    ),
    ProvinceRegionGroup(
      code: '경기',
      label: '경기도',
      shortLabel: '경기',
      center: LocationData(latitude: 37.3948, longitude: 127.1119, addressName: '경기도 주요 권역'),
      subRegions: [
        LocationData(latitude: 37.3948, longitude: 127.1119, addressName: '경기 성남시 분당구 판교역'),
        LocationData(latitude: 37.2659, longitude: 127.0001, addressName: '경기 수원시 팔달구 수원역'),
        LocationData(latitude: 37.6594, longitude: 126.7734, addressName: '경기 고양시 일산 정발산역'),
        LocationData(latitude: 37.4841, longitude: 126.7827, addressName: '경기 부천시 부천역'),
        LocationData(latitude: 37.2411, longitude: 127.1776, addressName: '경기 용인시 처인구/수지'),
        LocationData(latitude: 36.9921, longitude: 127.1129, addressName: '경기 평택시 평택역'),
      ],
    ),
    ProvinceRegionGroup(
      code: '인천',
      label: '인천광역시',
      shortLabel: '인천',
      center: LocationData(latitude: 37.4563, longitude: 126.7052, addressName: '인천광역시 주요 권역'),
      subRegions: [
        LocationData(latitude: 37.3929, longitude: 126.6348, addressName: '인천 연수구 송도/센트럴파크'),
        LocationData(latitude: 37.4895, longitude: 126.7244, addressName: '인천 부평구 부평역'),
        LocationData(latitude: 37.4485, longitude: 126.4512, addressName: '인천 중구 인천국제공항'),
        LocationData(latitude: 37.4475, longitude: 126.7013, addressName: '인천 남동구 구월동/시청'),
      ],
    ),
    ProvinceRegionGroup(
      code: '대전',
      label: '대전광역시',
      shortLabel: '대전',
      center: LocationData(latitude: 36.3504, longitude: 127.3845, addressName: '대전광역시 주요 권역'),
      subRegions: [
        LocationData(latitude: 36.3504, longitude: 127.3845, addressName: '대전 서구 둔산동/시청역'),
        LocationData(latitude: 36.3622, longitude: 127.3562, addressName: '대전 유성구 궁동/충남대'),
        LocationData(latitude: 36.3325, longitude: 127.4342, addressName: '대전 동구 대전역 KTX'),
      ],
    ),
    ProvinceRegionGroup(
      code: '세종',
      label: '세종특별자치시',
      shortLabel: '세종',
      center: LocationData(latitude: 36.4856, longitude: 127.2602, addressName: '세종특별자치시 주요 권역'),
      subRegions: [
        LocationData(latitude: 36.4856, longitude: 127.2602, addressName: '세종 나성동/정부세종청사'),
        LocationData(latitude: 36.6014, longitude: 127.2962, addressName: '세종 조치원읍 조치원역'),
      ],
    ),
    ProvinceRegionGroup(
      code: '부산',
      label: '부산광역시',
      shortLabel: '부산',
      center: LocationData(latitude: 35.1578, longitude: 129.0591, addressName: '부산광역시 주요 권역'),
      subRegions: [
        LocationData(latitude: 35.1578, longitude: 129.0591, addressName: '부산 부산진구 서면역'),
        LocationData(latitude: 35.1631, longitude: 129.1586, addressName: '부산 해운대구 해운대역'),
        LocationData(latitude: 35.1152, longitude: 129.0422, addressName: '부산 동구 부산역 KTX'),
        LocationData(latitude: 35.1532, longitude: 129.1186, addressName: '부산 수영구 광안리해수욕장'),
      ],
    ),
    ProvinceRegionGroup(
      code: '대구',
      label: '대구광역시',
      shortLabel: '대구',
      center: LocationData(latitude: 35.8648, longitude: 128.5933, addressName: '대구광역시 주요 권역'),
      subRegions: [
        LocationData(latitude: 35.8648, longitude: 128.5933, addressName: '대구 중구 동성로/반월당역'),
        LocationData(latitude: 35.8774, longitude: 128.6285, addressName: '대구 동구 동대구역'),
        LocationData(latitude: 35.8276, longitude: 128.6177, addressName: '대구 수성구 수성못/범어'),
      ],
    ),
    ProvinceRegionGroup(
      code: '광주',
      label: '광주광역시',
      shortLabel: '광주',
      center: LocationData(latitude: 35.1531, longitude: 126.8495, addressName: '광주광역시 주요 권역'),
      subRegions: [
        LocationData(latitude: 35.1531, longitude: 126.8495, addressName: '광주 서구 상무지구/상무역'),
        LocationData(latitude: 35.1376, longitude: 126.7910, addressName: '광주 광산구 광주송정역 KTX'),
        LocationData(latitude: 35.1476, longitude: 126.9173, addressName: '광주 동구 충장로/금남로'),
      ],
    ),
    ProvinceRegionGroup(
      code: '울산',
      label: '울산광역시',
      shortLabel: '울산',
      center: LocationData(latitude: 35.5396, longitude: 129.3389, addressName: '울산광역시 주요 권역'),
      subRegions: [
        LocationData(latitude: 35.5396, longitude: 129.3389, addressName: '울산 남구 삼산동/터미널'),
        LocationData(latitude: 35.5515, longitude: 129.1386, addressName: '울산 울주군 울산역 KTX'),
        LocationData(latitude: 35.5453, longitude: 129.3001, addressName: '울산 중구 태화강/성남동'),
      ],
    ),
    ProvinceRegionGroup(
      code: '강원',
      label: '강원도',
      shortLabel: '강원',
      center: LocationData(latitude: 37.5500, longitude: 128.2500, addressName: '강원도 주요 권역 (원주·춘천·강릉·동해·삼척·태백)'),
      subRegions: [
        LocationData(latitude: 37.3422, longitude: 127.9202, addressName: '강원 원주시 원주역/단계동'),
        LocationData(latitude: 37.8849, longitude: 127.7171, addressName: '강원 춘천시 춘천역/명동'),
        LocationData(latitude: 37.7636, longitude: 128.8989, addressName: '강원 강릉시 강릉역 KTX'),
        LocationData(latitude: 37.5247, longitude: 129.1143, addressName: '강원 동해시 동해역/천곡동'),
        LocationData(latitude: 37.4499, longitude: 129.1653, addressName: '강원 삼척시 삼척해변/터미널'),
        LocationData(latitude: 37.1641, longitude: 128.9856, addressName: '강원 태백시 태백역/황지동'),
        LocationData(latitude: 38.2070, longitude: 128.5918, addressName: '강원 속초시 중앙시장/터미널'),
      ],
    ),
    ProvinceRegionGroup(
      code: '충북',
      label: '충청북도',
      shortLabel: '충북',
      center: LocationData(latitude: 36.8500, longitude: 127.7800, addressName: '충청북도 주요 권역 (청주·제천·충주)'),
      subRegions: [
        LocationData(latitude: 36.6357, longitude: 127.4888, addressName: '충북 청주시 상당구 성안길/시청'),
        LocationData(latitude: 37.1326, longitude: 128.1909, addressName: '충북 제천시 제천역 KTX/의림지'),
        LocationData(latitude: 36.9910, longitude: 127.9259, addressName: '충북 충주시 충주역/연수동'),
      ],
    ),
    ProvinceRegionGroup(
      code: '충남',
      label: '충청남도',
      shortLabel: '충남',
      center: LocationData(latitude: 36.6500, longitude: 126.9000, addressName: '충청남도 주요 권역 (천안·아산·공주·서산)'),
      subRegions: [
        LocationData(latitude: 36.7945, longitude: 127.1045, addressName: '충남 천안·아산 천안아산역'),
        LocationData(latitude: 36.4465, longitude: 127.1190, addressName: '충남 공주시 공주터미널/중동'),
        LocationData(latitude: 36.7845, longitude: 126.4503, addressName: '충남 서산시 서산터미널/호수공원'),
        LocationData(latitude: 36.3335, longitude: 126.6129, addressName: '충남 보령시 대천역/시청'),
      ],
    ),
    ProvinceRegionGroup(
      code: '전북',
      label: '전북(전라북도)',
      shortLabel: '전북',
      center: LocationData(latitude: 35.8147, longitude: 127.1526, addressName: '전라북도 주요 권역 (전주·군산·익산·정읍·남원)'),
      subRegions: [
        LocationData(latitude: 35.8147, longitude: 127.1526, addressName: '전북 전주시 완산구 한옥마을/전주역'),
        LocationData(latitude: 35.9676, longitude: 126.7368, addressName: '전북 군산시 군산역/은파호수'),
        LocationData(latitude: 35.9403, longitude: 126.9465, addressName: '전북 익산시 익산역 KTX'),
        LocationData(latitude: 35.5754, longitude: 126.8427, addressName: '전북 정읍시 정읍역 KTX'),
        LocationData(latitude: 35.4114, longitude: 127.3612, addressName: '전북 남원시 남원역/광한루'),
        LocationData(latitude: 35.8035, longitude: 126.8806, addressName: '전북 김제시 김제역/시청'),
        LocationData(latitude: 35.8295, longitude: 127.0604, addressName: '전북 완주군 삼례/전북혁신도시'),
        LocationData(latitude: 35.7317, longitude: 126.7330, addressName: '전북 부안군 부안터미널/변산'),
        LocationData(latitude: 35.4358, longitude: 126.7019, addressName: '전북 고창군 고창읍성/터미널'),
      ],
    ),
    ProvinceRegionGroup(
      code: '전남',
      label: '전라남도',
      shortLabel: '전남',
      center: LocationData(latitude: 34.8800, longitude: 127.1000, addressName: '전라남도 주요 권역 (여수·순천·목포·나주)'),
      subRegions: [
        LocationData(latitude: 34.7530, longitude: 127.7491, addressName: '전남 여수시 여수엑스포역'),
        LocationData(latitude: 34.9457, longitude: 127.5030, addressName: '전남 순천시 순천역 KTX'),
        LocationData(latitude: 34.7913, longitude: 126.3866, addressName: '전남 목포시 목포역 KTX'),
        LocationData(latitude: 35.0158, longitude: 126.7108, addressName: '전남 나주시 나주혁신도시'),
      ],
    ),
    ProvinceRegionGroup(
      code: '경북',
      label: '경북(경상북도)',
      shortLabel: '경북',
      center: LocationData(latitude: 36.4500, longitude: 128.7000, addressName: '경상북도 주요 권역 (안동·영주·구미·포항·울진·문경)'),
      subRegions: [
        LocationData(latitude: 36.5684, longitude: 128.7294, addressName: '경북 안동시 안동역/원도심'),
        LocationData(latitude: 36.8057, longitude: 128.6240, addressName: '경북 영주시 영주역 KTX'),
        LocationData(latitude: 36.5865, longitude: 128.1868, addressName: '경북 문경시 점촌/문경새재'),
        LocationData(latitude: 36.4109, longitude: 128.1591, addressName: '경북 상주시 상주역/터미널'),
        LocationData(latitude: 36.1195, longitude: 128.3446, addressName: '경북 구미시 구미역/인동'),
        LocationData(latitude: 36.1398, longitude: 128.1136, addressName: '경북 김천시 김천구미역 KTX'),
        LocationData(latitude: 35.9955, longitude: 128.4017, addressName: '경북 칠곡군 왜관역/석적'),
        LocationData(latitude: 36.0568, longitude: 129.3782, addressName: '경북 포항시 북구 포항역/영일대'),
        LocationData(latitude: 36.4151, longitude: 129.3653, addressName: '경북 영덕군 영덕역/강구항'),
        LocationData(latitude: 36.9931, longitude: 129.4004, addressName: '경북 울진군 울진터미널/죽변'),
        LocationData(latitude: 35.8376, longitude: 129.2106, addressName: '경북 경주시 경주역/황리단길'),
        LocationData(latitude: 35.8251, longitude: 128.7415, addressName: '경북 경산시 경산역/영남대'),
      ],
    ),
    ProvinceRegionGroup(
      code: '경남',
      label: '경상남도',
      shortLabel: '경남',
      center: LocationData(latitude: 35.2206, longitude: 128.6836, addressName: '경상남도 주요 권역 (창원·진주·김해·거제·통영)'),
      subRegions: [
        LocationData(latitude: 35.2206, longitude: 128.6836, addressName: '경남 창원시 성산구 상남동/중앙역'),
        LocationData(latitude: 35.1800, longitude: 128.1076, addressName: '경남 진주시 진주역/혁신도시'),
        LocationData(latitude: 35.2285, longitude: 128.8894, addressName: '경남 김해시 수로왕릉역/내외동'),
        LocationData(latitude: 34.8806, longitude: 128.6211, addressName: '경남 거제시 고현터미널'),
        LocationData(latitude: 34.8544, longitude: 128.4332, addressName: '경남 통영시 강구안/터미널'),
      ],
    ),
    ProvinceRegionGroup(
      code: '제주',
      label: '제주특별자치도',
      shortLabel: '제주',
      center: LocationData(latitude: 33.4996, longitude: 126.5312, addressName: '제주특별자치도 주요 권역 (제주시·서귀포)'),
      subRegions: [
        LocationData(latitude: 33.5066, longitude: 126.4929, addressName: '제주 제주시 제주국제공항/시청'),
        LocationData(latitude: 33.2541, longitude: 126.5601, addressName: '제주 서귀포시 올레시장/중문'),
      ],
    ),
  ];

  /// 모든 2순위 세부 지역 목록
  static List<LocationData> get allSubRegions =>
      provinceGroups.expand((group) => group.subRegions).toList();

  /// 입력어 또는 주소에서 1순위 시·도 코드 추출
  static String findProvinceCode(String queryOrAddress) {
    final normalized = queryOrAddress.trim().toLowerCase();
    if (normalized.isEmpty ||
        normalized == '전지역' ||
        normalized == '전국' ||
        normalized.contains('대한민국')) {
      return 'ALL';
    }
    const aliases = <String, String>{
      '전라북도': '전북',
      '전북특별자치도': '전북',
      '경상북도': '경북',
      '강원도': '강원',
      '강원특별자치도': '강원',
      '충청북도': '충북',
      '충청남도': '충남',
      '전라남도': '전남',
      '경상남도': '경남',
      '제주도': '제주',
      '제주특별자치도': '제주',
      '서울특별시': '서울',
      '경기도': '경기',
      '인천광역시': '인천',
      '대전광역시': '대전',
      '세종특별자치시': '세종',
      '부산광역시': '부산',
      '대구광역시': '대구',
      '광주광역시': '광주',
      '울산광역시': '울산',
    };
    for (final entry in aliases.entries) {
      if (normalized.contains(entry.key)) return entry.value;
    }
    for (final group in provinceGroups) {
      if (group.code == 'ALL') continue;
      if (normalized.startsWith(group.code.toLowerCase()) ||
          normalized.contains(group.code.toLowerCase()) ||
          normalized.contains(group.label.toLowerCase())) {
        return group.code;
      }
      for (final sub in group.subRegions) {
        final tokens = sub.addressName
            .toLowerCase()
            .split(RegExp(r'[\s/·,]+'))
            .where((t) => t.length >= 2);
        for (final t in tokens) {
          if (t != group.code.toLowerCase() && normalized.contains(t)) {
            return group.code;
          }
        }
      }
    }
    return 'ALL';
  }

  static ProvinceRegionGroup getProvinceGroup(String code) {
    return provinceGroups.where((g) => g.code == code).firstOrNull ??
        provinceGroups.first;
  }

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
    LocationData(latitude: 37.3422, longitude: 127.9202, addressName: '강원 원주시 원주역/단계동'),
    LocationData(latitude: 37.8849, longitude: 127.7171, addressName: '강원 춘천시 춘천역/명동'),
    LocationData(latitude: 37.7636, longitude: 128.8989, addressName: '강원 강릉시 강릉역 KTX'),
    LocationData(latitude: 37.5247, longitude: 129.1143, addressName: '강원 동해시 동해역/천곡동'),
    LocationData(latitude: 37.4499, longitude: 129.1653, addressName: '강원 삼척시 삼척해변/터미널'),
    LocationData(latitude: 37.1641, longitude: 128.9856, addressName: '강원 태백시 태백역/황지동'),
    LocationData(latitude: 36.6357, longitude: 127.4888, addressName: '충북 청주시 상당구 성안길/시청'),
    LocationData(latitude: 37.1326, longitude: 128.1909, addressName: '충북 제천시 제천역 KTX/의림지'),
    LocationData(latitude: 36.7945, longitude: 127.1045, addressName: '충남 천안·아산 천안아산역'),
    LocationData(latitude: 35.8147, longitude: 127.1526, addressName: '전북 전주시 완산구 한옥마을/전주역'),
    LocationData(latitude: 35.9676, longitude: 126.7368, addressName: '전북 군산시 군산역/은파호수'),
    LocationData(latitude: 35.9403, longitude: 126.9465, addressName: '전북 익산시 익산역 KTX'),
    LocationData(latitude: 34.7530, longitude: 127.7491, addressName: '전남 여수시 여수엑스포역'),
    LocationData(latitude: 36.5684, longitude: 128.7294, addressName: '경북 안동시 안동역/원도심'),
    LocationData(latitude: 36.8057, longitude: 128.6240, addressName: '경북 영주시 영주역 KTX'),
    LocationData(latitude: 36.5865, longitude: 128.1868, addressName: '경북 문경시 점촌/문경새재'),
    LocationData(latitude: 36.4109, longitude: 128.1591, addressName: '경북 상주시 상주역/터미널'),
    LocationData(latitude: 36.1195, longitude: 128.3446, addressName: '경북 구미시 구미역/인동'),
    LocationData(latitude: 36.1398, longitude: 128.1136, addressName: '경북 김천시 김천구미역 KTX'),
    LocationData(latitude: 35.9955, longitude: 128.4017, addressName: '경북 칠곡군 왜관역/석적'),
    LocationData(latitude: 36.0568, longitude: 129.3782, addressName: '경북 포항시 북구 포항역/영일대'),
    LocationData(latitude: 36.4151, longitude: 129.3653, addressName: '경북 영덕군 영덕역/강구항'),
    LocationData(latitude: 36.9931, longitude: 129.4004, addressName: '경북 울진군 울진터미널/죽변'),
    LocationData(latitude: 35.2206, longitude: 128.6836, addressName: '경남 창원시 성산구 상남동/중앙역'),
    LocationData(latitude: 33.5066, longitude: 126.4929, addressName: '제주 제주시 제주국제공항/시청'),
  ];

  /// 검색어(전지역/시·도/시·군·구/동/역/랜드마크)로 전국 어느 지역이든 실제 GPS 좌표 검색
  static Future<LocationData?> searchLocationByQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();

    if (lower == '전지역' || lower == '전국' || lower.contains('대한민국')) {
      return koreaCenterLocation;
    }

    // 1. 시·도 정식 명칭 직접 입력 시 해당 1순위 시·도 대표 권역 반환
    final provinceExact = <String, String>{
      '전라북도': '전북',
      '전북특별자치도': '전북',
      '전북': '전북',
      '경상북도': '경북',
      '경북': '경북',
      '강원도': '강원',
      '강원특별자치도': '강원',
      '강원': '강원',
      '충청북도': '충북',
      '충북': '충북',
      '충청남도': '충남',
      '충남': '충남',
      '전라남도': '전남',
      '전남': '전남',
      '경상남도': '경남',
      '경남': '경남',
    };
    if (provinceExact.containsKey(lower)) {
      return getProvinceGroup(provinceExact[lower]!).center;
    }

    // 2. 2순위 전체 세부 지역 + 주요 프리셋 즉시 매칭
    final candidates = <LocationData>[...allSubRegions, ...popularPresets];
    for (final loc in candidates) {
      final addrLower = loc.addressName.toLowerCase();
      if (addrLower.contains(lower)) {
        return loc;
      }
      final tokens = lower.split(RegExp(r'\s+')).where((t) => t.length >= 2);
      if (tokens.isNotEmpty && tokens.every((t) => addrLower.contains(t))) {
        return loc;
      }
    }

    // 자주 쓰는 단축 키워드 매핑
    final keywordMap = <String, LocationData>{
      '홍대': provinceGroups[1].subRegions[1],
      '명동': provinceGroups[1].subRegions[2],
      '서울역': provinceGroups[1].subRegions[2],
      '잠실': provinceGroups[1].subRegions[3],
      '여의도': provinceGroups[1].subRegions[4],
      '건대': provinceGroups[1].subRegions[5],
      '판교': provinceGroups[2].subRegions[0],
      '분당': provinceGroups[2].subRegions[0],
      '수원': provinceGroups[2].subRegions[1],
      '일산': provinceGroups[2].subRegions[2],
      '부천': provinceGroups[2].subRegions[3],
      '용인': provinceGroups[2].subRegions[4],
      '평택': provinceGroups[2].subRegions[5],
      '송도': provinceGroups[3].subRegions[0],
      '부평': provinceGroups[3].subRegions[1],
      '인천공항': provinceGroups[3].subRegions[2],
      '인천': provinceGroups[3].subRegions[0],
      '둔산': provinceGroups[4].subRegions[0],
      '대전시청': provinceGroups[4].subRegions[0],
      '충남대': provinceGroups[4].subRegions[1],
      '유성': provinceGroups[4].subRegions[1],
      '대전역': provinceGroups[4].subRegions[2],
      '대전': provinceGroups[4].subRegions[0],
      '세종': provinceGroups[5].subRegions[0],
      '서면': provinceGroups[6].subRegions[0],
      '해운대': provinceGroups[6].subRegions[1],
      '부산역': provinceGroups[6].subRegions[2],
      '광안리': provinceGroups[6].subRegions[3],
      '부산': provinceGroups[6].subRegions[0],
      '동성로': provinceGroups[7].subRegions[0],
      '동대구': provinceGroups[7].subRegions[1],
      '대구': provinceGroups[7].subRegions[0],
      '상무': provinceGroups[8].subRegions[0],
      '송정': provinceGroups[8].subRegions[1],
      '충장로': provinceGroups[8].subRegions[2],
      '광주': provinceGroups[8].subRegions[0],
      '울산': provinceGroups[9].subRegions[0],
      '원주': provinceGroups[10].subRegions[0],
      '춘천': provinceGroups[10].subRegions[1],
      '강릉': provinceGroups[10].subRegions[2],
      '동해': provinceGroups[10].subRegions[3],
      '삼척': provinceGroups[10].subRegions[4],
      '태백': provinceGroups[10].subRegions[5],
      '속초': provinceGroups[10].subRegions[6],
      '청주': provinceGroups[11].subRegions[0],
      '제천': provinceGroups[11].subRegions[1],
      '충주': provinceGroups[11].subRegions[2],
      '천안': provinceGroups[12].subRegions[0],
      '아산': provinceGroups[12].subRegions[0],
      '공주': provinceGroups[12].subRegions[1],
      '서산': provinceGroups[12].subRegions[2],
      '보령': provinceGroups[12].subRegions[3],
      '대천': provinceGroups[12].subRegions[3],
      '전주': provinceGroups[13].subRegions[0],
      '군산': provinceGroups[13].subRegions[1],
      '익산': provinceGroups[13].subRegions[2],
      '정읍': provinceGroups[13].subRegions[3],
      '남원': provinceGroups[13].subRegions[4],
      '김제': provinceGroups[13].subRegions[5],
      '완주': provinceGroups[13].subRegions[6],
      '부안': provinceGroups[13].subRegions[7],
      '고창': provinceGroups[13].subRegions[8],
      '여수': provinceGroups[14].subRegions[0],
      '순천': provinceGroups[14].subRegions[1],
      '목포': provinceGroups[14].subRegions[2],
      '나주': provinceGroups[14].subRegions[3],
      '안동': provinceGroups[15].subRegions[0],
      '영주': provinceGroups[15].subRegions[1],
      '문경': provinceGroups[15].subRegions[2],
      '상주': provinceGroups[15].subRegions[3],
      '구미': provinceGroups[15].subRegions[4],
      '김천': provinceGroups[15].subRegions[5],
      '칠곡': provinceGroups[15].subRegions[6],
      '왜관': provinceGroups[15].subRegions[6],
      '포항': provinceGroups[15].subRegions[7],
      '영덕': provinceGroups[15].subRegions[8],
      '울진': provinceGroups[15].subRegions[9],
      '경주': provinceGroups[15].subRegions[10],
      '경산': provinceGroups[15].subRegions[11],
      '창원': provinceGroups[16].subRegions[0],
      '진주': provinceGroups[16].subRegions[1],
      '김해': provinceGroups[16].subRegions[2],
      '거제': provinceGroups[16].subRegions[3],
      '통영': provinceGroups[16].subRegions[4],
      '서귀포': provinceGroups[17].subRegions[1],
      '제주': provinceGroups[17].subRegions[0],
      '강남': provinceGroups[1].subRegions[0],
      '서울': provinceGroups[1].subRegions[0],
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

  static Future<LocationData>? _inFlightLocation;

  /// 기기의 실제 GPS 현위치를 획득 (실패 시 IP 기반 실제 사용자 위치로 자동 감지)
  static Future<LocationData> getCurrentLocation() {
    final existing = _inFlightLocation;
    if (existing != null) return existing;

    final future = _resolveCurrentLocation()
        .timeout(const Duration(seconds: 7), onTimeout: () => defaultLocation)
        .whenComplete(() {
      _inFlightLocation = null;
    });
    _inFlightLocation = future;
    return future;
  }

  static Future<LocationData> _resolveCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled()
          .timeout(const Duration(seconds: 2), onTimeout: () => false);
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission()
            .timeout(const Duration(seconds: 2), onTimeout: () => LocationPermission.denied);
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission()
              .timeout(const Duration(seconds: 3), onTimeout: () => LocationPermission.denied);
        }

        if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
          final Position position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 4),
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
      final lastPos = await Geolocator.getLastKnownPosition()
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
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
    if (lower.contains('jeonbuk') || lower.contains('jeonju') || lower.contains('iksan') || lower.contains('gunsan')) {
      return '전북특별자치도 일대';
    }
    if (lower.contains('gyeongbuk') || lower.contains('andong') || lower.contains('gumi') || lower.contains('pohang')) {
      return '경상북도 일대';
    }
    if (lower.contains('gangwon') || lower.contains('wonju') || lower.contains('chuncheon') || lower.contains('gangneung')) {
      return '강원특별자치도 일대';
    }
    if (lower.contains('chungbuk') || lower.contains('cheongju') || lower.contains('jecheon')) {
      return '충청북도 일대';
    }
    if (lower.contains('gyeonggi') || lower.contains('seongnam') || lower.contains('suwon')) {
      return '경기도 $city 일대';
    }
    if (city.isNotEmpty) return '$city $region (현재 접속 위치)';
    return _getApproximateAddress(lat, lng);
  }

  static String _getApproximateAddress(double lat, double lng) {
    for (final sub in allSubRegions) {
      if ((lat - sub.latitude).abs() < 0.045 && (lng - sub.longitude).abs() < 0.045) {
        return sub.addressName;
      }
    }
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
