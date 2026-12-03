// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// All six speed targets of BRIEF.md in one file, one test each, so that this
// file passing means the six pass (plan row 8.4; docs/design/speed-targets.md).
// Each test drives the whole app with an in-memory database and a fixed clock
// and counts taps with TapCounter. Where the target already has a flow in
// integration_test/flows/ the test calls it (logTypedMeal, logWithChip,
// logWeightFromHome, deliverWidgetLink, saveOpenWeightSheet, tapInView); the
// detail checks stay in the four *_speed_test.dart files next to this one.
//
// Food uses the real parser and the real bundled USDA data, loaded the way
// food_speed_test.dart loads it. The rest uses the shared workout harness.

import 'dart:io';

import 'package:daybook/app.dart';
import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/food_library_data.dart';
import 'package:daybook/data/goal_data.dart';
import 'package:daybook/data/met_table.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/weight_data.dart';
import 'package:daybook/data/workout_data.dart';
import 'package:daybook/math/calorie_budget.dart';
import 'package:daybook/parser/parse_worker.dart';
import 'package:daybook/parser/parser.dart';
import 'package:daybook/parser/search_index.dart';
import 'package:daybook/screens/cardio/cardio_screen.dart';
import 'package:daybook/screens/workouts/workout_screen.dart';
import 'package:daybook/strings.dart';
import 'package:daybook/util/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../../integration_test/flows/flow_helpers.dart' show tapInView;
import '../../integration_test/flows/food_flow.dart';
import '../../integration_test/flows/weight_flow.dart' hide waitFor;
import '../screens/workouts_harness.dart';
import 'tap_counter.dart';

