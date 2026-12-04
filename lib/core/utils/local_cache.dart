import 'local_cache_stub.dart' if (dart.library.js_interop) 'local_cache_web.dart' as impl;

/// 크로스 플랫폼(웹 localStorage / 모바일 no-op) 경량 캐시 헬퍼
class LocalCache {
  LocalCache._();

  static String? read(String key) => impl.readCache(key);
  static void write(String key, String value) => impl.writeCache(key, value);
  static void remove(String key) => impl.removeCache(key);
  static void clearSensitive() => impl.clearSensitiveCaches();
}
