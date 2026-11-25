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
  });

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
  });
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
