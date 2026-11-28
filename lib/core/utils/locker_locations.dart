/// Findy 스마트 보관함 및 연동 유실물 보관센터 위치 모델
class StorageLockerEntity {
  final String id;
  final String name;
  final String category; // '스마트 보관함', '유실물 보관센터', '경찰서·지구대 보관함'
  final String address;
  final double latitude;
  final double longitude;
  final String operatingHours;
  final String availableSlots;
  final String phone;
  final String iconEmoji; // '🔐', '🏛️', '🚓'
  final String colorHex;  // '#0284C7', '#7C3AED', '#15803D'

  const StorageLockerEntity({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.operatingHours,
    required this.availableSlots,
    required this.phone,
    required this.iconEmoji,
    required this.colorHex,
  });
}

/// Findy 공식 보관함 · 유실물 센터 위치 데이터
class StorageLockerData {
  StorageLockerData._();

  static const List<StorageLockerEntity> defaultLockers = [
    StorageLockerEntity(
      id: 'locker-dj-1',
      name: '시청역 1호선 유실물 보관함',
      category: '유실물 보관센터',
      address: '대전 서구 둔산동 대전도시철도 1호선 시청역 역무실 앞',
      latitude: 36.3510,
      longitude: 127.3862,
      operatingHours: '05:30 ~ 24:00 (역무실 운영)',
      availableSlots: '12칸 사용가능',
      phone: '042-539-3114',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-dj-2',
      name: '탄방역 4번출구 Findy 스마트 보관함',
      category: '스마트 보관함',
      address: '대전 서구 탄방동 탄방역 4번 출구 스마트 로커 존',
      latitude: 36.3458,
      longitude: 127.3834,
      operatingHours: '24시간 무인 운영',
      availableSlots: '8칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-dj-3',
      name: '둔산지구대 분실물 안심 보관함',
      category: '경찰서·지구대 보관함',
      address: '대전 서구 둔산동 정부청사역 인근 둔산지구대',
      latitude: 36.3568,
      longitude: 127.3796,
      operatingHours: '24시간 경찰관 상주 · 상시 접수',
      availableSlots: '상시 접수',
      phone: '042-488-0112',
      iconEmoji: '🚓',
      colorHex: '#15803D',
    ),
    StorageLockerEntity(
      id: 'locker-dj-4',
      name: '타임월드 앞 Findy 스마트 무인보관함',
      category: '스마트 보관함',
      address: '대전 서구 둔산동 갤러리아 타임월드 정문 횡단보도 앞',
      latitude: 36.3529,
      longitude: 127.3770,
      operatingHours: '24시간 무인 운영',
      availableSlots: '15칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-dj-5',
      name: '충남대 정문·유성지구대 안심 보관함',
      category: '경찰서·지구대 보관함',
      address: '대전 유성구 궁동 충남대학교 정문 앞 유성지구대',
      latitude: 36.3627,
      longitude: 127.3472,
      operatingHours: '24시간 운영',
      availableSlots: '10칸 사용가능',
      phone: '042-822-0112',
      iconEmoji: '🚓',
      colorHex: '#15803D',
    ),
    StorageLockerEntity(
      id: 'locker-seoul-1',
      name: '강남역 10번출구 스마트 보관함',
      category: '스마트 보관함',
      address: '서울 서초구 강남대로 지하철 2호선 강남역 10번 출구 앞',
      latitude: 37.4986,
      longitude: 127.0268,
      operatingHours: '24시간 무인 운영',
      availableSlots: '18칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
  ];

  /// 키워드 또는 최소 거리 기반으로 가장 가까운 연동 보관함 반환
  static StorageLockerEntity findNearestLocker(
    double lat,
    double lng, {
    String custodyHint = '',
  }) {
    final hint = custodyHint.trim();
    if (hint.isNotEmpty) {
      if (hint.contains('탄방')) return defaultLockers[1];
      if (hint.contains('시청')) return defaultLockers[0];
      if (hint.contains('타임월드') || hint.contains('갤러리아')) return defaultLockers[3];
      if (hint.contains('둔산')) return defaultLockers[2];
      if (hint.contains('유성') || hint.contains('충남대')) return defaultLockers[4];
      if (hint.contains('강남')) return defaultLockers[5];
    }

    StorageLockerEntity nearest = defaultLockers.first;
    double minDistSq = double.infinity;
    for (final locker in defaultLockers) {
      final dLat = lat - locker.latitude;
      final dLng = lng - locker.longitude;
      final distSq = (dLat * dLat) + (dLng * dLng);
      if (distSq < minDistSq) {
        minDistSq = distSq;
        nearest = locker;
      }
    }
    return nearest;
  }
}

