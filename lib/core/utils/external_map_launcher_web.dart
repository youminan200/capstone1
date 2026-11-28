import 'package:web/web.dart' as web;

/// Synchronously launches an external map URL on web without `async`/`await`,
/// preserving iOS Safari / KakaoTalk WKWebView user-gesture activation.
Future<bool> launchExternalMapUrl(String url) {
  try {
    final ua = web.window.navigator.userAgent.toLowerCase();
    final isInAppWebView = ua.contains('kakaotalk') ||
        ua.contains('naver') ||
        ua.contains('instagram') ||
        ua.contains('fban') ||
        ua.contains('fbav') ||
        ua.contains('line');
    if (isInAppWebView) {
      web.window.location.href = url;
      return Future.value(true);
    }
    final opened = web.window.open(url, '_blank');
    if (opened == null) {
      web.window.location.href = url;
    }
    return Future.value(true);
  } catch (_) {
    try {
      web.window.location.href = url;
      return Future.value(true);
    } catch (_) {
      return Future.value(false);
    }
  }
}
