/// 개인정보(주민등록번호·카드번호·휴대전화 등) 자동 마스킹 및 입력 검증 유틸리티
class PiiSanitizer {
  PiiSanitizer._();

  static final RegExp _rrnPattern = RegExp(r'\b\d{6}-?[1-4]\d{6}\b');
  static final RegExp _cardPattern = RegExp(r'\b(?:\d{4}[-\s]?){3}\d{4}\b');
  static final RegExp _phonePattern = RegExp(r'\b01[016789]-?\d{3,4}-?\d{4}\b');
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _letterPattern = RegExp(r'[A-Za-z]');
  static final RegExp _digitPattern = RegExp(r'\d');

  /// 공개 게시글 및 1:1 채팅에서 민감한 개인정보 패턴을 자동으로 마스킹합니다.
  static String maskSensitiveInfo(String input) {
    if (input.isEmpty) return input;
    var sanitized = input.replaceAll(_rrnPattern, '******-*******');
    sanitized = sanitized.replaceAll(_cardPattern, '****-****-****-****');
    sanitized = sanitized.replaceAll(_phonePattern, '010-****-****');
    return sanitized;
  }

  /// 입력값에 마스킹이 필요한 민감 패턴이 포함되어 있는지 확인합니다.
  static bool containsSensitiveInfo(String input) {
    return maskSensitiveInfo(input) != input;
  }

  /// 비밀번호 강도 검증 (8자 이상 + 영문자/숫자 포함)
  static String? validatePasswordStrength(String password) {
    if (password.length < 8) {
      return '보안을 위해 비밀번호는 8자 이상이어야 합니다.';
    }
    if (!_letterPattern.hasMatch(password) || !_digitPattern.hasMatch(password)) {
      return '보안을 위해 비밀번호에 영문자와 숫자를 모두 포함해 주세요.';
    }
    return null;
  }

  /// 이메일 형식 검증
  static String? validateEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty || !_emailPattern.hasMatch(trimmed)) {
      return '올바른 이메일 주소를 입력해 주세요.';
    }
    return null;
  }
}

