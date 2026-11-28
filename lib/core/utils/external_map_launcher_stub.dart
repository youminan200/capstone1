import 'package:url_launcher/url_launcher.dart';

/// Launches an external map or directions URL on non-web platforms.
Future<bool> launchExternalMapUrl(String url) async {
  final uri = Uri.parse(url);
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched) return true;
  } catch (_) {}
  try {
    return await launchUrl(uri, mode: LaunchMode.platformDefault);
  } catch (_) {
    return false;
  }
}

