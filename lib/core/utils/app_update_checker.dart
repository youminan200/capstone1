import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:findy_app/core/network/api_service.dart';
import 'package:findy_app/core/theme/app_theme.dart';

/// Checks Vercel `version.json` on mobile app launch and prompts one-tap APK updates.
class AppUpdateChecker {
  AppUpdateChecker._();

  static const String currentVersion = '1.0.13';
  static const int currentBuildNumber = 14;
  static bool _checkedThisSession = false;

  static Future<void> checkOnce(BuildContext context) async {
    if (kIsWeb || _checkedThisSession) return;
    _checkedThisSession = true;
    await checkAndPrompt(context, silentIfUpToDate: true);
  }

  static bool _isNewerVersion(String remote, String local) {
    final rParts = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final lParts = local.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = rParts.length > lParts.length ? rParts.length : lParts.length;
    for (var i = 0; i < len; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final l = i < lParts.length ? lParts[i] : 0;
      if (r > l) return true;
      if (r < l) return false;
    }
    return false;
  }

  static Future<void> _launchUrlSafe(String rawUrl) async {
    final uri = Uri.parse(rawUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  }

  static Future<void> checkAndPrompt(
    BuildContext context, {
    bool silentIfUpToDate = false,
  }) async {
    if (kIsWeb) return;
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final ts = DateTime.now().millisecondsSinceEpoch;
      final res = await dio.get<dynamic>(
        '${ApiService.officialWebUrl}/version.json?t=$ts',
        options: Options(headers: {'Cache-Control': 'no-cache'}),
      );

      if (res.statusCode == 200 && res.data is Map) {
        final data = Map<String, dynamic>.from(res.data as Map);
        final remoteVersion = (data['version'] ?? '').toString().trim();
        final remoteBuild = int.tryParse((data['build_number'] ?? '').toString()) ?? 0;

        final hasUpdate = remoteBuild > currentBuildNumber ||
            (remoteVersion.isNotEmpty && _isNewerVersion(remoteVersion, currentVersion));

        if (!context.mounted) return;
        if (hasUpdate) {
          final displayVer = remoteVersion.isNotEmpty ? remoteVersion : '$remoteBuild';
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              title: Text('🚀 새 버전 업데이트 (v$displayVer)'),
              content: Text(
                '현재 앱 버전(v$currentVersion)보다 최신 버전(v$displayVer)이 배포되었습니다.\n'
                '지금 업데이트를 내려받아 설치하면 기존 앱 위에 바로 덮어쓰기 업데이트됩니다.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('나중에'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _launchUrlSafe('${ApiService.officialWebUrl}/download.html');
                  },
                  child: const Text('다운로드 페이지'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _launchUrlSafe(
                      '${ApiService.officialWebUrl}/Findy.apk?v=$displayVer',
                    );
                  },
                  child: const Text('지금 업데이트', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          );
          return;
        }

        if (!silentIfUpToDate) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('현재 최신 버전(v$currentVersion)을 사용 중입니다.'),
              backgroundColor: Color(0xFF15803D),
            ),
          );
        }
      }
    } catch (_) {
      if (!silentIfUpToDate && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('업데이트 서버 연결을 확인해 주세요.'),
          ),
        );
      }
    }
  }
}

