/// 사용자 도메인 엔티티
class UserEntity {
  final String id;
  final String email;
  final String name;
  final String? phoneNumber;
  final String? profileImageUrl;
  final int trustScore; // 매너/신뢰도 점수 (기본 100)
  final bool isAdmin;

  const UserEntity({
    required this.id,
    required this.email,
    required this.name,
    this.phoneNumber,
    this.profileImageUrl,
    this.trustScore = 100,
    this.isAdmin = false,
  });

  UserEntity copyWith({
    String? name,
    String? phoneNumber,
    String? profileImageUrl,
    int? trustScore,
  }) {
    return UserEntity(
      id: id,
      email: email,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      trustScore: trustScore ?? this.trustScore,
      isAdmin: isAdmin,
    );
  }
}

/// 물품 구분 (분실 vs 습득)
enum ItemType {
  lost('분실물'),
  found('습득물');

  final String label;
  const ItemType(this.label);
}

/// 물품 처리 상태
enum ItemStatus {
  registered('등록완료'),
  matching('매칭중'),
  claimed('수령신청'),
  returned('반환완료');

  final String label;
  const ItemStatus(this.label);
}

/// AI 분석 결과 특징 모델
class AiFeatureEntity {
  final String category;          // 카테고리 (전자기기, 지갑, 가방 등)
  final String primaryColor;       // 주 색상
  final String? brand;            // 브랜드 추정 (Apple, Samsung 등)
  final List<String> tags;        // 키워드 태그 (검정색, 가죽, 스티커 등)
  final double confidenceScore;   // AI 신뢰도 (0.0 ~ 1.0)
  final String? detectedText;     // OCR 추출 텍스트

  const AiFeatureEntity({
    required this.category,
    required this.primaryColor,
    this.brand,
    required this.tags,
    this.confidenceScore = 0.95,
    this.detectedText,
  });

  AiFeatureEntity copyWith({
    String? category,
    String? primaryColor,
    String? brand,
    List<String>? tags,
    double? confidenceScore,
    String? detectedText,
  }) {
    return AiFeatureEntity(
      category: category ?? this.category,
      primaryColor: primaryColor ?? this.primaryColor,
      brand: brand ?? this.brand,
      tags: tags ?? this.tags,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      detectedText: detectedText ?? this.detectedText,
    );
  }
}

/// 물품 보관 방식 / 현재 소재지 구분
enum CustodyType {
  finder('습득자 직접 보관', '습득한 사람이 직접 소지·보관 중'),
  police('경찰서/지구대 인계', '가까운 경찰서 또는 지구대·파출소 보관'),
  lostCenter('분실물 보관센터', '지하철·백화점·학교 등 유실물 센터 보관'),
  store('발견 매장/시설 데스크', '습득한 카페·식당·매장 카운터 보관'),
  searching('분실 위치 파악/추적중', '잃어버린 위치 주변 또는 습득 제보 대기중');

  final String label;
  final String description;
  const CustodyType(this.label, this.description);
}

/// 분실물/습득물 도메인 엔티티
class LostFoundItemEntity {
  final String id;
  final String title;
  final String description;
  final ItemType type;
  final ItemStatus status;
  final String category;
  final String? imageUrl;
  final String locationName;
  final double latitude;
  final double longitude;
  final DateTime date;
  final String userId;
  final String userName;
  final AiFeatureEntity? aiFeature;
  final CustodyType custodyType;
  final String custodyLocation;
  final String? verificationQuestion;
  final String? lockerDepositCode;
  final DateTime? boostedUntil;

  bool get isBoosted => boostedUntil != null && boostedUntil!.isAfter(DateTime.now());

