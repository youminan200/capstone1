/// Findy 스마트 보관함 및 전국 연동 유실물 보관센터 위치 모델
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
  final String colorHex; // '#0284C7', '#7C3AED', '#15803D'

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

/// Findy 전국 스마트 보관함 · 경찰서/지구대 · 지하철/KTX 유실물 센터 위치 데이터
class StorageLockerData {
  StorageLockerData._();

  static const List<StorageLockerEntity> defaultLockers = [
    // ── 서울 권역 ──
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
    StorageLockerEntity(
      id: 'locker-seoul-2',
      name: '홍대입구역 9번출구 스마트 보관함',
      category: '스마트 보관함',
      address: '서울 마포구 양화로 홍대입구역 9번 출구 로커 존',
      latitude: 37.5572,
      longitude: 126.9245,
      operatingHours: '24시간 무인 운영',
      availableSlots: '11칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-seoul-3',
      name: '서울역 1호선 유실물센터 보관함',
      category: '유실물 보관센터',
      address: '서울 용산구 한강대로 서울역 KTX·1호선 통합유실물센터',
      latitude: 37.5547,
      longitude: 126.9707,
      operatingHours: '06:00 ~ 23:00 (연중무휴)',
      availableSlots: '24칸 사용가능',
      phone: '02-3149-2500',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-seoul-4',
      name: '명동역·남대문경찰서 안심 보관함',
      category: '경찰서·지구대 보관함',
      address: '서울 중구 퇴계로 명동역 인근 남대문경찰서 유실물 보관소',
      latitude: 37.5612,
      longitude: 126.9852,
      operatingHours: '24시간 경찰관 상주',
      availableSlots: '상시 접수',
      phone: '02-2096-0112',
      iconEmoji: '🚓',
      colorHex: '#15803D',
    ),
    StorageLockerEntity(
      id: 'locker-seoul-5',
      name: '잠실역 2호선 유실물 보관함',
      category: '유실물 보관센터',
      address: '서울 송파구 올림픽로 잠실역 환승통로 유실물 보관소',
      latitude: 37.5133,
      longitude: 127.1001,
      operatingHours: '05:30 ~ 24:00',
      availableSlots: '14칸 사용가능',
      phone: '02-6110-2161',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-seoul-6',
      name: '여의도역 5번출구 스마트 보관함',
      category: '스마트 보관함',
      address: '서울 영등포구 여의나루로 여의도역 5번 출구 스마트 로커',
      latitude: 37.5216,
      longitude: 126.9242,
      operatingHours: '24시간 무인 운영',
      availableSlots: '9칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),

    // ── 경기 권역 ──
    StorageLockerEntity(
      id: 'locker-gg-1',
      name: '판교역 1번출구 스마트 보관함',
      category: '스마트 보관함',
      address: '경기 성남시 분당구 판교역로 신분당선 판교역 1번 출구',
      latitude: 37.3948,
      longitude: 127.1119,
      operatingHours: '24시간 무인 운영',
      availableSlots: '16칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-gg-2',
      name: '수원역 환승센터 유실물 보관함',
      category: '유실물 보관센터',
      address: '경기 수원시 팔달구 덕영대로 수원역 AK플라자 환승 유실물센터',
      latitude: 37.2659,
      longitude: 127.0001,
      operatingHours: '05:30 ~ 24:00',
      availableSlots: '20칸 사용가능',
      phone: '031-250-6112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-gg-3',
      name: '일산 정발산역 스마트 보관함',
      category: '스마트 보관함',
      address: '경기 고양시 일산동구 중앙로 정발산역 문화공원 앞 로커 존',
      latitude: 37.6594,
      longitude: 126.7734,
      operatingHours: '24시간 무인 운영',
      availableSlots: '10칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-gg-4',
      name: '부천역 북부광장 유실물 보관함',
      category: '유실물 보관센터',
      address: '경기 부천시 부천로 1호선 부천역 북부 마루광장 고객안내센터',
      latitude: 37.4841,
      longitude: 126.7827,
      operatingHours: '06:00 ~ 23:30',
      availableSlots: '13칸 사용가능',
      phone: '032-650-0112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),

    // ── 인천 권역 ──
    StorageLockerEntity(
      id: 'locker-incheon-1',
      name: '인천 송도 센트럴파크역 스마트 보관함',
      category: '스마트 보관함',
      address: '인천 연수구 인천타워대로 센트럴파크역 3번 출구 로커 존',
      latitude: 37.3929,
      longitude: 126.6348,
      operatingHours: '24시간 무인 운영',
      availableSlots: '14칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-incheon-2',
      name: '부평역 지하상가 유실물 보관함',
      category: '유실물 보관센터',
      address: '인천 부평구 광장로 부평역 모두몰 유실물 관리실',
      latitude: 37.4895,
      longitude: 126.7244,
      operatingHours: '07:00 ~ 23:00',
      availableSlots: '17칸 사용가능',
      phone: '032-502-0112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-incheon-3',
      name: '인천국제공항 제1터미널 유실물관리소',
      category: '유실물 보관센터',
      address: '인천 중구 공항로 인천공항 제1여객터미널 지하1층 유실물관리소',
      latitude: 37.4485,
      longitude: 126.4512,
      operatingHours: '24시간 공항 유실물센터',
      availableSlots: '상시 보관',
      phone: '1577-2600',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),

    // ── 대전 · 세종 권역 ──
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
      id: 'locker-dj-6',
      name: '대전역 KTX 유실물 보관소',
      category: '유실물 보관센터',
      address: '대전 동구 중앙로 대전역 맞이방 KTX 유실물센터',
      latitude: 36.3325,
      longitude: 127.4342,
      operatingHours: '06:00 ~ 23:00',
      availableSlots: '19칸 사용가능',
      phone: '042-259-2314',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-sejong-1',
      name: '정부세종청사·나성동 스마트 보관함',
      category: '스마트 보관함',
      address: '세종시 나성동 어반아트리움 BRT 정류장 앞 Findy 보관함',
      latitude: 36.4856,
      longitude: 127.2602,
      operatingHours: '24시간 무인 운영',
      availableSlots: '12칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),

    // ── 부산 권역 ──
    StorageLockerEntity(
      id: 'locker-busan-1',
      name: '서면역 1·2호선 유실물 보관함',
      category: '유실물 보관센터',
      address: '부산 부산진구 중앙대로 서면역 환승통로 유실물 보관센터',
      latitude: 35.1578,
      longitude: 129.0591,
      operatingHours: '05:30 ~ 24:00',
      availableSlots: '16칸 사용가능',
      phone: '051-678-6112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-busan-2',
      name: '해운대역·해운대해수욕장 스마트 보관함',
      category: '스마트 보관함',
      address: '부산 해운대구 구남로 해운대역 5번 출구 관광안내소 앞',
      latitude: 35.1631,
      longitude: 129.1586,
      operatingHours: '24시간 무인 운영',
      availableSlots: '21칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-busan-3',
      name: '부산역 KTX 유실물 보관센터',
      category: '유실물 보관센터',
      address: '부산 동구 중앙대로 부산역 2층 KTX 유실물 관리실',
      latitude: 35.1152,
      longitude: 129.0422,
      operatingHours: '06:00 ~ 23:30',
      availableSlots: '25칸 사용가능',
      phone: '051-440-2500',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),

    // ── 대구 권역 ──
    StorageLockerEntity(
      id: 'locker-daegu-1',
      name: '동성로 반월당역 유실물 보관함',
      category: '유실물 보관센터',
      address: '대구 중구 달구벌대로 반월당역 12번 출구 유실물 보관소',
      latitude: 35.8648,
      longitude: 128.5933,
      operatingHours: '05:30 ~ 24:00',
      availableSlots: '14칸 사용가능',
      phone: '053-640-3112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-daegu-2',
      name: '동대구역 복합환승센터 스마트 보관함',
      category: '스마트 보관함',
      address: '대구 동구 동대구로 동대구역 신세계 환승터미널 1층',
      latitude: 35.8774,
      longitude: 128.6285,
      operatingHours: '24시간 무인 운영',
      availableSlots: '18칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),

    // ── 광주 권역 ──
    StorageLockerEntity(
      id: 'locker-gwangju-1',
      name: '광주 상무역 스마트 무인보관함',
      category: '스마트 보관함',
      address: '광주 서구 상무중앙로 상무역 3번 출구 스마트 로커 존',
      latitude: 35.1531,
      longitude: 126.8495,
      operatingHours: '24시간 무인 운영',
      availableSlots: '12칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-gwangju-2',
      name: '광주송정역 KTX 유실물 보관함',
      category: '유실물 보관센터',
      address: '광주 광산구 상무대로 광주송정역 KTX 맞이방 보관소',
      latitude: 35.1376,
      longitude: 126.7910,
      operatingHours: '06:00 ~ 23:00',
      availableSlots: '15칸 사용가능',
      phone: '062-942-0112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),

    // ── 울산 · 강원 · 충청 · 전라 · 경상 · 제주 전국 허브 ──
    StorageLockerEntity(
      id: 'locker-ulsan-1',
      name: '울산 삼산동 시외버스터미널 스마트 보관함',
      category: '스마트 보관함',
      address: '울산 남구 화합로 삼산동 시외버스터미널 정문 로커 존',
      latitude: 35.5396,
      longitude: 129.3389,
      operatingHours: '24시간 무인 운영',
      availableSlots: '11칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-gangwon-1',
      name: '춘천역 ITX 유실물 보관함',
      category: '유실물 보관센터',
      address: '강원 춘천시 공지로 춘천역 1번 출구 고객안내센터',
      latitude: 37.8849,
      longitude: 127.7171,
      operatingHours: '06:00 ~ 23:00',
      availableSlots: '9칸 사용가능',
      phone: '033-241-0112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-gangwon-2',
      name: '강릉역 KTX 스마트 보관함',
      category: '스마트 보관함',
      address: '강원 강릉시 용지로 강릉역 KTX 광장 스마트 로커',
      latitude: 37.7636,
      longitude: 128.8989,
      operatingHours: '24시간 무인 운영',
      availableSlots: '13칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-chungbuk-1',
      name: '청주 성안길·상당지구대 안심 보관함',
      category: '경찰서·지구대 보관함',
      address: '충북 청주시 상당구 상당로 성안길 중앙상단 상당지구대 앞',
      latitude: 36.6357,
      longitude: 127.4888,
      operatingHours: '24시간 경찰관 상주',
      availableSlots: '상시 접수',
      phone: '043-252-0112',
      iconEmoji: '🚓',
      colorHex: '#15803D',
    ),
    StorageLockerEntity(
      id: 'locker-chungnam-1',
      name: '천안아산역 KTX 유실물 보관함',
      category: '유실물 보관센터',
      address: '충남 아산시 배방읍 희망로 천안아산역 KTX 유실물 보관소',
      latitude: 36.7945,
      longitude: 127.1045,
      operatingHours: '06:00 ~ 23:00',
      availableSlots: '14칸 사용가능',
      phone: '041-549-0112',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-jeonbuk-1',
      name: '전주 한옥마을·전주역 스마트 보관함',
      category: '스마트 보관함',
      address: '전북 전주시 완산구 기린대로 전주 한옥마을 공영주차장 앞',
      latitude: 35.8147,
      longitude: 127.1526,
      operatingHours: '24시간 무인 운영',
      availableSlots: '16칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-jeonnam-1',
      name: '여수엑스포역 스마트 보관함',
      category: '스마트 보관함',
      address: '전남 여수시 망마로 여수엑스포역 광장 Findy 스마트 로커',
      latitude: 34.7530,
      longitude: 127.7491,
      operatingHours: '24시간 무인 운영',
      availableSlots: '10칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-gyeongbuk-1',
      name: '포항역·영일대 스마트 보관함',
      category: '스마트 보관함',
      address: '경북 포항시 북구 해안로 영일대해수욕장 관광안내소 앞',
      latitude: 36.0568,
      longitude: 129.3782,
      operatingHours: '24시간 무인 운영',
      availableSlots: '11칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-gyeongnam-1',
      name: '창원 중앙역·상남동 스마트 보관함',
      category: '스마트 보관함',
      address: '경남 창원시 성산구 마디미로 상남시장 분수광장 앞 로커 존',
      latitude: 35.2206,
      longitude: 128.6836,
      operatingHours: '24시간 무인 운영',
      availableSlots: '12칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
    StorageLockerEntity(
      id: 'locker-jeju-1',
      name: '제주국제공항 유실물센터 보관함',
      category: '유실물 보관센터',
      address: '제주 제주시 공항로 제주국제공항 1층 유실물센터 옆',
      latitude: 33.5066,
      longitude: 126.4929,
      operatingHours: '06:00 ~ 23:00 (공항 운영)',
      availableSlots: '22칸 사용가능',
      phone: '064-797-2525',
      iconEmoji: '🏛️',
      colorHex: '#7C3AED',
    ),
    StorageLockerEntity(
      id: 'locker-jeju-2',
      name: '제주시청 인근 Findy 스마트 보관함',
      category: '스마트 보관함',
      address: '제주 제주시 광양9길 제주시청 대학로 입구 로커 존',
      latitude: 33.4996,
      longitude: 126.5312,
      operatingHours: '24시간 무인 운영',
      availableSlots: '10칸 사용가능',
      phone: '1588-0112',
      iconEmoji: '🔐',
      colorHex: '#0284C7',
    ),
  ];

  /// 검색하거나 이동한 특정 GPS 주변의 보관함까지 동적으로 포함하여 반환
  static List<StorageLockerEntity> getLockersForArea(
    double lat,
    double lng, {
    String regionName = '',
  }) {
    final result = List<StorageLockerEntity>.from(defaultLockers);

    // 현재 중심 좌표 반경 약 6km 이내 정적 보관함이 2개 미만이면 해당 동네/역 맞춤형 보관소 2곳 즉시 생성
    final nearbyStaticCount = defaultLockers.where((l) {
      final dLat = (lat - l.latitude).abs();
      final dLng = (lng - l.longitude).abs();
      return dLat < 0.055 && dLng < 0.055;
    }).length;

    if (nearbyStaticCount < 2) {
      final cleaned = regionName.trim().isNotEmpty ? regionName.trim() : '검색 지역';
      final tokens = cleaned.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      final shortName = tokens.length >= 2 ? '${tokens[0]} ${tokens[1]}' : cleaned;
      result.addAll([
        StorageLockerEntity(
          id: 'locker-local-smart-${lat.toStringAsFixed(3)}-${lng.toStringAsFixed(3)}',
          name: '$shortName 스마트 무인 물건보관함',
          category: '스마트 보관함',
          address: '$cleaned 중심가 Findy 스마트 24시간 보관함',
          latitude: lat + 0.0022,
          longitude: lng + 0.0018,
          operatingHours: '24시간 무인 운영 (QR 보안 잠금)',
          availableSlots: '12칸 사용가능',
          phone: '1588-0112',
          iconEmoji: '🔐',
          colorHex: '#0284C7',
        ),
        StorageLockerEntity(
          id: 'locker-local-center-${lat.toStringAsFixed(3)}-${lng.toStringAsFixed(3)}',
          name: '$shortName 관할 유실물 보관소·지구대',
          category: '경찰서·지구대 보관함',
          address: '$cleaned 관할 지구대 및 유실물 안심 보관 데스크',
          latitude: lat - 0.0019,
          longitude: lng - 0.0021,
          operatingHours: '24시간 상시 접수·인계',
          availableSlots: '안심 보관 가능',
          phone: '112 / 지역 안내소',
          iconEmoji: '🚓',
          colorHex: '#15803D',
        ),
      ]);
    }

    return result;
  }

  /// 특정 좌표 주변의 가장 가까운 보관소·보관함 상위 [limit]개 반환
  static List<StorageLockerEntity> findNearbyLockers(
    double lat,
    double lng, {
    int limit = 5,
    String regionHint = '',
  }) {
    final pool = getLockersForArea(lat, lng, regionName: regionHint);
    pool.sort((a, b) {
      final dA = ((lat - a.latitude) * (lat - a.latitude)) + ((lng - a.longitude) * (lng - a.longitude));
      final dB = ((lat - b.latitude) * (lat - b.latitude)) + ((lng - b.longitude) * (lng - b.longitude));
      return dA.compareTo(dB);
    });
    return pool.take(limit).toList();
  }

  /// 키워드 또는 최소 거리 기반으로 가장 가까운 연동 보관함 1곳 반환
  static StorageLockerEntity findNearestLocker(
    double lat,
    double lng, {
    String custodyHint = '',
  }) {
    final hint = custodyHint.trim();
    if (hint.isNotEmpty) {
      for (final locker in defaultLockers) {
        final keyToken = locker.name.split(' ').first.replaceAll('역', '');
        if (keyToken.length >= 2 && hint.contains(keyToken)) {
          return locker;
        }
      }
      if (hint.contains('갤러리아') || hint.contains('타임월드')) return defaultLockers[16];
      if (hint.contains('충남대') || hint.contains('유성')) return defaultLockers[17];
      if (hint.contains('둔산')) return defaultLockers[15];
      if (hint.contains('탄방')) return defaultLockers[14];
      if (hint.contains('시청')) return defaultLockers[13];
    }

    return findNearbyLockers(lat, lng, limit: 1, regionHint: custodyHint).first;
  }
}
