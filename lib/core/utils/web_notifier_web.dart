import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

bool _titleFocusBound = false;
const String _defaultWebTitle = 'Findy - AI 스마트 분실물 매칭';

bool get _hasNotificationApi {
  try {
    return globalContext.has('Notification');
  } catch (_) {
    return false;
  }
}

void _ensureTitleFocusReset() {
  if (_titleFocusBound) return;
  _titleFocusBound = true;
  try {
    web.window.addEventListener(
      'focus',
      ((web.Event _) {
        web.document.title = _defaultWebTitle;
      }).toJS,
    );
  } catch (_) {}
}

void _playSoftAlertChime() {
  try {
    final ctorName = globalContext.has('AudioContext')
        ? 'AudioContext'
        : (globalContext.has('webkitAudioContext') ? 'webkitAudioContext' : null);
    if (ctorName == null) return;
    final ctor = globalContext.getProperty(ctorName.toJS) as JSFunction;
    final ctx = ctor.callAsConstructor<JSObject>();
    final osc = ctx.callMethod<JSObject>('createOscillator'.toJS);
    final gain = ctx.callMethod<JSObject>('createGain'.toJS);
    final freq = osc.getProperty<JSObject>('frequency'.toJS);
    final gainParam = gain.getProperty<JSObject>('gain'.toJS);
    final now = (ctx.getProperty<JSNumber>('currentTime'.toJS)).toDartDouble;

    osc.setProperty('type'.toJS, 'sine'.toJS);
    freq.callMethod('setValueAtTime'.toJS, 880.toJS, now.toJS);
    gainParam.callMethod('setValueAtTime'.toJS, 0.05.toJS, now.toJS);
    gainParam.callMethod('exponentialRampToValueAtTime'.toJS, 0.001.toJS, (now + 0.28).toJS);

    osc.callMethod('connect'.toJS, gain);
    gain.callMethod('connect'.toJS, ctx.getProperty<JSObject>('destination'.toJS));
    osc.callMethod('start'.toJS, now.toJS);
    osc.callMethod('stop'.toJS, (now + 0.3).toJS);
  } catch (_) {}
}

Future<String> getBrowserNotificationPermission() async {
  if (!_hasNotificationApi) return 'unsupported';
  try {
    return web.Notification.permission;
  } catch (_) {
    return 'unsupported';
  }
}

Future<String> requestBrowserNotificationPermission() async {
  if (!_hasNotificationApi) return 'unsupported';
  try {
    final res = await web.Notification.requestPermission().toDart;
    return res.toDart;
  } catch (_) {
    return 'denied';
  }
}

void showBrowserNotification({
  required String title,
  required String body,
  String? icon,
  String? tag,
}) {
  _ensureTitleFocusReset();
  try {
    web.document.title = '(새 알림) Findy';
  } catch (_) {}
  _playSoftAlertChime();

  if (!_hasNotificationApi) return;
  try {
    if (web.Notification.permission != 'granted') return;
    final options = web.NotificationOptions(
      body: body,
      icon: icon ?? '/icons/Icon-192.png',
      tag: tag ?? 'findy-alert-${DateTime.now().millisecondsSinceEpoch}',
    );
    web.Notification(title, options);
  } catch (_) {}
}
