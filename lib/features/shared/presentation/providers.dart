import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:findy_app/core/utils/local_cache.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/core/network/api_service.dart';
import '../domain/entities.dart';

/// 목(Mock) 초기 데이터 (실제 사용자가 스마트폰으로 촬영한 실물 사진 적용)
final List<LostFoundItemEntity> _initialItems = [
  LostFoundItemEntity(
    id: 'item-dj-1',
    title: '대전 둔산동 갤러리아 타임월드 부근 무선 버즈 프로',
    description: '보라색 케이스에 고양이 스티커가 부착되어 있습니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1590658268037-6bf12165a8df?auto=format&fit=crop&w=600&q=80',
    locationName: '대전 서구 둔산동 갤러리아백화점 앞',
    latitude: 36.3522,
    longitude: 127.3782,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-dj',
    userName: '대전시민',
    custodyType: CustodyType.finder,
    custodyLocation: '대전 서구 둔산동 습득자(대전시민) 자택 직접 보관중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/음향',
      primaryColor: '팬텀 바이올렛',
      brand: 'Samsung',
      tags: ['이어폰', '버즈프로', '무선이어폰', '스티커'],
      confidenceScore: 0.97,
      detectedText: 'Sound by AKG',
    ),
  ),
  LostFoundItemEntity(
    id: 'item-dj-2',
    title: '대전 유성구 궁동 대학로 분실 브라운 가죽 지갑',
    description: '신분증, 운전면허증, 카카오 체크카드가 들어 있습니다.',
    type: ItemType.lost,
    status: ItemStatus.matching,
    category: '지갑/잡화',
    imageUrl: 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80',
    locationName: '대전 유성구 궁동 충남대 정문 인근',
    latitude: 36.3635,
    longitude: 127.3458,
    date: DateTime.now().subtract(const Duration(hours: 5)),
    userId: 'user-demo-1', // 로그인한 내 물건
    userName: '민경훈',
    custodyType: CustodyType.searching,
    custodyLocation: '유성지구대 및 충남대 학생회관 유실물센터 확인 중',
    aiFeature: const AiFeatureEntity(
      category: '지갑/카드지갑',
      primaryColor: '다크브라운',
      brand: '몽블랑',
      tags: ['가죽지갑', '반지갑', '신분증', '체크카드'],
      confidenceScore: 0.95,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-dj-3',
    title: '대전 서구 대전시청역 3번 출구 습득물 블루투스 키보드',
    description: '로지텍 K380 그레이 색상 키보드입니다.',
    type: ItemType.found,
    status: ItemStatus.registered,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1527864550417-7fd91fc51a46?auto=format&fit=crop&w=600&q=80',
    locationName: '대전 서구 둔산동 시청역 3번 출구',
    latitude: 36.3504,
    longitude: 127.3845,
    date: DateTime.now().subtract(const Duration(days: 1)),
    userId: 'user-keeper-dj2',
    userName: '둔산지킴이',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '대전도시철도 1호선 시청역 역무실 유실물보관함',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/주변기기',
      primaryColor: '다크그레이',
      brand: 'Logitech',
      tags: ['무선키보드', '블루투스', 'K380'],
      confidenceScore: 0.96,
      detectedText: 'logi',
    ),
  ),
  LostFoundItemEntity(
    id: 'item-dj-4',
    title: '대전 둔산동 정부청사역 인근 분실 아이폰 15 프로 (클리어 케이스)',
    description: '투명 맥세이프 케이스에 명함이 1장 꽂혀 있습니다.',
    type: ItemType.lost,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1512054502232-10a0a035d672?auto=format&fit=crop&w=600&q=80',
    locationName: '대전 서구 둔산동 정부청사역 2번 출구 앞',
    latitude: 36.3581,
    longitude: 127.3812,
    date: DateTime.now().subtract(const Duration(hours: 3)),
    userId: 'user-lost-dj4',
    userName: '김지훈',
    custodyType: CustodyType.police,
    custodyLocation: '둔산지구대 분실 신고 접수 및 인근 보관소 확인중',
    aiFeature: const AiFeatureEntity(
      category: '스마트폰',
      primaryColor: '블루 티타늄',
      brand: 'Apple',
      tags: ['아이폰15프로', '투명케이스', '명함'],
      confidenceScore: 0.98,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-dj-5',
    title: '대전 서구 탄방동 로데오타운 인근 분실 에어팟 프로 2세대',
    description: '흰색 본체에 강아지 키링이 달려 있습니다.',
    type: ItemType.lost,
    status: ItemStatus.registered,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1606220588913-b3aacb4d2f46?auto=format&fit=crop&w=600&q=80',
    locationName: '대전 서구 탄방동 탄방역 4번 출구 인근',
    latitude: 36.3452,
    longitude: 127.3849,
    date: DateTime.now().subtract(const Duration(hours: 6)),
    userId: 'user-lost-dj5',
    userName: '박소연',
    custodyType: CustodyType.searching,
    custodyLocation: '탄방역 유실물센터 및 습득자 소지 여부 확인중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/음향',
      primaryColor: '화이트',
      brand: 'Apple',
      tags: ['에어팟프로', '강아지키링', '이어폰'],
      confidenceScore: 0.94,
    ),
  ),
  // ── 전국 주요 지역 분실·습득물 데이터 ──
  LostFoundItemEntity(
    id: 'item-seoul-1',
    title: '서울 강남역 10번출구 부근 습득 아이패드 에어 5세대',
    description: '네이비 스마트 폴리오 케이스에 애플펜슬이 부착되어 있습니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1544244015-0df4b3ffc6b0?auto=format&fit=crop&w=600&q=80',
    locationName: '서울 서초구 강남역 10번 출구 파고다 앞',
    latitude: 37.4981,
    longitude: 127.0273,
    date: DateTime.now().subtract(const Duration(hours: 1)),
    userId: 'user-keeper-seoul1',
    userName: '강남보관지기',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '강남역 10번출구 스마트 보관함 #07 보관중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/태블릿',
      primaryColor: '스페이스 그레이',
      brand: 'Apple',
      tags: ['아이패드에어', '애플펜슬', '강남역'],
      confidenceScore: 0.97,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-seoul-2',
    title: '서울 홍대입구역 9번출구 분실 에어팟 맥스 (실버)',
    description: '홍대 걷고싶은거리 카페 앞에서 분실했습니다.',
    type: ItemType.lost,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1613040809024-b4ef7ba99bc3?auto=format&fit=crop&w=600&q=80',
    locationName: '서울 마포구 홍대입구역 9번 출구 인근',
    latitude: 37.5568,
    longitude: 126.9234,
    date: DateTime.now().subtract(const Duration(hours: 4)),
    userId: 'user-lost-seoul2',
    userName: '홍대유저',
    custodyType: CustodyType.searching,
    custodyLocation: '홍대입구역 9번출구 스마트 보관함 주변 확인중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/음향',
      primaryColor: '실버',
      brand: 'Apple',
      tags: ['헤드폰', '에어팟맥스', '홍대'],
      confidenceScore: 0.96,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-busan-1',
    title: '부산 서면역 1번가 습득 블랙 가죽 카드지갑',
    description: '교통카드와 영수증 2장이 들어 있는 슬림 카드지갑입니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '지갑/잡화',
    imageUrl: 'https://images.unsplash.com/photo-1627123424574-724758594e93?auto=format&fit=crop&w=600&q=80',
    locationName: '부산 부산진구 서면역 롯데백화점 방면',
    latitude: 35.1574,
    longitude: 129.0585,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-busan1',
    userName: '부산시민',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '서면역 1·2호선 유실물 보관함 인계 완료',
    aiFeature: const AiFeatureEntity(
      category: '지갑/카드지갑',
      primaryColor: '블랙',
      brand: '보테가스타일',
      tags: ['카드지갑', '서면역', '검정지갑'],
      confidenceScore: 0.95,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-busan-2',
    title: '부산 해운대 해변로 분실 소니 무선 헤드폰',
    description: '검정색 WH-1000XM5 모델이며 파우치와 함께 분실했습니다.',
    type: ItemType.lost,
    status: ItemStatus.registered,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?auto=format&fit=crop&w=600&q=80',
    locationName: '부산 해운대구 해운대역 구남로 광장',
    latitude: 35.1626,
    longitude: 129.1592,
    date: DateTime.now().subtract(const Duration(hours: 5)),
    userId: 'user-lost-busan2',
    userName: '이해운',
    custodyType: CustodyType.searching,
    custodyLocation: '해운대역 스마트 보관함 및 파출소 확인중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/음향',
      primaryColor: '블랙',
      brand: 'Sony',
      tags: ['헤드폰', '소니', '해운대'],
      confidenceScore: 0.94,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-daegu-1',
    title: '대구 동성로 반월당역 습득 갤럭시 워치6',
    description: '스트랩이 베이지 색상인 스마트워치입니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1523275335684-37898b6baf30?auto=format&fit=crop&w=600&q=80',
    locationName: '대구 중구 동성로 반월당역 12번 출구',
    latitude: 35.8652,
    longitude: 128.5940,
    date: DateTime.now().subtract(const Duration(hours: 3)),
    userId: 'user-keeper-daegu1',
    userName: '대구도우미',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '동성로 반월당역 유실물 보관함 #03',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/웨어러블',
      primaryColor: '베이지',
      brand: 'Samsung',
      tags: ['갤럭시워치', '동성로', '스마트워치'],
      confidenceScore: 0.96,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-incheon-1',
    title: '인천 송도 센트럴파크 습득 맥북 14인치 파우치',
    description: '충전 어댑터와 USB-C 허브가 같이 들어있습니다.',
    type: ItemType.found,
    status: ItemStatus.registered,
    category: '가방',
    imageUrl: 'https://images.unsplash.com/photo-1517336714731-489689fd1ca8?auto=format&fit=crop&w=600&q=80',
    locationName: '인천 연수구 송도 센트럴파크역 앞 벤치',
    latitude: 37.3924,
    longitude: 126.6355,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-incheon1',
    userName: '송도주민',
    custodyType: CustodyType.finder,
    custodyLocation: '센트럴파크역 스마트 보관함 예치 예정',
    aiFeature: const AiFeatureEntity(
      category: '가방/노트북파우치',
      primaryColor: '다크그레이',
      brand: 'Apple',
      tags: ['맥북', '파우치', '송도'],
      confidenceScore: 0.95,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-pangyo-1',
    title: '경기 판교역 1번출구 분실 가죽 목걸이 사원증·카드지갑',
    description: '판교 테크노밸리 출근길에 분실했습니다.',
    type: ItemType.lost,
    status: ItemStatus.matching,
    category: '신분증/카드',
    imageUrl: 'https://images.unsplash.com/photo-1627123424574-724758594e93?auto=format&fit=crop&w=600&q=80',
    locationName: '경기 성남시 분당구 판교역 1번 출구',
    latitude: 37.3951,
    longitude: 127.1112,
    date: DateTime.now().subtract(const Duration(hours: 3)),
    userId: 'user-lost-pangyo1',
    userName: '판교개발자',
    custodyType: CustodyType.searching,
    custodyLocation: '판교역 1번출구 스마트 보관함 및 역무실 확인중',
    aiFeature: const AiFeatureEntity(
      category: '신분증/카드지갑',
      primaryColor: '브라운',
      tags: ['사원증', '카드지갑', '판교역'],
      confidenceScore: 0.93,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-gwangju-1',
    title: '광주 상무지구 습득 현대 자동차 스마트키',
    description: '검정 가죽 키홀더에 열쇠고리가 달려 있습니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '기타',
    imageUrl: 'https://images.unsplash.com/photo-1589829085413-56de8ae18c73?auto=format&fit=crop&w=600&q=80',
    locationName: '광주 서구 상무역 3번 출구 인근',
    latitude: 35.1536,
    longitude: 126.8501,
    date: DateTime.now().subtract(const Duration(hours: 4)),
    userId: 'user-keeper-gwangju1',
    userName: '상무지킴이',
    custodyType: CustodyType.finder,
    custodyLocation: '광주 상무역 스마트 무인보관함 보관중',
    aiFeature: const AiFeatureEntity(
      category: '차키/열쇠',
      primaryColor: '블랙',
      brand: 'Hyundai',
      tags: ['스마트키', '차키', '상무지구'],
      confidenceScore: 0.95,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-jeju-1',
    title: '제주국제공항 1층 습득 여권 커버 & 미니 크로스백',
    description: '민트색 여권 케이스가 들어있는 작은 가방입니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '가방',
    imageUrl: 'https://images.unsplash.com/photo-1548036328-c9fa89d128fa?auto=format&fit=crop&w=600&q=80',
    locationName: '제주 제주시 제주국제공항 1층 도착장 앞',
    latitude: 33.5061,
    longitude: 126.4935,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-jeju1',
    userName: '제주공항안내',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '제주국제공항 유실물센터 보관함 보관중',
    aiFeature: const AiFeatureEntity(
      category: '가방/여행용품',
      primaryColor: '민트',
      tags: ['여권커버', '크로스백', '제주공항'],
      confidenceScore: 0.98,
    ),
  ),
  // ── 전라북도 · 경상북도 · 강원 · 충북 세부 지역 샘플 분실·습득물 ──
  LostFoundItemEntity(
    id: 'item-jeonbuk-1',
    title: '전북 전주 한옥마을 습득 캐논 필름카메라',
    description: '전동성당 앞 벤치에서 갈색 가죽 스트랩이 달린 필름카메라를 습득했습니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?auto=format&fit=crop&w=600&q=80',
    locationName: '전북 전주시 완산구 전주 한옥마을 앞',
    latitude: 35.8152,
    longitude: 127.1531,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-jb1',
    userName: '전주안내원',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '전주 한옥마을·전주역 스마트 보관함 #03 보관중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/카메라',
      primaryColor: '실버/블랙',
      brand: 'Canon',
      tags: ['카메라', '전주', '한옥마을'],
      confidenceScore: 0.96,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-jeonbuk-2',
    title: '전북 익산역 KTX 분실 블랙 카드지갑',
    description: 'KTX 승강장 앞 대합실에서 신용카드 2장이 든 검정 카드지갑을 분실했습니다.',
    type: ItemType.lost,
    status: ItemStatus.registered,
    category: '지갑/잡화',
    imageUrl: 'https://images.unsplash.com/photo-1627123424574-724758594e93?auto=format&fit=crop&w=600&q=80',
    locationName: '전북 익산시 익산역 KTX 맞이방',
    latitude: 35.9408,
    longitude: 126.9470,
    date: DateTime.now().subtract(const Duration(hours: 4)),
    userId: 'user-lost-jb2',
    userName: '김익산',
    custodyType: CustodyType.searching,
    custodyLocation: '익산역 KTX 유실물 보관센터 확인중',
    aiFeature: const AiFeatureEntity(
      category: '지갑/카드지갑',
      primaryColor: '블랙',
      tags: ['카드지갑', '익산역', '전북'],
      confidenceScore: 0.94,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-gyeongbuk-1',
    title: '경북 안동역 습득 에어팟 3세대',
    description: '안동역 대합실 의자 옆에서 투명 케이스가 끼워진 에어팟 3세대를 습득했습니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1600294037681-c80b4cb5b434?auto=format&fit=crop&w=600&q=80',
    locationName: '경북 안동시 안동역 KTX 광장',
    latitude: 36.5689,
    longitude: 128.7301,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-gb1',
    userName: '안동지기',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '안동역·중앙지구대 유실물 보관함 보관중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/음향',
      primaryColor: '화이트',
      brand: 'Apple',
      tags: ['에어팟', '안동', '경북'],
      confidenceScore: 0.97,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-gyeongbuk-2',
    title: '경북 구미역 분실 갤럭시 버즈2 프로',
    description: '구미역 광장 버스정류장 부근에서 보라색 케이스 버즈를 잃어버렸습니다.',
    type: ItemType.lost,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1590658268037-6bf12165a8df?auto=format&fit=crop&w=600&q=80',
    locationName: '경북 구미시 구미역 광장 정류장',
    latitude: 36.1201,
    longitude: 128.3452,
    date: DateTime.now().subtract(const Duration(hours: 3)),
    userId: 'user-lost-gb2',
    userName: '박구미',
    custodyType: CustodyType.searching,
    custodyLocation: '구미역 스마트 무인보관함 주변 확인중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/음향',
      primaryColor: '보라',
      brand: 'Samsung',
      tags: ['버즈2프로', '구미역', '경북'],
      confidenceScore: 0.95,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-gyeongbuk-3',
    title: '경북 영주역 습득 학생증·교통카드 홀더',
    description: '네이비색 카드 홀더에 대학 학생증과 체크카드가 들어 있습니다.',
    type: ItemType.found,
    status: ItemStatus.registered,
    category: '신분증/카드',
    imageUrl: 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80',
    locationName: '경북 영주시 영주역 KTX 1번 출구',
    latitude: 36.8062,
    longitude: 128.6245,
    date: DateTime.now().subtract(const Duration(hours: 5)),
    userId: 'user-keeper-gb3',
    userName: '영주역안내',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '영주역 KTX 스마트 보관함 #02 보관중',
    aiFeature: const AiFeatureEntity(
      category: '신분증/카드지갑',
      primaryColor: '네이비',
      tags: ['학생증', '영주역', '경북'],
      confidenceScore: 0.93,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-gangwon-1',
    title: '강원 원주역 습득 블루투스 키보드 파우치',
    description: '그레이 펠트 파우치에 로지텍 미니 키보드가 들어 있습니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '전자기기',
    imageUrl: 'https://images.unsplash.com/photo-1587829741301-dc798b83add3?auto=format&fit=crop&w=600&q=80',
    locationName: '강원 원주시 원주역 KTX 맞이방',
    latitude: 37.3428,
    longitude: 127.9209,
    date: DateTime.now().subtract(const Duration(hours: 2)),
    userId: 'user-keeper-gw1',
    userName: '원주도우미',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '원주역 KTX 스마트 보관함 보관중',
    aiFeature: const AiFeatureEntity(
      category: '전자기기/주변기기',
      primaryColor: '그레이',
      brand: 'Logitech',
      tags: ['키보드', '원주역', '강원'],
      confidenceScore: 0.95,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-gangwon-2',
    title: '강원 동해·삼척해변 분실 선글라스 케이스',
    description: '검정 하드케이스 안에 갈색 뿔테 선글라스가 들어 있습니다.',
    type: ItemType.lost,
    status: ItemStatus.registered,
    category: '지갑/잡화',
    imageUrl: 'https://images.unsplash.com/photo-1511499767150-a48a237f0083?auto=format&fit=crop&w=600&q=80',
    locationName: '강원 삼척시 삼척해변 공영주차장 앞',
    latitude: 37.4505,
    longitude: 129.1659,
    date: DateTime.now().subtract(const Duration(hours: 4)),
    userId: 'user-lost-gw2',
    userName: '이동해',
    custodyType: CustodyType.searching,
    custodyLocation: '삼척 버스터미널·동해역 보관함 확인중',
    aiFeature: const AiFeatureEntity(
      category: '잡화/패션',
      primaryColor: '블랙',
      tags: ['선글라스', '삼척', '동해'],
      confidenceScore: 0.92,
    ),
  ),
  LostFoundItemEntity(
    id: 'item-chungbuk-1',
    title: '충북 제천역 습득 텀블러·보조배터리',
    description: '하얀색 보온 텀블러와 C타입 보조배터리가 들어 있는 에코백입니다.',
    type: ItemType.found,
    status: ItemStatus.matching,
    category: '기타',
    imageUrl: 'https://images.unsplash.com/photo-1544816155-12df9643f363?auto=format&fit=crop&w=600&q=80',
    locationName: '충북 제천시 제천역 KTX 광장 벤치',
    latitude: 37.1331,
    longitude: 128.1914,
    date: DateTime.now().subtract(const Duration(hours: 3)),
    userId: 'user-keeper-cb1',
    userName: '제천역지기',
    custodyType: CustodyType.lostCenter,
    custodyLocation: '제천역 KTX 유실물 보관함 #01 보관중',
    aiFeature: const AiFeatureEntity(
      category: '가방/에코백',
      primaryColor: '아이보리',
      tags: ['보조배터리', '제천역', '충북'],
      confidenceScore: 0.94,
    ),
  ),
];

/// 물품 상태 관리 StateNotifier
class ItemsNotifier extends StateNotifier<List<LostFoundItemEntity>> {
  static const _cacheKey = 'findy_items_v1';
  bool _isLoadingDb = false;

  ItemsNotifier() : super(_initialItems) {
    _hydrateFromCache();
    loadFromDb();
  }

  void _hydrateFromCache() {
    final raw = LocalCache.read(_cacheKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final cached = decoded
            .whereType<Map<String, dynamic>>()
            .map(LostFoundItemEntity.fromJson)
            .toList();
        if (cached.isNotEmpty) {
          final seedIds = _initialItems.map((e) => e.id).toSet();
          final customCached = cached.where((e) => !seedIds.contains(e.id)).toList();
          final mergedSeeds = _initialItems.map((seed) {
            return cached.where((c) => c.id == seed.id).firstOrNull ?? seed;
          }).toList();
          state = [...customCached, ...mergedSeeds];
        }
      }
    } catch (_) {}
  }

  void _saveCache() {
    try {
      final seedIds = _initialItems.map((e) => e.id).toSet();
      final toSave = state.where((e) => !seedIds.contains(e.id) || e.status != ItemStatus.registered).toList();
      LocalCache.write(_cacheKey, jsonEncode(toSave.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> loadFromDb() async {
    if (_isLoadingDb) return;
    _isLoadingDb = true;
    try {
      final dbItems = await ApiService.instance.fetchItems();
      if (dbItems.isNotEmpty) {
        final dbIds = dbItems.map((e) => e.id).toSet();
        state = [
          ...dbItems,
          ...state.where((item) => !dbIds.contains(item.id)),
        ];
        _saveCache();
      }
    } catch (_) {
    } finally {
      _isLoadingDb = false;
    }
  }

  void addItem(LostFoundItemEntity item) {
    state = [item, ...state.where((e) => e.id != item.id)];
    _saveCache();
    ApiService.instance.createItem(item);
  }

  void updateItemStatus(String id, ItemStatus status) {
    state = state.map((item) {
      if (item.id == id) {
        final updated = item.copyWith(status: status);
        ApiService.instance.createItem(updated);
        return updated;
      }
      return item;
    }).toList();
    _saveCache();
  }

  void updateItemCustody(
    String id,
    CustodyType custodyType,
    String custodyLocation, {
    String? lockerDepositCode,
  }) {
    state = state.map((item) {
      if (item.id == id) {
        final updated = item.copyWith(
          custodyType: custodyType,
          custodyLocation: custodyLocation,
          lockerDepositCode: lockerDepositCode,
        );
        ApiService.instance.createItem(updated);
        return updated;
      }
      return item;
    }).toList();
    _saveCache();
  }

  void updateItemDetails({
    required String id,
    required String title,
    required String description,
    required String category,
    required String locationName,
  }) {
    state = state.map((item) {
      if (item.id == id) {
        final updated = item.copyWith(
          title: title,
          description: description,
          category: category,
          locationName: locationName,
        );
        ApiService.instance.createItem(updated);
        return updated;
      }
      return item;
    }).toList();
    _saveCache();
  }

  Future<bool> deleteItem(String id) async {
    state = state.where((item) => item.id != id).toList();
    _saveCache();
    return ApiService.instance.deleteItem(id);
  }

  Future<void> boostItem(String id) async {
    final fallbackUntil = DateTime.now().add(const Duration(hours: 24));
    final remoteMs = await ApiService.instance.boostItem(id);
    final until = remoteMs != null
        ? DateTime.fromMillisecondsSinceEpoch(remoteMs)
        : fallbackUntil;
    state = state.map((item) {
      if (item.id == id) {
        final updated = item.copyWith(boostedUntil: until);
        return updated;
      }
      return item;
    }).toList();
    // Boosted items float to top
    state.sort((a, b) {
      final aB = a.isBoosted ? 1 : 0;
      final bB = b.isBoosted ? 1 : 0;
      if (aB != bB) return bB - aB;
      return b.date.compareTo(a.date);
    });
    _saveCache();
  }
}

/// 사용자가 차단한 악성 유저 ID 목록
final blockedUserIdsProvider = StateProvider<Set<String>>((ref) => <String>{});

final itemsProvider = StateNotifierProvider<ItemsNotifier, List<LostFoundItemEntity>>((ref) {
  return ItemsNotifier();
});

/// 가입된 회원 목록 저장소 (이메일, 비밀번호, 유저정보)
class RegisteredAccount {
  final UserEntity user;
  final String password;

  const RegisteredAccount({required this.user, required this.password});
}

final registeredUsersProvider = StateNotifierProvider<RegisteredUsersNotifier, List<RegisteredAccount>>((ref) {
  return RegisteredUsersNotifier();
});

class RegisteredUsersNotifier extends StateNotifier<List<RegisteredAccount>> {
  RegisteredUsersNotifier()
      : super([
          const RegisteredAccount(
            user: UserEntity(
              id: 'user-demo-1',
              email: 'user@findy.kr',
              name: '민경훈',
              trustScore: 98,
              isAdmin: false,
            ),
            password: 'password123',
          ),
        ]);

  void registerUser(UserEntity user, String password) {
    // 기존 동일 이메일이 있다면 덮어쓰고, 없으면 추가
    state = [
      ...state.where((acc) => acc.user.email != user.email),
      RegisteredAccount(user: user, password: password),
    ];
  }

  void removeUser(String userId) {
    state = state.where((acc) => acc.user.id != userId).toList();
  }

  RegisteredAccount? findByEmail(String email) {
    try {
      return state.firstWhere((acc) => acc.user.email.trim().toLowerCase() == email.trim().toLowerCase());
    } catch (_) {
      return null;
    }
  }
}

/// 현재 로그인 유저 프로바이더
final currentUserProvider = StateProvider<UserEntity>((ref) {
  // 최초 기본값은 첫 번째 등록 계정
  final accounts = ref.watch(registeredUsersProvider);
  return accounts.isNotEmpty
      ? accounts.last.user
      : const UserEntity(
          id: 'user-guest',
          email: 'guest@findy.kr',
          name: '게스트',
          trustScore: 100,
          isAdmin: false,
        );
});

/// 수령 요청 목록 프로바이더
final claimsProvider = StateNotifierProvider<ClaimsNotifier, List<ClaimEntity>>((ref) {
  return ClaimsNotifier();
});

class ClaimsNotifier extends StateNotifier<List<ClaimEntity>> {
  static const _cacheKey = 'findy_claims_v1';
  bool _isLoadingDb = false;
  static final List<ClaimEntity> _seedClaims = [
    ClaimEntity(
      id: 'claim-1',
      itemId: 'item-dj-1',
      itemTitle: '대전 둔산동 갤러리아 타임월드 부근 무선 버즈 프로',
      requesterId: 'user-me-1',
      requesterName: '민경훈',
      keeperId: 'user-keeper-dj',
      reason: '어제 퇴근길에 갤러리아 앞 횡단보도에서 떨어뜨렸습니다.',
      secretFeatureAnswer: '케이스 안쪽에 작은 고양이 스티커가 붙어있습니다.',
      status: ClaimStatus.pending,
      requestedAt: DateTime.now().subtract(const Duration(minutes: 40)),
      returnCode: '748291',
    ),
    ClaimEntity(
      id: 'claim-2',
      itemId: 'item-dj-3',
      itemTitle: '대전 서구 대전시청역 3번 출구 습득물 블루투스 키보드',
      requesterId: 'user-other-9',
      requesterName: '이서연',
      keeperId: 'user-demo-1', // 내게 들어온 요청
      reason: '배터리 커버 안쪽에 AA 건전지 듀라셀 2개가 들어있습니다.',
      secretFeatureAnswer: '뒷면 받침대 고무패킹 한쪽이 분실된 상태입니다.',
      status: ClaimStatus.pending,
      requestedAt: DateTime.now().subtract(const Duration(hours: 2)),
      returnCode: '319504',
    ),
  ];

  ClaimsNotifier() : super(_seedClaims) {
    _hydrateFromCache();
    loadFromDb();
  }

  void _hydrateFromCache() {
    final raw = LocalCache.read(_cacheKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final cached = decoded
            .whereType<Map<String, dynamic>>()
            .map(ClaimEntity.fromJson)
            .toList();
        if (cached.isNotEmpty) {
          final cachedIds = cached.map((e) => e.id).toSet();
          state = [
            ...cached,
            ...state.where((c) => !cachedIds.contains(c.id)),
          ];
        }
      }
    } catch (_) {}
  }

  void _saveCache() {
    try {
      LocalCache.write(_cacheKey, jsonEncode(state.map((c) => c.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> loadFromDb() async {
    if (_isLoadingDb) return;
    _isLoadingDb = true;
    try {
      final remote = await ApiService.instance.fetchClaims();
      if (remote.isNotEmpty) {
        mergeRemoteClaims(remote);
      }
    } catch (_) {
    } finally {
      _isLoadingDb = false;
    }
  }

  void mergeRemoteClaims(List<ClaimEntity> remote) {
    if (remote.isEmpty) return;
    final remoteIds = remote.map((c) => c.id).toSet();
    state = [
      ...remote,
      ...state.where((c) => !remoteIds.contains(c.id)),
    ];
    _saveCache();
  }

  void addClaim(ClaimEntity claim) {
    state = [claim, ...state.where((c) => c.id != claim.id)];
    _saveCache();
    ApiService.instance.upsertClaim(claim);
  }

  void updateClaimStatus(String claimId, ClaimStatus newStatus) {
    state = state.map((c) {
      if (c.id == claimId) {
        final updated = c.copyWith(status: newStatus);
        ApiService.instance.upsertClaim(updated);
        return updated;
      }
      return c;
    }).toList();
    _saveCache();
  }

  void updateClaimMeeting(
    String claimId, {
    String? handoffMode,
    String? meetingPlace,
    String? meetingSchedule,
  }) {
    state = state.map((c) {
      if (c.id == claimId) {
        final updated = c.copyWith(
          handoffMode: handoffMode,
          meetingPlace: meetingPlace,
          meetingSchedule: meetingSchedule,
        );
        ApiService.instance.upsertClaim(updated);
        return updated;
      }
      return c;
    }).toList();
    _saveCache();
  }

  void clearLocalSession() {
    state = [];
    LocalCache.clearSensitive();
  }
}

/// 1:1 안심채팅 메시지 관리 StateNotifier (로컬 캐시 + 서버 실시간 동기화)
class ChatMessagesNotifier extends StateNotifier<List<ChatMessageEntity>> {
  final String roomId;
  bool _isRefreshing = false;

  ChatMessagesNotifier(this.roomId) : super([]) {
    _hydrateFromCache();
    refresh();
  }

  String get _cacheKey => 'findy_chat_$roomId';

  void _hydrateFromCache() {
    final raw = LocalCache.read(_cacheKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        state = decoded
            .whereType<Map<String, dynamic>>()
            .map(ChatMessageEntity.fromJson)
            .toList();
      }
    } catch (_) {}
  }

  void _saveCache() {
    try {
      LocalCache.write(_cacheKey, jsonEncode(state.map((m) => m.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      final remote = await ApiService.instance.fetchChatMessages(roomId);
      if (remote.isNotEmpty) {
        final remoteIds = remote.map((m) => m.id).toSet();
        final merged = [
          ...remote,
          ...state.where((m) => !remoteIds.contains(m.id)),
        ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        state = merged;
        _saveCache();
      }
    } catch (_) {
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> sendMessage(ChatMessageEntity message) async {
    state = [...state.where((m) => m.id != message.id), message];
    _saveCache();
    await ApiService.instance.sendChatMessage(message);
  }
}

final chatMessagesProvider =
    StateNotifierProvider.family<ChatMessagesNotifier, List<ChatMessageEntity>, String>((ref, roomId) {
  return ChatMessagesNotifier(roomId);
});

/// 알림 목록 프로바이더
final notificationsProvider = StateProvider<List<AppNotificationEntity>>((ref) {
  return [
    AppNotificationEntity(
      id: 'notif-1',
      title: '🎯 AI 추천 매칭 발견!',
      message: '회원님이 등록하신 "브라운 가죽 지갑"과 95% 일치하는 습득물이 등록되었습니다.',
      createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
      targetRoute: '/matching/item-dj-2',
    ),
    AppNotificationEntity(
      id: 'notif-2',
      title: '📩 새 수령 요청이 도착했습니다.',
      message: '회원님이 보관 중인 "블루투스 키보드"에 대한 소유권 확인 요청이 있습니다.',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      targetRoute: '/claims/status',
    ),
    AppNotificationEntity(
      id: 'notif-3',
      title: '✨ 환영합니다!',
      message: 'Findy AI 안티그래비티 매칭 서비스 가입을 환영합니다.',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      isRead: true,
    ),
  ];
});

/// 현재 GPS 위치 상태 프로바이더
final currentLocationProvider = StateNotifierProvider<CurrentLocationNotifier, AsyncValue<LocationData>>((ref) {
  return CurrentLocationNotifier();
});

/// 방금 등록하거나 선택하여 지도에서 즉시 포커싱할 물품 ID 프로바이더
final newlyRegisteredItemIdProvider = StateProvider<String?>((ref) => null);

class CurrentLocationNotifier extends StateNotifier<AsyncValue<LocationData>> {
  CurrentLocationNotifier() : super(const AsyncValue.data(LocationService.defaultLocation)) {
    // 앱 기동 시 사용자 실제 위치(GPS 또는 IP 기반) 자동 감지
    refreshLocation();
  }

  Future<void> refreshLocation() async {
    state = const AsyncValue.loading();
    try {
      final loc = await LocationService.getCurrentLocation();
      state = AsyncValue.data(loc);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  void setManualLocation(LocationData loc) {
    state = AsyncValue.data(loc);
  }
}
