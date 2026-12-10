import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../backend/backend_config.dart';

/// This build's number, set by CI (`--dart-define=BUILD=<run number>`);
/// 0 for local builds, which never ask to update.
const currentBuild = int.fromEnvironment('BUILD');

/// Finds the build number of the newest APK on the download link.
abstract interface class UpdateSource {
  /// The newest build, or null if unknown (offline, web, Play build).
  Future<int?> latestBuild();
}

/// Never offers an update (tests, web, Play Store builds).
class NoUpdates implements UpdateSource {
  const NoUpdates();

  @override
  Future<int?> latestBuild() async => null;
}

/// Reads the `latest` GitHub release, which CI replaces on every merge:
/// its APK is named `khatma-<build>.apk`.
class GitHubReleaseUpdates implements UpdateSource {
  GitHubReleaseUpdates({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static final _apk = RegExp(r'^khatma-(\d+)\.apk$');

  @override
  Future<int?> latestBuild() async {
    try {
      final res = await _client
          .get(
            Uri.parse(BackendConfig.latestReleaseApi),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      return latestFromRelease(jsonDecode(res.body));
    } catch (_) {
      return null;
    }
  }
}

/// The build number of the APK in a GitHub release JSON, if any.
@visibleForTesting
int? latestFromRelease(Object? json) {
  if (json is! Map) return null;
  final assets = json['assets'];
  if (assets is! List) return null;
  int? best;
  for (final a in assets) {
    final name = a is Map ? a['name'] : null;
    if (name is! String) continue;
    final m = GitHubReleaseUpdates._apk.firstMatch(name);
    final n = m == null ? null : int.tryParse(m.group(1)!);
    if (n != null && (best == null || n > best)) best = n;
  }
  return best;
}

/// Whether [latest] is newer than the build running now.
bool updateAvailable(int? latest, {int current = currentBuild}) =>
    current > 0 && latest != null && latest > current;
