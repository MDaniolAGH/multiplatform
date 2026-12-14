// Host configuration for the OPTIONAL real-backend route (mood-tracker-api
// on this computer, over plain HTTP). The default demo, lib/main_mock.dart,
// needs none of it.
//
// The checkpoints ship without platform folders. After
//
//   flutter create --platforms=android,ios .
//
// run, in the project folder:
//
//   dart run tool/configure_host.dart           # applies the settings
//   dart run tool/configure_host.dart --check   # only checks them
//
// Both are safe to run again. The check exits with code 1 and says what is
// missing.
//
// What it does:
// - Android emulator (config/dev-android.json, http://10.0.2.2:8000): Android
//   blocks plain HTTP by default for apps that target Android 9 or newer. A
//   network security configuration in the DEBUG source set allows it for the
//   domain 10.0.2.2 only. A release build is never changed.
// - iOS Simulator (config/dev.json, http://localhost:8000): nothing to change;
//   use the name localhost, not 127.0.0.1. The check looks at config/dev.json.
// - macOS, only if a macos/ folder exists: a sandboxed app needs the
//   com.apple.security.network.client entitlement for any request; added to
//   both entitlements files.

import 'dart:io';

const _securityConfigPath =
    'android/app/src/debug/res/xml/network_security_config.xml';
const _debugManifestPath = 'android/app/src/debug/AndroidManifest.xml';
const _mainManifestPath = 'android/app/src/main/AndroidManifest.xml';
const _macEntitlements = [
  'macos/Runner/DebugProfile.entitlements',
  'macos/Runner/Release.entitlements',
];

const _securityConfig = '''<?xml version="1.0" encoding="utf-8"?>
<!-- Debug builds only (src/debug): plain HTTP to the computer that runs
     mood-tracker-api, which the Android emulator reaches as 10.0.2.2.
     Added by tool/configure_host.dart. Never copy this into src/main. -->
<network-security-config>
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="false">10.0.2.2</domain>
    </domain-config>
</network-security-config>
''';

const _applicationElement =
    '    <application android:networkSecurityConfig="@xml/network_security_config" />';

const _networkClientKey = '<key>com.apple.security.network.client</key>';

void main(List<String> arguments) {
  final checkOnly = arguments.contains('--check');
  if (!['android', 'ios', 'macos'].any((dir) => Directory(dir).existsSync())) {
    _fail([
      'No android/, ios/ or macos/ folder here. Run this in the project '
          'folder, after: flutter create --platforms=android,ios .',
    ], fix: 'flutter create --platforms=android,ios . (then run this again)');
  }
  if (!checkOnly) _apply();
  final problems = _check();
  if (problems.isNotEmpty) _fail(problems);
  stdout.writeln(
    'Host configuration OK for the real backend: '
    '${checkOnly ? 'checked' : 'applied and checked'}.',
  );
}

void _apply() {
  if (Directory('android').existsSync()) {
    final config = File(_securityConfigPath);
    if (!config.existsSync() || config.readAsStringSync() != _securityConfig) {
      config
        ..createSync(recursive: true)
        ..writeAsStringSync(_securityConfig);
      stdout.writeln('Wrote $_securityConfigPath');
    }
    final manifest = File(_debugManifestPath);
    final text = manifest.readAsStringSync();
    if (!text.contains('android:networkSecurityConfig')) {
      manifest.writeAsStringSync(
        text.replaceFirst('</manifest>', '$_applicationElement\n</manifest>'),
      );
      stdout.writeln('Updated $_debugManifestPath');
    }
  }
  for (final path in _macEntitlements) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final text = file.readAsStringSync();
    if (text.contains(_networkClientKey)) continue;
    file.writeAsStringSync(
      text.replaceFirst('</dict>', '\t$_networkClientKey\n\t<true/>\n</dict>'),
    );
    stdout.writeln('Updated $path');
  }
}

/// What is missing or wrong, as sentences for the user.
List<String> _check() {
  final problems = <String>[];
  if (Directory('android').existsSync()) {
    final config = File(_securityConfigPath);
    if (!config.existsSync() ||
        !config.readAsStringSync().contains(
          '<domain includeSubdomains="false">10.0.2.2</domain>',
        )) {
      problems.add(
        'Android: $_securityConfigPath is missing or does not allow '
        '10.0.2.2. The emulator cannot reach http://10.0.2.2:8000.',
      );
    }
    final debug = File(_debugManifestPath);
    if (!debug.existsSync() ||
        !debug.readAsStringSync().contains(
          'android:networkSecurityConfig="@xml/network_security_config"',
        )) {
      problems.add(
        'Android: $_debugManifestPath does not use the network security '
        'configuration.',
      );
    }
    final main = File(_mainManifestPath);
    if (main.existsSync()) {
      final text = main.readAsStringSync();
      if (text.contains('usesCleartextTraffic="true"') ||
          text.contains('networkSecurityConfig')) {
        problems.add(
          'Android: $_mainManifestPath allows plain HTTP for every build, '
          'including release. Remove it: the debug configuration is enough.',
        );
      }
    }
  }
  for (final path in _macEntitlements) {
    final file = File(path);
    if (file.existsSync() &&
        !file.readAsStringSync().contains(_networkClientKey)) {
      problems.add('macOS: $path lacks com.apple.security.network.client.');
    }
  }
  final devConfig = File('config/dev.json');
  if (devConfig.existsSync() &&
      devConfig.readAsStringSync().contains('127.0.0.1')) {
    problems.add(
      'iOS Simulator: config/dev.json uses 127.0.0.1. Use '
      'http://localhost:8000: App Transport Security does not allow plain '
      'HTTP to IP addresses.',
    );
  }
  return problems;
}

Never _fail(
  List<String> problems, {
  String fix = 'dart run tool/configure_host.dart',
}) {
  stderr.writeln('Host configuration for the real backend is NOT complete:');
  for (final problem in problems) {
    stderr.writeln('- $problem');
  }
  stderr.writeln('Fix: $fix');
  exit(1);
}
