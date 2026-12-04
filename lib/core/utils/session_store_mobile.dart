import 'package:flutter/services.dart';

const MethodChannel _sessionChannel = MethodChannel('kr.findy.lostfound/secure_session');

Future<void> saveRawSession(String jsonStr) async {
  try {
    await _sessionChannel.invokeMethod<bool>('save', {'value': jsonStr});
  } catch (_) {}
}

Future<String?> readRawSession() async {
  try {
    return await _sessionChannel.invokeMethod<String>('read');
  } catch (_) {
    return null;
  }
}

Future<void> clearRawSession() async {
  try {
    await _sessionChannel.invokeMethod<bool>('clear');
  } catch (_) {}
}

