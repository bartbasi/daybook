// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/settings_data.dart';
import 'package:daybook/platform/health_sync.dart';
import 'package:daybook/screens/more/settings_screen.dart';
import 'package:daybook/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'settings_harness.dart';

// Task 8.2 and 7.2: Settings at the phone, cover screen and unfolded widths,
// at text scale 1 and 2. Nothing overflows or is cut off, every control is 48
// dp, and the confirmation fits.

void main() {
  final h = SettingsHarness()..register();

  void targets() {
    for (final type in [
      TextButton,
      FilledButton,
      OutlinedButton,
      SwitchListTile,
      ListTile,
      SegmentedButton<dynamic>,
    ]) {
      for (final e in find.byType(type).evaluate()) {
        final box = e.renderObject! as RenderBox;
        expect(box.size.height, greaterThanOrEqualTo(47.9), reason: '$type');
      }
    }
  }

  for (final size in [const Size(344, 700), const Size(673, 800)]) {
    for (final scale in [1.0, 2.0]) {
      h.appTest('Settings at ${size.width.toInt()} dp, text scale '
          '${scale.toInt()}: nothing overflows, targets are 48 dp', (
        tester,
      ) async {
        // Failed reads keep the screen from changing under the test.
        h.store.weightsError = const HealthStoreException(HealthFailure.failed);
        h.store.workoutsError = const HealthStoreException(HealthFailure.failed);
        await h.real(tester, () => h.db.setHealthOn(true));
        await h.openApp(tester, size: size, textScale: scale);
        await h.openSettings(tester);
        targets();
        expect(tester.takeException(), isNull);
        // Scroll to the end: the lazy list builds the rest as it comes in.
        await tester.scrollUntilVisible(
          find.text(S.healthPrivacyRow),
          200,
          scrollable: scrollIn<SettingsScreen>(),
        );
        targets();
        expect(find.text(S.healthReadWorkouts), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
