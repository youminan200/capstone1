import 'package:web/web.dart' as web;

String? readCache(String key) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeCache(String key, String value) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {}
}

void removeCache(String key) {
  try {
    web.window.localStorage.removeItem(key);
  } catch (_) {}
}

void clearSensitiveCaches() {
  try {
    final storage = web.window.localStorage;
    storage.removeItem('findy_claims_v1');
    final keysToRemove = <String>[];
    for (var i = 0; i < storage.length; i++) {
      final k = storage.key(i);
      if (k != null &&
          (k.startsWith('findy_chat_') || k.startsWith('findy_session_'))) {
        keysToRemove.add(k);
      }
    }
    for (final k in keysToRemove) {
      storage.removeItem(k);
    }
  } catch (_) {}
}
