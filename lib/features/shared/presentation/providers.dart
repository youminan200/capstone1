import 'package:flutter_riverpod/flutter_riverpod.dart';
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
];

/// 물품 상태 관리 StateNotifier
class ItemsNotifier extends StateNotifier<List<LostFoundItemEntity>> {
  ItemsNotifier() : super(_initialItems) {
    loadFromDb();
  }

  Future<void> loadFromDb() async {
    try {
      final dbItems = await ApiService.instance.fetchItems();
      if (dbItems.isNotEmpty) {
        final existingIds = dbItems.map((e) => e.id).toSet();
        state = [
          ...dbItems,
          ...state.where((item) => !existingIds.contains(item.id)),
        ];
      }
    } catch (_) {}
  }

  void addItem(LostFoundItemEntity item) {
    state = [item, ...state];
    ApiService.instance.createItem(item);
  }

  void updateItemStatus(String id, ItemStatus status) {
    state = state.map((item) {
      if (item.id == id) {
        return LostFoundItemEntity(
          id: item.id,
          title: item.title,
          description: item.description,
          type: item.type,
          status: status,
          category: item.category,
          imageUrl: item.imageUrl,
          locationName: item.locationName,
          latitude: item.latitude,
          longitude: item.longitude,
          date: item.date,
          userId: item.userId,
          userName: item.userName,
          aiFeature: item.aiFeature,
          custodyType: item.custodyType,
          custodyLocation: item.custodyLocation,
        );
      }
      return item;
    }).toList();
  }

  void updateItemCustody(String id, CustodyType custodyType, String custodyLocation) {
    state = state.map((item) {
      if (item.id == id) {
        final updated = LostFoundItemEntity(
          id: item.id,
          title: item.title,
          description: item.description,
          type: item.type,
          status: item.status,
          category: item.category,
          imageUrl: item.imageUrl,
          locationName: item.locationName,
          latitude: item.latitude,
          longitude: item.longitude,
          date: item.date,
          userId: item.userId,
          userName: item.userName,
          aiFeature: item.aiFeature,
          custodyType: custodyType,
          custodyLocation: custodyLocation,
        );
        ApiService.instance.createItem(updated);
        return updated;
      }
      return item;
    }).toList();
  }
}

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
              phoneNumber: '010-1234-5678',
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
  ClaimsNotifier()
      : super([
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
        ]);

  void addClaim(ClaimEntity claim) {
    state = [claim, ...state];
  }

  void updateClaimStatus(String claimId, ClaimStatus newStatus) {
    state = state.map((c) {
      if (c.id == claimId) {
        return ClaimEntity(
          id: c.id,
          itemId: c.itemId,
          itemTitle: c.itemTitle,
          requesterId: c.requesterId,
          requesterName: c.requesterName,
          keeperId: c.keeperId,
          reason: c.reason,
          secretFeatureAnswer: c.secretFeatureAnswer,
          status: newStatus,
          requestedAt: c.requestedAt,
          returnCode: c.returnCode,
        );
      }
      return c;
    }).toList();
  }
}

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
