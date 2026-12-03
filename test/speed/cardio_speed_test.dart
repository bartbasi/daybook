// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// Speed target 6 (docs/design/speed-targets.md, section 6): log a cardio
// session on one screen, with 3 counted taps and numbers. The whole app runs
// here with an in-memory database and a fixed clock (Thu, Nov 12, 2026, 5:29
// pm), and a NavigatorObserver on the real app counts the routes pushed. The
// same steps with the real keyboard run on a device in integration_test/
// flows_test.dart; the last tests here run that flow code under flutter test.
//
// The path: Home, tap Cardio (1). Running is picked and Duration has the
// cursor, so type 30. On Android the keyboard's Next action goes to Distance
// (2); on an iPhone, whose decimal pad has no Next key, a tap on Distance
// does (2). Type 3.1. Tap Save (3).

import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/goal_data.dart';
import 'package:daybook/data/met_table.dart';
import 'package:daybook/data/weight_data.dart';
import 'package:daybook/math/calorie_budget.dart';
import 'package:daybook/screens/cardio/cardio_screen.dart';
import 'package:daybook/strings.dart';
import 'package:daybook/util/units.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/flows/cardio_flow.dart';
import '../../integration_test/flows/flow_helpers.dart' show hits, tapInView;
import '../screens/workouts_harness.dart';
import 'tap_counter.dart';

class _Pushes extends NavigatorObserver {
  var count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

void main() {
  final h = WorkoutHarness()..register();

  Finder duration() => find.widgetWithText(TextField, S.cardioDuration);
  Finder distance() => find.widgetWithText(TextField, S.cardioDistance);
  Finder saveButton() => find.widgetWithText(FilledButton, S.save);
  Finder homeCardio() => find.widgetWithText(FilledButton, S.addCardio);

  bool focused(WidgetTester tester, Finder field) => tester
      .widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      )
      .focusNode
      .hasFocus;

  /// A weigh-in of 181.8 lb, a goal of 2,000 kcal, and, when [recent] is
  /// true, a Running session two days ago (so Running is the last activity,
  /// and today's exercise is 0).
  Future<void> seed(WidgetTester tester, {bool recent = true}) async {
    await h.real(tester, () async {
      await h.db.saveWeight(
        181.8,
        UnitSystem.imperial,
        at('2026-11-09', 7, 0),
      );
      await h.db.saveGoals(
        const GoalInput(
          activity: ActivityLevel.lightlyActive,
          rate: WeeklyRate.stay,
          ownCalories: 2000,
          addBackPercent: 100,
          macroMode: MacroMode.grams,
          protein: 150,
          carbs: 200,
          fat: 70,
        ),
        at('2026-11-08', 8, 0),
      );
      if (recent) {
        final table = await MetTable.load();
        await h.db.saveCardio(
          table,
          CardioInput(
            activityCode: '12050',
            durationSeconds: 1800,
            distanceMeters: milesToMeters(3.1),
          ),
          at('2026-11-10', 8, 0),
        );
      }
    });
  }

  Future<List<CardioSession>> sessions(WidgetTester tester) =>
      h.real(
        tester,
        () => (h.db.select(h.db.cardioSessions)
              ..orderBy([(c) => OrderingTerm.asc(c.id)]))
            .get(),
      );

