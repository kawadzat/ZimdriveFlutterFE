// Sync Google Maps API key from lib/core/app_config.dart to platform files.
// Run: dart run tool/sync_google_api_key.dart

import 'dart:io';

void main() {
  final configPath = 'lib/core/app_config.dart';
  final config = File(configPath).readAsStringSync();
  final match = RegExp(r"googleMapsApiKey\s*=\s*'([^']+)'").firstMatch(config);
  if (match == null) {
    stderr.writeln('Could not find googleMapsApiKey in $configPath');
    exit(1);
  }
  final key = match.group(1)!;

  String updateManifest(String s) => s.replaceAll(
      RegExp(r'(com\.google\.android\.geo\.API_KEY"[^>]*android:value=")[^"]*"'),
      r'$1' + key + '"');
  String updateAppDelegate(String s) => s.replaceAll(
      RegExp(r'GMSServices\.provideAPIKey\("[^"]*"\)'),
      'GMSServices.provideAPIKey("$key")');
  String updateIndexHtml(String s) =>
      s.replaceAll(RegExp(r'key=[A-Za-z0-9_-]+'), 'key=$key');

  final updates = <String, String Function(String)>{
    'android/app/src/main/AndroidManifest.xml': updateManifest,
    'ios/Runner/AppDelegate.swift': updateAppDelegate,
    'web/index.html': updateIndexHtml,
  };

  for (final entry in updates.entries) {
    final path = entry.key;
    final update = entry.value;
    final file = File(path);
    if (!file.existsSync()) {
      stderr.writeln('File not found: $path');
      continue;
    }
    file.writeAsStringSync(update(file.readAsStringSync()));
    print('Updated $path');
  }
}
