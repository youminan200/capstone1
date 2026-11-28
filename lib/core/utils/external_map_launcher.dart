import 'external_map_launcher_stub.dart'
    if (dart.library.js_interop) 'external_map_launcher_web.dart' as impl;

/// Cross-platform launcher for KakaoMap directions, KakaoMap view, and Google Maps directions.
class ExternalMapLauncher {
  const ExternalMapLauncher._();

  /// Removes emojis and path-breaking characters so KakaoMap `/link/` URLs parse reliably.
  static String sanitizePlaceName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s\-()·]', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return '목적지';
    return cleaned.length > 40 ? cleaned.substring(0, 40).trim() : cleaned;
  }

  static Future<bool> openKakaoDirections({
    required String name,
    required double lat,
    required double lng,
  }) {
    final encoded = Uri.encodeComponent(sanitizePlaceName(name));
    final url = 'https://map.kakao.com/link/to/$encoded,$lat,$lng';
    return impl.launchExternalMapUrl(url);
  }

  static Future<bool> openKakaoMap({
    required String name,
    required double lat,
    required double lng,
  }) {
    final encoded = Uri.encodeComponent(sanitizePlaceName(name));
    final url = 'https://map.kakao.com/link/map/$encoded,$lat,$lng';
    return impl.launchExternalMapUrl(url);
  }

  static Future<bool> openGoogleDirections({
    required double lat,
    required double lng,
  }) {
    final url = 'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng';
    return impl.launchExternalMapUrl(url);
  }
}