  Future<void> waitForScreen(WidgetTester tester) async {
    await waitFor(tester, find.widgetWithText(ActionChip, S.cardioOther));
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// The keyboard of a phone, up while a field has the cursor.
  Future<void> keyboardUp(WidgetTester tester, double height) async {
    if (height == 0) return;
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Whether a touch on [field] would reach it right now, with nothing
  /// scrolled by the test: it is above the keyboard and not under the bar. The
  /// numbers are printed, so a size that fails can be read.
  bool reachable(WidgetTester tester, Finder field, double keyboard, String at) {
    final box = tester.getRect(field);
    final height = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final shown = box.top >= 0 && box.bottom <= height - keyboard;
    final ok = shown && hits(tester, field);
    // ignore: avoid_print
    print('speed target 6, $at: Distance $box, view height $height, keyboard '
        '$keyboard, hit without a scroll: $ok');
    return ok;
  }

  /// Duration 30 and Distance 3.1, from the cardio screen just opened with
  /// Running picked, then Save: taps 2 and 3. [next] is the keyboard's Next
  /// action; otherwise Distance is tapped (an iPhone has no Next key), and only
  /// when a touch can reach it without any scroll.
  Future<void> typeAndSave(
    WidgetTester tester,
    TapCounter taps, {
    required bool next,
    required double keyboard,
    required String at,
  }) async {
    expect(focused(tester, duration()), isTrue, reason: 'Duration has the '
        'cursor when the screen opens');
    await taps.type(duration(), '30');
    if (next) {
      await taps.keyboardAction(TextInputAction.next); // tap 2
    } else {
      expect(
        reachable(tester, distance(), keyboard, at),
        isTrue,
        reason: 'Distance cannot be hit without a scroll at $at',
      );
      await taps.tap(distance()); // tap 2
    }
    await tester.pump();
    expect(focused(tester, distance()), isTrue);
    await taps.type(distance(), '3.1');
    await settle(tester);
    expect(find.text('383 kcal estimate'), findsOneWidget);
    // Save is in the bar, above the keyboard.
    expect(hits(tester, saveButton()), isTrue, reason: 'Save is reachable');
    await taps.tap(saveButton()); // tap 3
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Taps [start] (counted 1, in view without a scroll), then the same steps:
  /// exactly one route is pushed, for the screen, and none after it.
  Future<void> logFrom(
    WidgetTester tester,
    _Pushes pushes,
    Finder start, {
    required bool next,
    required double keyboard,
    required String at,
    String flow = 'Log a cardio session',
  }) async {
    final taps = TapCounter(tester);
    final before = pushes.count;
    await tapInView(tester, taps, start); // tap 1
    await waitForScreen(tester);
    final opened = pushes.count;
    expect(opened, before + 1, reason: 'one route for the cardio screen');
    await keyboardUp(tester, keyboard);
    await typeAndSave(tester, taps, next: next, keyboard: keyboard, at: at);
    taps.expectCount(3, flow: '$flow, $at');
    expect(pushes.count, opened, reason: 'nothing after the screen opened');
  }

  /// What the stored session and Home say after the run.
  Future<void> expectSaved(WidgetTester tester) async {
    expect(find.byType(CardioScreen), findsNothing);
    final rows = await sessions(tester);
    expect(rows, hasLength(2));
    final row = rows.last;
    expect(row.activityName, 'Running');
    expect(row.activityCode, '12050');
    expect(row.met, 9.3);
    expect(row.durationSeconds, 1800);
    expect(row.distanceMeters, closeTo(milesToMeters(3.1), 1e-9));
    expect(row.kcalEstimated, closeTo(9.3 * lbToKg(181.8) * 0.5, 1e-9));
  }

  // The phones the targets are measured on: the default test size with no
  // keyboard, and small phones with the keyboard up while Duration has the
  // cursor.
  final phones = [
    (const Size(400, 800), 0.0),
    (const Size(375, 667), 216.0),
    (const Size(360, 640), 260.0),
    (const Size(320, 568), 260.0),
  ];

  for (final (size, keyboard) in phones) {
    final at =
        '${size.width.toInt()} x ${size.height.toInt()}, keyboard ${keyboard.toInt()}';

    group('target 6 at $at', () {
      h.appTest('from Home, Android: Cardio, Next, Save are 3 counted taps '
          'and one route is pushed', (tester) async {
        await seed(tester);
        final pushes = _Pushes();
        await h.openApp(tester, size: size, observers: [pushes]);
        expect(find.text('Goal 2,000 + exercise 0 - food 0'), findsOneWidget);

        await logFrom(tester, pushes, homeCardio(),
            next: true, keyboard: keyboard, at: at);
        await expectSaved(tester);
        expect(find.text('Running saved, 383 kcal'), findsOneWidget);
        expect(find.text('Goal 2,000 + exercise 383 - food 0'), findsOneWidget);
        expect(find.text('2,383'), findsOneWidget);
      });

      h.appTest('from Home, iPhone: a tap on Distance instead of Next is '
          'still 3 counted taps, with Distance hit without a scroll', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          await seed(tester);
          final pushes = _Pushes();
          await h.openApp(tester, size: size, observers: [pushes]);

          await logFrom(tester, pushes, homeCardio(),
              next: false, keyboard: keyboard, at: at, flow: 'iPhone');
          await expectSaved(tester);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      h.appTest('from the Workouts tab, with routines: Log cardio, then the '
          'same, is 3 counted taps', (tester) async {
        await seed(tester);
        await h.seedSample(tester);
        final pushes = _Pushes();
        await h.openApp(tester, size: size, observers: [pushes]);
        await h.openWorkoutsTab(tester); // not counted: the start is this tab
        await logFrom(
          tester,
          pushes,
          find.ancestor(
            of: find.text(S.logCardio),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
          next: true,
          keyboard: keyboard,
          at: at,
          flow: 'Log cardio from the Workouts tab',
        );
        expect(find.byType(CardioScreen), findsNothing);
        final rows = await sessions(tester);
        expect(rows, hasLength(2));
        expect(rows.last.activityCode, '12050');
        expect(
          rows.last.kcalEstimated,
          closeTo(9.3 * lbToKg(181.8) * 0.5, 1e-9),
        );
      });
    });
  }

  // First use: no recent activity, so Other... is the way in. With the keyboard
  // up (Duration has the cursor from the start) the chip and the prompt must
  // still be in view, so no scroll is hidden in the count.
  for (final (size, keyboard) in [
    (const Size(400, 800), 0.0),
    (const Size(375, 667), 216.0),
    (const Size(320, 568), 260.0),
  ]) {
    final at =
        '${size.width.toInt()} x ${size.height.toInt()}, keyboard ${keyboard.toInt()}';
    group('target 6, first use at $at', () {
      h.appTest('with no recent activity: the taps are counted and reported, '
          'and today it is 5, with Other... hit without a scroll', (
        tester,
      ) async {
        await seed(tester, recent: false);
        await h.openApp(tester, size: size);
        final taps = TapCounter(tester);

        await tapInView(tester, taps, homeCardio()); // 1
        await waitForScreen(tester);
        await keyboardUp(tester, keyboard);
        expect(find.text(S.cardioPickPrompt), findsOneWidget);
        final other = find.widgetWithText(ActionChip, S.cardioOther);
        expect(hits(tester, other), isTrue,
            reason: 'Other... cannot be hit without a scroll at $at');
        await taps.tap(other); // 2
        await settle(tester);
        await tester.enterText(
          find.widgetWithText(TextField, S.cardioSearchHint),
          'running 10 min/mile',
        );
        await settle(tester);
        await taps.tap(find.byKey(const ValueKey('activity-12050'))); // 3
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        // The search closed and Duration has the cursor again.
        await taps.type(duration(), '30');
        if (keyboard > 0) {
          expect(hits(tester, distance()), isTrue,
              reason: 'Distance is in view after the pick, at $at');
        }
        await taps.keyboardAction(TextInputAction.next); // 4
        await tester.pump();
        await taps.type(distance(), '3.1');
        await taps.tap(saveButton()); // 5
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));

        // ignore: avoid_print
        print('speed target 6, first use at $at: ${taps.count} counted taps');
        expect(taps.count, 5, reason: 'first use is reported, not a target');
        expect(find.byType(CardioScreen), findsNothing);
        final rows = await sessions(tester);
        expect(rows.single.activityCode, '12050');
        expect(rows.single.durationSeconds, 1800);
      });
    });
  }

  // The device flow, run here as it runs on a device, under the fixed clock
  // and an in-memory database. On a fresh install there is no recent activity
  // and maybe no weigh-in, so these start with neither. The sizes are small
  // phones with a keyboard up while a field has the cursor, as in
  // workout_speed_test.dart.
  h.appTest('the device flow runs here as it runs on a device, under the '
      'fixed clock and an in-memory database', (tester) async {
    await h.openApp(tester);
    await runCardioFlow(tester);
  });

  h.appTest('the device flow runs with a weigh-in on record', (tester) async {
    await seed(tester, recent: false);
    await h.openApp(tester);
    await runCardioFlow(tester);
  });

  for (final (size, keyboard) in [
    (const Size(320, 568), 260.0),
    (const Size(360, 640), 260.0),
  ]) {
    h.appTest('the device flow runs on a ${size.width.toInt()} x '
        '${size.height.toInt()} phone, keyboard ${keyboard.toInt()}', (
      tester,
    ) async {
      await h.openApp(tester, size: size);
      await runCardioFlow(tester, keyboard: keyboard);
    });
  }
}
