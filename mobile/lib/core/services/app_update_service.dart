import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// New release info read from the latest GitHub release.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.apkUrl,
    required this.releaseNotes,
    required this.force,
  });

  final String latestVersion;
  final String currentVersion;
  final String apkUrl;
  final String releaseNotes;

  /// True when the release notes contain the FORCE_UPDATE or CRITICAL marker.
  final bool force;

  String get key => latestVersion;
}

class InstalledAppVersion {
  const InstalledAppVersion({required this.version, required this.build});

  final String version;
  final String build;
}

/// Checks the latest GitHub release for a newer Android APK.
///
/// The release tag must look like `v1.0.5`, and the release must have one
/// `.apk` asset. Network and parse failures return null so the app never
/// blocks on the update check. The check only runs on Android.
class AppUpdateService {
  static const String defaultRepo =
      'Tadi12/MediConnect-Ethiopia-Healthcare-Appointment-System-';

  AppUpdateService({
    http.Client? client,
    Future<InstalledAppVersion> Function()? installedVersion,
    this.repo = defaultRepo,
    bool? isAndroid,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client(),
       _installedVersion = installedVersion ?? _readInstalledVersion,
       _isAndroid = isAndroid ?? (!kIsWeb && Platform.isAndroid);

  final http.Client _client;
  final Future<InstalledAppVersion> Function() _installedVersion;
  final String repo;
  final bool _isAndroid;
  final Duration timeout;

  static final RegExp _forceMarker = RegExp(
    r'\b(FORCE_UPDATE|CRITICAL)\b',
    caseSensitive: false,
  );

  static Future<InstalledAppVersion> _readInstalledVersion() async {
    final info = await PackageInfo.fromPlatform();
    return InstalledAppVersion(version: info.version, build: info.buildNumber);
  }

  Future<AppUpdateInfo?> checkForUpdate() async {
    if (!_isAndroid) return null;
    try {
      final response = await _client
          .get(
            Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'MediConnect-App',
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) return null;
      if (body['draft'] == true || body['prerelease'] == true) return null;

      final latestVersion = _normalizeVersion(
        (body['tag_name'] as String?) ?? '',
      );
      if (latestVersion.isEmpty) return null;

      final assets = body['assets'];
      if (assets is! List) return null;
      String apkUrl = '';
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = ((asset['name'] as String?) ?? '').toLowerCase();
        final url = ((asset['browser_download_url'] as String?) ?? '').trim();
        if (name.endsWith('.apk') && url.isNotEmpty) {
          apkUrl = url;
          break;
        }
      }
      if (apkUrl.isEmpty) return null;

      final installed = await _installedVersion();
      if (_compareVersions(latestVersion, installed.version) <= 0) {
        return null;
      }

      final notes = ((body['body'] as String?) ?? '').trim();
      return AppUpdateInfo(
        latestVersion: latestVersion,
        currentVersion: installed.version,
        apkUrl: apkUrl,
        releaseNotes: _visibleNotes(notes),
        force: _forceMarker.hasMatch(notes),
      );
    } catch (_) {
      return null;
    }
  }

  /// Removes the leading `v` and any build suffix (for example `+5`).
  static String _normalizeVersion(String raw) {
    var value = raw.trim();
    if (value.startsWith('v') || value.startsWith('V')) {
      value = value.substring(1);
    }
    final plus = value.indexOf('+');
    if (plus >= 0) value = value.substring(0, plus);
    return value.trim();
  }

  /// Compares dotted numeric versions. Returns <0, 0, or >0.
  static int _compareVersions(String a, String b) {
    List<int> parts(String v) =>
        v.split(RegExp(r'[.\-]')).map((p) => int.tryParse(p) ?? 0).toList();
    final left = parts(_normalizeVersion(a));
    final right = parts(_normalizeVersion(b));
    final length = left.length > right.length ? left.length : right.length;
    for (var i = 0; i < length; i++) {
      final l = i < left.length ? left[i] : 0;
      final r = i < right.length ? right[i] : 0;
      if (l != r) return l.compareTo(r);
    }
    return 0;
  }

  /// Hides marker-only lines such as `FORCE_UPDATE` from the shown notes.
  static String _visibleNotes(String notes) {
    return notes
        .split('\n')
        .where((line) {
          final cleaned = line.replaceAll(RegExp(r'[\s\W_]+'), '');
          final upper = cleaned.toUpperCase();
          return upper != 'FORCEUPDATE' && upper != 'CRITICAL';
        })
        .join('\n')
        .trim();
  }
}
