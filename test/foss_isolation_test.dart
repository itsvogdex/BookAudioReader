import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _manifest = 'android/app/src/main/AndroidManifest.xml';
const _gradle = 'android/app/build.gradle.kts';
const _packages = r'(?:firebase|cloud_firestore|purchases_flutter|in_app_purchase|google_sign_in)(?:_\w+)*';
final _forbidden = RegExp(
  '\\b($_packages'
  r'|com\.google\.firebase|com\.revenuecat|com\.android\.billingclient'
  r'|com\.google\.android\.play\.core\.integrity|com\.google\.gms\.google-services'
  r'|com\.android\.vending\.BILLING|AD_ID|ACCESS_ADSERVICES_\w+'
  r'|com\.google\.android\.gms\.(?:analytics|measurement))\b',
);
// Include exported and conditional package URIs as well as direct imports.
final _packageUri = RegExp('package:($_packages)/');

({int dartFiles, List<String> violations}) _scan(Directory root) {
  final violations = <String>[];
  void check(File file, RegExp pattern) {
    final path = file.path.substring(root.path.length + 1).replaceAll('\\', '/');
    for (final match in pattern.allMatches(file.readAsStringSync())) {
      violations.add('$path: ${match.group(1)}');
    }
  }

  for (final path in ['pubspec.yaml', 'pubspec.lock', _manifest, _gradle]) {
    check(File('${root.path}/$path'), _forbidden);
  }
  var dartFiles = 0;
  for (final file in Directory('${root.path}/lib').listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    dartFiles++;
    check(file, _packageUri);
  }
  return (dartFiles: dartFiles, violations: violations);
}

void main() {
  test('the FOSS app has no proprietary SDKs or billing and advertising permissions', () {
    final result = _scan(Directory.current);
    expect(result.dartFiles, greaterThan(20));
    final lock = File('pubspec.lock').readAsStringSync();
    expect(lock, contains('\n  http:'));
    expect(lock, contains('\n  just_audio:'));
    expect(result.violations, isEmpty);
  });

  test('the scanner identifies each forbidden entry and its source file', () {
    final root = Directory.systemTemp.createTempSync('foss-');
    addTearDown(() => root.deleteSync(recursive: true));
    final clean = {
      'pubspec.yaml': 'dependencies:\n  http: 1.0.0',
      'pubspec.lock': 'packages:\n  http:\n    version: "1.0.0"',
      _manifest: '<uses-permission android:name="android.permission.INTERNET" />',
      _gradle: 'id("com.android.application")',
      'lib/main.dart': "import 'package:http/http.dart';",
      'lib/app/app.dart': "export 'package:flutter/widgets.dart';",
    };
    File fixture(String path) => File('${root.path}/$path');
    for (final entry in clean.entries) {
      fixture(entry.key)
        ..createSync(recursive: true)
        ..writeAsStringSync(entry.value);
    }
    expect(_scan(root).violations, isEmpty);

    for (final (path, content, token) in [
      ('pubspec.yaml', 'dependencies:\n  firebase_core: any', 'firebase_core'),
      ('pubspec.lock', 'packages:\n  purchases_flutter:\n    version: "1.0.0"', 'purchases_flutter'),
      (_manifest, '<uses-permission android:name="com.android.vending.BILLING" />', 'com.android.vending.BILLING'),
      (_manifest, '<uses-permission android:name="com.google.android.gms.permission.AD_ID" />', 'AD_ID'),
      (_gradle, 'id("com.google.gms.google-services")', 'com.google.gms.google-services'),
      (_gradle, 'implementation("com.android.billingclient:billing:1.0")', 'com.android.billingclient'),
      ('lib/main.dart', "import 'package:in_app_purchase/in_app_purchase.dart';", 'in_app_purchase'),
      ('lib/main.dart', 'import "package:google_sign_in/google_sign_in.dart";', 'google_sign_in'),
      ('lib/app/app.dart', "export 'package:cloud_firestore/cloud_firestore.dart';", 'cloud_firestore'),
    ]) {
      fixture(path).writeAsStringSync(content);
      expect(_scan(root).violations, ['$path: $token']);
      fixture(path).writeAsStringSync(clean[path]!);
    }
  });
}
