// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/screens/more/health_privacy_screen.dart';
import 'package:daybook/strings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester tester, TargetPlatform p) async {
    debugDefaultTargetPlatformOverride = p;
    await tester.pumpWidget(
      const MaterialApp(home: HealthPrivacyScreen()),
    );
  }

  testWidgets('on Android it names Health Connect and Steps', (tester) async {
    await open(tester, TargetPlatform.android);
    expect(find.text(S.healthPrivacyText), findsOneWidget);
    expect(S.healthPrivacyText, contains('Steps'));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on iPhone it names Apple Health, no Steps, no Android',
      (tester) async {
    await open(tester, TargetPlatform.iOS);
    expect(find.text(S.healthPrivacyTextApple), findsOneWidget);
    final t = S.healthPrivacyTextApple;
    expect(t, contains('Apple Health'));
    expect(t, isNot(contains('Steps')));
    expect(t, isNot(contains('Android')));
    expect(t, isNot(contains('Health Connect')));
    debugDefaultTargetPlatformOverride = null;
  });
}