class _Pushes extends NavigatorObserver {
  var count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

void main() {
  final h = WorkoutHarness()..register();
  late Directory tmp;
  late sqlite.Database usda;
  late SqliteUsdaFoods loader;
  late Parser parser;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('daybook_all_targets');
    final path = '${tmp.path}/usda.sqlite';
    File(path).writeAsBytesSync(
      gzip.decode(File('assets/food/usda.sqlite.gz').readAsBytesSync()),
    );
    usda = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
    loader = SqliteUsdaFoods(usda);
    parser = Parser(SearchIndex.build(readUsdaFoods(usda)), loader.call);
  });

  tearDownAll(() {
    loader.dispose();
    usda.close();
    tmp.deleteSync(recursive: true);
  });

  /// The app with the real parser, for the two food targets.
  Future<void> openFoodApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      DaybookApp(
        db: h.db,
        clock: () => h.now,
        foodsPath: Future.value('unused'),
        workerFactory: (_) => ParseWorker.inlineWith(parser),
      ),
    );
    await settle(tester);
  }

  MealLineInput eggs() => const MealLineInput(
    foodRef: 'usda:2707153',
    foodName: 'Egg, whole, cooked, NS as to cooking method',
    quantity: 2,
    unitLabel: '',
    baseQuantity: 100,
    baseUnit: 'g',
    nutrients: {Nutrients.energy: 176, Nutrients.protein: 11.8},
  );

  h.appTest('1. Log a typed 4-item meal: 1 tap to open, type, 1 tap to save', (
    tester,
  ) async {
    h.now = at('2026-11-12', 7, 2);
    await openFoodApp(tester);
    final taps = TapCounter(tester);
    final meal = await logTypedMeal(
      tester,
      taps,
      sampleMeal,
      lines: 5,
      kcal: 490,
    );
    taps.expectCount(2, flow: '+ Food (1 to open), type, Save (1 to save)');
    expect(meal.entries, hasLength(5));
  });

  h.appTest('2. Log a saved meal or "same as yesterday": 2 taps from the '
      'home screen', (tester) async {
    h.now = at('2026-11-12', 7, 2);
    final breakfast = (await h.real(
      tester,
      () => h.db.select(h.db.mealSlots).get(),
    )).firstWhere((s) => s.name == 'Breakfast').id;
    // Nothing is logged yesterday yet, so the saved meal chip is the first in
    // the row and in view, as the target's condition says.
    await h.real(
      tester,
      () => h.db.createSavedMeal(
        name: 'Usual breakfast',
        items: [eggs()],
        now: h.now,
      ),
    );
    await openFoodApp(tester);
    var taps = TapCounter(tester);
    await logWithChip(tester, taps, 'Usual breakfast', what: 'Usual breakfast');
    taps.expectCount(2, flow: '+ Food, the saved meal chip');

    // Then yesterday's breakfast, written with the app unmounted, and the app
    // opened again.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
    await h.real(
      tester,
      () => h.db.saveMeal(
        now: at('2026-11-11', 8, 0),
        localDate: '2026-11-11',
        slotId: breakfast,
        lines: [eggs()],
      ),
    );
    await openFoodApp(tester);
    taps = TapCounter(tester);
    await logWithChip(
      tester,
      taps,
      'Same as yesterday',
      what: 'same as yesterday',
    );
    taps.expectCount(2, flow: '+ Food, Same as yesterday');
  });

  h.appTest('3. Log body weight: under 5 seconds from the home screen, or '
      'from the widget (2 taps from Home, 1 tap once the widget opens the '
      'sheet, plus the digits)', (tester) async {
    h.now = at('2026-11-12', 7, 2);
    await h.openApp(tester);

    var taps = TapCounter(tester);
    await logWeightFromHome(tester, taps, type: '181.8');
    taps.expectCount(2, flow: 'Weight, Save');

    await deliverWidgetLink(tester);
    taps = TapCounter(tester);
    await saveOpenWeightSheet(tester, taps, type: '182.2');
    taps.expectCount(1, flow: 'the widget link, then Save');
  });

  h.appTest('4. Start yesterday\'s or last week\'s routine: 1 tap from '
      'Workouts', (tester) async {
    await h.seedSample(tester);
    final start = find.widgetWithText(FilledButton, 'Start');

    // The first row under "Start again" is yesterday's workout.
    await h.openApp(tester);
    await h.openWorkoutsTab(tester);
    expect(find.text('Yesterday, Wed, Nov 11'), findsOneWidget);
    var taps = TapCounter(tester);
    await tapInView(tester, taps, start.at(0));
    await settle(tester);
    taps.expectCount(1, flow: 'Start yesterday\'s workout');
    expect(find.byType(WorkoutScreen), findsOneWidget);

    // Drop the running workout (one delete, with the app unmounted), and start
    // again from the second row, last week's.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
    await h.real(
      tester,
      () => (h.db.delete(h.db.workouts)..where((w) => w.endedAtMs.isNull()))
          .go(),
    );
    await h.openApp(tester);
    await h.openWorkoutsTab(tester);
    expect(find.text('Last Thursday, Nov 5'), findsOneWidget);
    taps = TapCounter(tester);
    await tapInView(tester, taps, start.at(1));
    await settle(tester);
    taps.expectCount(1, flow: 'Start last week\'s workout');
    expect(find.byType(WorkoutScreen), findsOneWidget);
  });

  h.appTest('5. Log a set using prefilled numbers: 1 tap', (tester) async {
    final ids = await h.seedSample(tester);
    final running = await h.real(
      tester,
      () => h.db.startRoutine(ids.pushId, h.now),
    );
    await h.openApp(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Return')); // setup
    await settle(tester);
    final sets = await h.allSets(tester, running.workout!.id);

    final taps = TapCounter(tester);
    await tapInView(tester, taps, find.byKey(ValueKey('check-${sets.first.id}')));
    await settle(tester);
    taps.expectCount(1, flow: 'Log a prefilled set');
    final after = await h.allSets(tester, running.workout!.id);
    expect(after.first.completedAtMs, isNotNull);
    expect(after.first.weightKg, closeTo(lbToKg(175), 1e-9));
    expect(after.first.reps, 8);
  });

  h.appTest('6. Log a cardio session: 1 screen (Cardio, type 30, Next, type '
      '3.1, Save: 3 taps)', (tester) async {
    await h.real(tester, () async {
      await h.db.saveWeight(181.8, UnitSystem.imperial, at('2026-11-09', 7, 0));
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
      // An earlier Running, so Running is picked when the screen opens.
      await h.db.saveCardio(
        await MetTable.load(),
        CardioInput(
          activityCode: '12050',
          durationSeconds: 1800,
          distanceMeters: milesToMeters(3.1),
        ),
        at('2026-11-10', 8, 0),
      );
    });
    final pushes = _Pushes();
    await h.openApp(tester, observers: [pushes]);

    final taps = TapCounter(tester);
    final before = pushes.count;
    await tapInView(tester, taps, find.widgetWithText(FilledButton, S.addCardio));
    await waitFor(tester, find.widgetWithText(ActionChip, S.cardioOther));
    await tester.pump(const Duration(milliseconds: 500));
    expect(pushes.count, before + 1, reason: 'one screen is opened');
    await taps.type(find.widgetWithText(TextField, S.cardioDuration), '30');
    await taps.keyboardAction(TextInputAction.next);
    await tester.pump();
    await taps.type(find.widgetWithText(TextField, S.cardioDistance), '3.1');
    await settle(tester);
    await taps.tap(find.widgetWithText(FilledButton, S.save));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    taps.expectCount(3, flow: 'Cardio, Next, Save');
    expect(pushes.count, before + 1, reason: 'no second screen on the way');
    expect(find.byType(CardioScreen), findsNothing);
    expect(find.text('Running saved, 383 kcal'), findsOneWidget);
  });
}
