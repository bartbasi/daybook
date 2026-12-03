// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:io';

import 'package:daybook/strings.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 7.1: the screen that Health Connect opens is native (no Flutter
// engine). Its words and its manifest entries are checked here, as text,
// because the native build only runs in CI.

const _res = 'android/app/src/main/res/values/strings.xml';
const _manifestPath = 'android/app/src/main/AndroidManifest.xml';
const _rationale = 'androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE';

String _native(String xml, String name) {
  final m = RegExp(
    '<string name="$name">(.*?)</string>',
    dotAll: true,
  ).firstMatch(xml);
  expect(m, isNotNull, reason: 'strings.xml has $name');
  return m!.group(1)!.replaceAll(r'\n', '\n');
}

/// The text of the first `<tag ... android:name=".Name" ...> ... </tag>`.
String _element(String manifest, String tag, String name) {
  final m = RegExp(
    '<$tag\\b[^>]*android:name="$name"[^>]*>.*?</$tag>',
    dotAll: true,
  ).firstMatch(manifest);
  expect(m, isNotNull, reason: 'the manifest has $tag $name');
  return m!.group(0)!;
}

void main() {
  late String manifest;
  setUp(() => manifest = File(_manifestPath).readAsStringSync());

  test('the native text says the same as the in-app text', () {
    final xml = File(_res).readAsStringSync();
    expect(_native(xml, 'health_privacy_title'), S.healthPrivacyTitle);
    expect(_native(xml, 'health_privacy_text'), S.healthPrivacyText);
  });

  test('the text says it reads only, keeps steps out, and sends nothing', () {
    expect(S.healthPrivacyText, contains('only reads'));
    expect(S.healthPrivacyText, contains('lists Steps as well'));
    expect(S.healthPrivacyText, contains('does not keep step counts'));
    expect(S.healthPrivacyText, contains('Nothing is sent anywhere else'));
  });

  test('Health Connect\'s rationale action opens the native activity', () {
    final activity = _element(manifest, 'activity', r'\.PrivacyActivity');
    expect(activity, contains(_rationale));
    expect(activity, contains('android:exported="true"'));
  });

  test('the permission usage alias points at the native activity', () {
    final alias = _element(
      manifest,
      'activity-alias',
      'ViewPermissionUsageActivity',
    );
    expect(alias, contains('android:targetActivity=".PrivacyActivity"'));
    expect(alias, contains('android.intent.action.VIEW_PERMISSION_USAGE'));
    expect(alias, contains('android.intent.category.HEALTH_PERMISSIONS'));
    expect(alias, contains('android.permission.START_VIEW_PERMISSION_USAGE'));
  });

  test('the main activity no longer answers either request', () {
    final main = _element(manifest, 'activity', r'\.MainActivity');
    expect(main, isNot(contains(_rationale)));
    expect(main, isNot(contains('VIEW_PERMISSION_USAGE')));
    // Only one place names the rationale action, and no <queries> entry does.
    expect(RegExp(_rationale).allMatches(manifest), hasLength(1));
    final queries = RegExp(
      '<queries>.*?</queries>',
      dotAll: true,
    ).firstMatch(manifest)!.group(0)!;
    expect(queries, isNot(contains('health.ACTION')));
    expect(queries, contains('com.google.android.apps.healthdata'));
  });

  test('MainActivity has nothing but the fragment activity', () {
    final kt = File(
      'android/app/src/main/kotlin/io/github/bartbasi/daybook/MainActivity.kt',
    ).readAsStringSync();
    expect(kt, contains('class MainActivity : FlutterFragmentActivity()'));
    expect(kt, isNot(contains('MethodChannel')));
    expect(kt, isNot(contains('daybook/launch')));
    expect(File('lib/platform/launch_intent.dart').existsSync(), isFalse);
  });

  test('the native screen has a light and a dark theme, named on it', () {
    final activity = _element(manifest, 'activity', r'\.PrivacyActivity');
    expect(activity, contains('android:theme="@style/PrivacyTheme"'));
    final light = File(
      'android/app/src/main/res/values/styles.xml',
    ).readAsStringSync();
    final dark = File(
      'android/app/src/main/res/values-night/styles.xml',
    ).readAsStringSync();
    expect(
      light,
      contains(
        'name="PrivacyTheme" '
        'parent="@android:style/Theme.DeviceDefault.Light.DarkActionBar"',
      ),
    );
    expect(
      dark,
      contains(
        'name="PrivacyTheme" parent="@android:style/Theme.DeviceDefault"',
      ),
    );
    // DayNight needs API 29 and minSdk is 26.
    expect(light + dark, isNot(contains('DayNight')));
  });

  test('the native activity starts no Flutter engine and reads no network',
      () {
    final kt = File(
      'android/app/src/main/kotlin/io/github/bartbasi/daybook/PrivacyActivity.kt',
    ).readAsStringSync();
    expect(kt, isNot(contains('flutter')));
    expect(kt, isNot(contains('java.net')));
  });
}
