import 'package:web/web.dart' as web;

const String _webSessionKey = 'findy_session_v1';

Future<void> saveRawSession(String jsonStr) async {
  try {
    web.window.localStorage.setItem(_webSessionKey, jsonStr);
  } catch (_) {}
}

Future<String?> readRawSession() async {
  try {
    return web.window.localStorage.getItem(_webSessionKey);
  } catch (_) {
    return null;
  }
}

Future<void> clearRawSession() async {
  try {
    web.window.localStorage.removeItem(_webSessionKey);
  } catch (_) {}
}

