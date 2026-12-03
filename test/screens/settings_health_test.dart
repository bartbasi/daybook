// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/settings_data.dart';
import 'package:daybook/platform/health_sync.dart';
import 'package:daybook/strings.dart';
import 'package:drift/drift.dart' show Value;
import 'package:daybook/data/database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'settings_harness.dart';

// Tasks 7.2: the health section of Settings, and the source labels on rows
// that came from the health store.

const _denied = HealthStoreException(HealthFailure.denied);
const _failed = HealthStoreException(HealthFailure.failed);

void main() {
  final h = SettingsHarness()..register();

  final master = find.widgetWithText(SwitchListTile, 'Sync with Health Connect');
  final weights = find.widgetWithText(SwitchListTile, S.healthReadWeights);
  final workouts = find.widgetWithText(SwitchListTile, S.healthReadWorkouts);

  Future<void> toggle(WidgetTester tester, Finder f) async {
    await h.tapOn(tester, f);
    // A read runs behind the permission screen: let it end.
    await settle(tester);
  }

  h.appTest('with sync off the screen is off and nothing calls the health '
      'plugin', (tester) async {
    await h.openApp(tester, fakeStore: false);
    await h.openSettings(tester);
    expect(find.text('Health Connect'), findsWidgets);
    expect(find.text(S.healthOffText('Health Connect')), findsOneWidget);
    expect(find.text(S.healthReadWeights), findsNothing);
    expect(tester.widget<SwitchListTile>(master).value, isFalse);
    // Not at start, not on opening Settings.
    expect(h.healthChannel, isEmpty);
  });

  h.appTest('turning it on asks the system first, then reads, then shows the '
      'switches and the last read time', (tester) async {
    h.store.weights = [
      HealthWeight(
        id: 'w1',
        atUtcMs: at('2026-11-12', 7, 0).utcMs,
        kg: 80,
      ),
    ];
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    expect(h.store.calls, ['access', 'weights', 'workouts']);
    expect(find.text(S.healthOnText('Health Connect')), findsOneWidget);
    expect(weights, findsOneWidget);
    expect(workouts, findsOneWidget);
    expect(tester.widget<SwitchListTile>(weights).value, isTrue);
    expect(find.text('Last read 5:29 pm'), findsOneWidget);
    expect(
      find.text('Sync is on. Added 1 weigh-in and 0 workouts.'),
      findsOneWidget,
    );
    expect((await h.real(tester, () => h.db.getHealthSettings())).on, isTrue);
    expect(
      (await h.real(tester, () => h.db.select(h.db.weightEntries).get())),
      hasLength(1),
    );
  });

  h.appTest('refused: it stays off and says where access is given', (
    tester,
  ) async {
    h.store.access = HealthAccess.refused;
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    expect(find.text(S.healthDenied(false)), findsOneWidget);
    expect(tester.widget<SwitchListTile>(master).value, isFalse);
    expect((await h.real(tester, () => h.db.getHealthSettings())).on, isFalse);
    expect(h.store.calls, ['access']);
  });

  h.appTest('unavailable: it stays off and says Health Connect can be '
      'installed', (tester) async {
    h.store.access = HealthAccess.unavailable;
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    expect(find.text(S.healthUnavailable(false)), findsOneWidget);
    expect(
      S.healthUnavailable(false),
      'Health Connect is not available on this phone, or needs an update. '
      'Sync is still off. On Android 9 to 13 you can get it from the Play '
      'Store.',
    );
    expect(tester.widget<SwitchListTile>(master).value, isFalse);
    expect(h.store.calls, ['access']);
  });

  h.appTest('a turn-on that failed before sync came on does not promise a '
      'retry', (tester) async {
    h.store.accessError = const HealthStoreException(HealthFailure.failed);
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    expect(find.text(S.healthStillOff), findsOneWidget);
    expect(S.healthStillOff, 'Sync is still off. Try again.');
    expect(find.textContaining('try again later'), findsNothing);
    expect(tester.widget<SwitchListTile>(master).value, isFalse);
    expect((await h.real(tester, () => h.db.getHealthSettings())).on, isFalse);
  });

  h.appTest('a read that failed after sync came on says it will try again '
      'later', (tester) async {
    h.store.weightsError = _failed;
    h.store.workoutsError = _failed;
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    expect(find.text(S.healthFailed), findsOneWidget);
    expect(find.text(S.healthStillOff), findsNothing);
    expect(tester.widget<SwitchListTile>(master).value, isTrue);
  });

  h.appTest('a type that is not allowed says so and sync stays on', (
    tester,
  ) async {
    h.store.weightsError = _denied;
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    expect(
      find.textContaining('Read weigh-ins: access was not given.'),
      findsOneWidget,
    );
    expect((await h.real(tester, () => h.db.getHealthSettings())).on, isTrue);
  });

  h.appTest('each type turns off and on on its own', (tester) async {
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    h.store.calls.clear();
    await toggle(tester, weights);
    expect(find.text('Read weigh-ins is off.'), findsOneWidget);
    var s = await h.real(tester, () => h.db.getHealthSettings());
    expect(s.weights, isFalse);
    expect(s.workouts, isTrue);
    expect(s.on, isTrue);
    expect(tester.widget<SwitchListTile>(weights).value, isFalse);
    expect(tester.widget<SwitchListTile>(workouts).value, isTrue);
    expect(h.store.calls, isEmpty);
    await toggle(tester, weights);
    // Turning it back on reads that type, and only that type.
    expect(h.store.calls, ['weights']);
    expect(find.text('Read weigh-ins is on. Added 0.'), findsOneWidget);
    await toggle(tester, workouts);
    s = await h.real(tester, () => h.db.getHealthSettings());
    expect(s.workouts, isFalse);
    expect(s.weights, isTrue);
    expect(find.text('Read workouts is off.'), findsOneWidget);
  });

  h.appTest('the main switch turns sync off, and the type switches go', (
    tester,
  ) async {
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    await toggle(tester, master);
    expect(find.text(S.healthOffDone), findsOneWidget);
    expect((await h.real(tester, () => h.db.getHealthSettings())).on, isFalse);
    expect(weights, findsNothing);
    expect(find.text(S.healthOffText('Health Connect')), findsOneWidget);
  });

  h.appTest('Last read says the day when it is not today, and Not read yet '
      'when there is none', (tester) async {
    // Reads fail, so the times stay as they were set.
    h.store.weightsError = _failed;
    h.store.workoutsError = _failed;
    await h.real(tester, () async {
      await h.db.setHealthOn(true);
      await h.db.setHealthLastRead(
        HealthType.weights,
        at('2026-11-11', 7, 5).utcMs,
      );
    });
    await h.openApp(tester);
    await h.openSettings(tester);
    expect(find.text('Last read Wed, Nov 11, 7:05 am'), findsOneWidget);
    await h.real(tester, () async {
      await h.db.setHealthLastRead(HealthType.weights, null);
    });
    await settle(tester);
    expect(find.text(S.healthNotReadYet), findsOneWidget);
  });

  h.appTest('How uses health data opens the privacy text', (tester) async {
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, find.text(S.healthPrivacyRow));
    expect(find.text(S.healthPrivacyText), findsOneWidget);
  });

  h.appTest('on iPhone the section says Apple Health and that access is '
      'managed in the Health app', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    h.store = FakeStore(source: 'apple_health');
    await h.openApp(tester);
    await h.openSettings(tester);
    expect(find.text('Sync with Apple Health'), findsOneWidget);
    expect(find.text(S.healthOffText('Apple Health')), findsOneWidget);
    expect(find.textContaining('Health Connect'), findsNothing);
    await toggle(tester, find.widgetWithText(SwitchListTile, 'Sync with Apple Health'));
    expect(find.text(S.healthIosManaged), findsOneWidget);
    await h.tapOn(tester, find.text(S.healthPrivacyRow));
    expect(find.text(S.healthPrivacyTextApple), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  h.appTest('each switch says what it controls and its state', (tester) async {
    final handle = tester.ensureSemantics();
    await h.openApp(tester);
    await h.openSettings(tester);
    await toggle(tester, master);
    for (final (f, label) in [
      (master, 'Sync with Health Connect'),
      (weights, S.healthReadWeights),
      (workouts, S.healthReadWorkouts),
    ]) {
      final d = tester.getSemantics(f);
      expect(d.label, contains(label), reason: label);
      expect(d.getSemanticsData().toString(), contains('hasToggledState'),
          reason: label);
      expect(d.getSemanticsData().toString(), contains('isToggled'),
          reason: label);
    }
    handle.dispose();
  });

  // Source labels.

  h.appTest('a weigh-in and a cardio session read from the health store say '
      'so on the Weight tab and on Home', (tester) async {
    await h.real(tester, () async {
      Future<void> weigh(String src, String id, int h2) =>
          h.db.into(h.db.weightEntries).insert(
            WeightEntriesCompanion.insert(
              localDate: '2026-11-12',
              measuredAtMs: at('2026-11-12', h2, 0).utcMs,
              tzOffsetMinutes: -360,
              weightKg: 80,
              source: Value(src),
              sourceId: Value(id),
              createdAtMs: 1,
              updatedAtMs: 1,
            ),
          );
      await weigh('health_connect', 'a', 6);
      await weigh('apple_health', 'b', 7);
      await weigh('manual', 'c', 8);
      Future<void> run(String src, String id, int h2) =>
          h.db.into(h.db.cardioSessions).insert(
            CardioSessionsCompanion.insert(
              localDate: '2026-11-12',
              startedAtMs: at('2026-11-12', h2, 0).utcMs,
              tzOffsetMinutes: -360,
              activityName: 'Running',
              durationSeconds: 1800,
              source: Value(src),
              sourceId: Value(id),
            ),
          );
      await run('health_connect', 'x', 9);
      await run('apple_health', 'y', 10);
      await run('manual', 'z', 11);
    });
    await h.openApp(tester);
    // Home's exercise rows.
    expect(find.text('From Health Connect'), findsOneWidget);
    expect(find.text('From Apple Health'), findsOneWidget);
    // The Weight tab's list: only the two health rows carry a source.
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    expect(find.text('from Health Connect'), findsOneWidget);
    expect(find.text('from Apple Health'), findsOneWidget);
  });
}
