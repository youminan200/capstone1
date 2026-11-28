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