  const LostFoundItemEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.status,
    required this.category,
    this.imageUrl,
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.date,
    required this.userId,
    required this.userName,
    this.aiFeature,
    this.custodyType = CustodyType.finder,
    this.custodyLocation = '',
    this.verificationQuestion,
    this.lockerDepositCode,
    this.boostedUntil,
  });

  LostFoundItemEntity copyWith({
    String? title,
    String? description,
    ItemType? type,
    ItemStatus? status,
    String? category,
    String? imageUrl,
    String? locationName,
    double? latitude,
    double? longitude,
    DateTime? date,
    String? userId,
    String? userName,
    AiFeatureEntity? aiFeature,
    CustodyType? custodyType,
    String? custodyLocation,
    String? verificationQuestion,
    String? lockerDepositCode,
    DateTime? boostedUntil,
  }) {
    return LostFoundItemEntity(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      status: status ?? this.status,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      locationName: locationName ?? this.locationName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      date: date ?? this.date,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      aiFeature: aiFeature ?? this.aiFeature,
      custodyType: custodyType ?? this.custodyType,
      custodyLocation: custodyLocation ?? this.custodyLocation,
      verificationQuestion: verificationQuestion ?? this.verificationQuestion,
      lockerDepositCode: lockerDepositCode ?? this.lockerDepositCode,
      boostedUntil: boostedUntil ?? this.boostedUntil,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'name': title,
      'title': title,
      'description': description,
      'type': type == ItemType.found ? 'found' : 'lost',
      'status': status.name,
      'category': category,
      'areaName': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': date.millisecondsSinceEpoch,
      'photoUri': imageUrl ?? '',
      'imageUrl': imageUrl ?? '',
      'custodyType': custodyType.name,
      'custodyLocation': custodyLocation,
      'verificationQuestion': verificationQuestion ?? '',
      'lockerDepositCode': lockerDepositCode ?? '',
      'boostedUntil': boostedUntil?.millisecondsSinceEpoch ?? 0,
    };
  }

  factory LostFoundItemEntity.fromJson(Map<String, dynamic> map) {
    final isFound = (map['type']?.toString() ?? 'found') == 'found';
    final rawImg = map['photoUri']?.toString().isNotEmpty == true
        ? map['photoUri'].toString()
        : (map['imageUrl']?.toString().isNotEmpty == true ? map['imageUrl'].toString() : null);
    final rawQuestion = map['verificationQuestion']?.toString().trim();
    final rawCode = map['lockerDepositCode']?.toString().trim();
    final ts = map['timestamp'];
    final boostMs = (map['boostedUntil'] as num?)?.toInt() ?? 0;
    return LostFoundItemEntity(
      id: map['id']?.toString() ?? 'item-${DateTime.now().millisecondsSinceEpoch}',
      title: map['title']?.toString() ?? map['name']?.toString() ?? '물품',
      description: map['description']?.toString() ?? '',
      type: isFound ? ItemType.found : ItemType.lost,
      status: _parseItemStatus(map['status']?.toString()),
      category: map['category']?.toString() ?? '기타',
      imageUrl: rawImg,
      locationName: map['areaName']?.toString() ?? map['locationName']?.toString() ?? '위치 미지정',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 36.3504,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 127.3845,
      date: ts is int && ts > 0
          ? DateTime.fromMillisecondsSinceEpoch(ts)
          : DateTime.now(),
      userId: map['userId']?.toString() ?? 'unknown',
      userName: map['userName']?.toString() ?? '사용자',
      custodyType: _parseCustodyType(map['custodyType']?.toString(), isFound),
      custodyLocation: map['custodyLocation']?.toString() ?? '',
      verificationQuestion: (rawQuestion != null && rawQuestion.isNotEmpty) ? rawQuestion : null,
      lockerDepositCode: (rawCode != null && rawCode.isNotEmpty) ? rawCode : null,
      boostedUntil: boostMs > 0 ? DateTime.fromMillisecondsSinceEpoch(boostMs) : null,
    );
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

  static ItemStatus _parseItemStatus(String? status) {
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

  String get displayCustodyInfo {
    if (custodyLocation.trim().isNotEmpty) {
      return '${custodyType.label} (${custodyLocation.trim()})';
    }
    if (type == ItemType.lost && custodyType == CustodyType.searching) {
      return '$locationName 인근 유실물센터/습득자 확인중';
    }
    return '${custodyType.label} ($locationName 인근)';
  }
}

/// 수령 요청 상태
enum ClaimStatus {
  pending('승인 대기중'),
  approved('수령 승인됨'),
  rejected('거절됨'),
  completed('반환 완료');

  final String label;
  const ClaimStatus(this.label);
}

/// 수령 요청 엔티티
class ClaimEntity {
  final String id;
  final String itemId;
  final String itemTitle;
  final String requesterId;
  final String requesterName;
  final String keeperId;
  final String reason;              // 본인 물건임을 증명하는 상세 사유
  final String? secretFeatureAnswer;// 물품의 비밀 특징 답변 (예: 케이스 안쪽 스티커)
  final ClaimStatus status;
  final DateTime requestedAt;
  final String? returnCode;         // 반환 확인 6자리 보안 코드
  final String? handoffMode;        // 'direct' | 'locker'
  final String? meetingPlace;       // 약속된 안심구역/보관함 장소
  final String? meetingSchedule;    // 약속된 날짜·시간 또는 예치PIN 정보

  const ClaimEntity({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    required this.requesterId,
    required this.requesterName,
    required this.keeperId,
    required this.reason,
    this.secretFeatureAnswer,
    required this.status,
    required this.requestedAt,
    this.returnCode,
    this.handoffMode,
    this.meetingPlace,
    this.meetingSchedule,
  });

  ClaimEntity copyWith({
    ClaimStatus? status,
    String? returnCode,
    String? handoffMode,
    String? meetingPlace,
    String? meetingSchedule,
  }) {
    return ClaimEntity(
      id: id,
      itemId: itemId,
      itemTitle: itemTitle,
      requesterId: requesterId,
      requesterName: requesterName,
      keeperId: keeperId,
      reason: reason,
      secretFeatureAnswer: secretFeatureAnswer,
      status: status ?? this.status,
      requestedAt: requestedAt,
      returnCode: returnCode ?? this.returnCode,
      handoffMode: handoffMode ?? this.handoffMode,
      meetingPlace: meetingPlace ?? this.meetingPlace,
      meetingSchedule: meetingSchedule ?? this.meetingSchedule,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'itemId': itemId,
      'itemTitle': itemTitle,
      'requesterId': requesterId,
      'requesterName': requesterName,
      'keeperId': keeperId,
      'reason': reason,
      'secretFeatureAnswer': secretFeatureAnswer ?? '',
      'status': status.name,
      'requestedAt': requestedAt.millisecondsSinceEpoch,
      'returnCode': returnCode ?? '',
      'handoffMode': handoffMode ?? '',
      'meetingPlace': meetingPlace ?? '',
      'meetingSchedule': meetingSchedule ?? '',
    };
  }

  factory ClaimEntity.fromJson(Map<String, dynamic> map) {
    final rawStatus = map['status']?.toString() ?? 'pending';
    final status = ClaimStatus.values.firstWhere(
      (s) => s.name == rawStatus,
      orElse: () => ClaimStatus.pending,
    );
    final ts = map['requestedAt'];
    String? nonEmpty(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return ClaimEntity(
      id: map['id']?.toString() ?? 'claim-${DateTime.now().millisecondsSinceEpoch}',
      itemId: map['itemId']?.toString() ?? '',
      itemTitle: map['itemTitle']?.toString() ?? '분실·습득물',
      requesterId: map['requesterId']?.toString() ?? '',
      requesterName: map['requesterName']?.toString() ?? '사용자',
      keeperId: map['keeperId']?.toString() ?? '',
      reason: map['reason']?.toString() ?? '',
      secretFeatureAnswer: nonEmpty(map['secretFeatureAnswer']),
      status: status,
      requestedAt: ts is int && ts > 0
          ? DateTime.fromMillisecondsSinceEpoch(ts)
          : DateTime.now(),
      returnCode: nonEmpty(map['returnCode']),
      handoffMode: nonEmpty(map['handoffMode']),
      meetingPlace: nonEmpty(map['meetingPlace']),
      meetingSchedule: nonEmpty(map['meetingSchedule']),
    );
  }
}

/// 1:1 안심채팅 메시지 엔티티
class ChatMessageEntity {
  final String id;
  final String roomId;
  final String itemId;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime createdAt;
  final String? handoffMode;
  final String? meetingPlace;
  final String? meetingSchedule;
  final String? lockerPin;

  const ChatMessageEntity({
    required this.id,
    required this.roomId,
    required this.itemId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.createdAt,
    this.handoffMode,
    this.meetingPlace,
    this.meetingSchedule,
    this.lockerPin,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roomId': roomId,
      'itemId': itemId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'handoffMode': handoffMode ?? '',
      'meetingPlace': meetingPlace ?? '',
      'meetingSchedule': meetingSchedule ?? '',
      'lockerPin': lockerPin ?? '',
    };
  }

  factory ChatMessageEntity.fromJson(Map<String, dynamic> map) {
    final ts = map['createdAt'];
    String? nonEmpty(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return ChatMessageEntity(
      id: map['id']?.toString() ?? 'msg-${DateTime.now().millisecondsSinceEpoch}',
      roomId: map['roomId']?.toString() ?? '',
      itemId: map['itemId']?.toString() ?? '',
      senderId: map['senderId']?.toString() ?? '',
      senderName: map['senderName']?.toString() ?? '사용자',
      text: map['text']?.toString() ?? '',
      createdAt: ts is int && ts > 0
          ? DateTime.fromMillisecondsSinceEpoch(ts)
          : DateTime.now(),
      handoffMode: nonEmpty(map['handoffMode']),
      meetingPlace: nonEmpty(map['meetingPlace']),
      meetingSchedule: nonEmpty(map['meetingSchedule']),
      lockerPin: nonEmpty(map['lockerPin']),
    );
  }
}

/// 알림 엔티티
class AppNotificationEntity {
  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool isRead;
  final String? targetRoute;

  const AppNotificationEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
    this.targetRoute,
  });

  AppNotificationEntity copyWithRead() {
    return AppNotificationEntity(
      id: id,
      title: title,
      message: message,
      createdAt: createdAt,
      isRead: true,
      targetRoute: targetRoute,
    );
  }
}
