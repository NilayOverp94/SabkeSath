import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.tagName,
    required this.downloadUrl,
    required this.releasePageUrl,
  });

  final String latestVersion;
  final String tagName;
  final String downloadUrl;
  final String releasePageUrl;
}

/// Checks the public GitHub latest release so sideloaded APK users get a clean
/// in-app update banner without needing the Play Store.
class UpdateChecker {
  const UpdateChecker._();

  static const _latestUrl =
      'https://api.github.com/repos/NilayOverp94/SabkeSath/releases/latest';

  static Future<AppUpdateInfo?> checkForUpdate() async {
    if (kIsWeb) return null;
    try {
      final resp = await http.get(
        Uri.parse(_latestUrl),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'SabkeSath-App',
        },
      ).timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final tag = (data['tag_name'] as String? ?? '').trim();
      final remoteVersion = tag.replaceFirst(RegExp(r'^v'), '');
      if (!_isNewer(remoteVersion, AppConfig.appVersion)) return null;

      final assets = (data['assets'] as List<dynamic>? ?? const []);
      String? apkUrl;
      for (final a in assets) {
        final m = a as Map<String, dynamic>;
        final name = (m['name'] as String? ?? '').toLowerCase();
        if (name.endsWith('.apk')) {
          apkUrl = m['browser_download_url'] as String?;
          break;
        }
      }
      final htmlUrl = data['html_url'] as String? ??
          'https://github.com/NilayOverp94/SabkeSath/releases';
      return AppUpdateInfo(
        latestVersion: remoteVersion,
        tagName: tag,
        downloadUrl: apkUrl ?? htmlUrl,
        releasePageUrl: htmlUrl,
      );
    } catch (_) {
      return null;
    }
  }

  static bool _isNewer(String remote, String current) {
    List<int> parse(String s) => s
        .split(RegExp(r'[^0-9]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => int.tryParse(p) ?? 0)
        .toList();
    final r = parse(remote);
    final c = parse(current);
    final len = r.length > c.length ? r.length : c.length;
    for (var i = 0; i < len; i++) {
      final rv = i < r.length ? r[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (rv != cv) return rv > cv;
    }
    return false;
  }
}
