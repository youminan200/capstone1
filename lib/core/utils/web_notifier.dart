import 'web_notifier_stub.dart'
    if (dart.library.js_interop) 'web_notifier_web.dart' as impl;

/// 웹 브라우저(Chrome/Edge/PWA) 및 크로스 플랫폼용 실시간 OS 알림 헬퍼
class WebNotifier {
  WebNotifier._();

  static Future<String> getPermission() => impl.getBrowserNotificationPermission();

  static Future<String> requestPermission() => impl.requestBrowserNotificationPermission();

  static void show({
    required String title,
    required String body,
    String? icon,
    String? tag,
  }) {
    impl.showBrowserNotification(
      title: title,
      body: body,
      icon: icon,
      tag: tag,
    );
  }
}

