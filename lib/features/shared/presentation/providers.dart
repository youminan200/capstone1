import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:findy_app/core/utils/local_cache.dart';
import 'package:findy_app/core/utils/location_service.dart';
import 'package:findy_app/core/network/api_service.dart';
import '../domain/entities.dart';

/// 물품 상태 관리 StateNotifier (실제 서버 DB 및 로컬 캐시 기반)
class ItemsNotifier extends StateNotifier<List<LostFoundItemEntity>> {
  static const _cacheKey = 'findy_items_prod_v1';
  bool _isLoadingDb = false;

  ItemsNotifier() : super(const []) {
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
          state = cached;
        }
      }
    } catch (_) {}
  }

  void _saveCache() {
    try {
      LocalCache.write(_cacheKey, jsonEncode(state.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> loadFromDb() async {
    if (_isLoadingDb) return;
    _isLoadingDb = true;
    try {
      final dbItems = await ApiService.instance.fetchItemsOrNull();
      if (dbItems != null) {
        state = dbItems;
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
  RegisteredUsersNotifier() : super(const []);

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
  static const _cacheKey = 'findy_claims_prod_v1';
  bool _isLoadingDb = false;

  ClaimsNotifier() : super(const []) {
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
          state = cached;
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
      final remote = await ApiService.instance.fetchClaimsOrNull();
      if (remote != null) {
        state = remote;
        _saveCache();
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
      id: 'notif-welcome',
      title: '✨ Findy에 오신 것을 환영합니다!',
      message: '분실물이나 습득물을 등록하면 AI 사진 분석과 실시간 지도로 빠르게 매칭해 드립니다.',
      createdAt: DateTime.now(),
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
