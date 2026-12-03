// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:daybook/app.dart';
import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/goal_data.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/math/calorie_budget.dart';
import 'package:daybook/parser/parse_worker.dart';
import 'package:daybook/parser/parser.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// What the Summary screen tests share (task 6.2): an in memory database that
// can refuse reads, a clock the test moves, and the sample day of the design
// (summary.html frame 1) written to the database before the app opens. Call
// [register] once in main.

Now at(String date, int h, int m, [int offset = -360]) =>
    Now.fromLocal(date, h * 60 + m, offset);

/// Thursday, Nov 12, 2026, 3:12 pm at UTC minus 6.
final summaryNow = at('2026-11-12', 15, 12);

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Waits (a little at a time, outside the fake clock) until [finder] finds
/// something, for at most 40 rounds.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await settle(tester);
  }
}

/// Fails reads of a table while [failReadsOf] is set, holds every read until
/// [hold] completes (the harness completes it when a test ends), and counts
/// the reads.
class Gate extends QueryInterceptor {
  String? failReadsOf;
  Completer<void>? hold;
  var selects = 0;

  /// The text of every read, in order.
  final log = <String>[];

  /// The values bound to each read in [log], in the same order.
  final logArgs = <List<Object?>>[];

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    selects++;
    log.add(statement);
    logArgs.add(args);
    await hold?.future;
    final bad = failReadsOf;
    if (bad != null && statement.contains(bad)) throw StateError('read failed');
    return super.runSelect(executor, statement, args);
  }
}

/// One logged food: ref, name, amount as logged, and its nutrients.
MealLineInput food(
  String name,
  Map<int, double> nutrients, {
  String ref = 'usda:1',
  double quantity = 1,
  String unit = '',
}) => MealLineInput(
  foodRef: ref,
  foodName: name,
  quantity: quantity,
  unitLabel: unit,
  baseQuantity: 100,
  baseUnit: 'g',
  nutrients: nutrients,
);

class SummaryHarness {
  late AppDatabase db;
  late Gate gate;
  late Now now;

  void register() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    setUp(() {
      gate = Gate();
      db = AppDatabase(NativeDatabase.memory().interceptWith(gate));
      now = summaryNow;
    });
  }

  /// A test with the widget channels answered and the app unmounted at the
  /// end, so drift's clean-up timers are gone before the database closes.
  void appTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final c in ['home_widget', 'home_widget/updates']) {
        messenger.setMockMethodCallHandler(
          MethodChannel(c),
          (call) async => null,
        );
        addTearDown(
          () => messenger.setMockMethodCallHandler(MethodChannel(c), null),
        );
      }
      try {
        await body(tester);
      } finally {
        // A held read would keep the database from closing.
        final held = gate.hold;
        if (held != null && !held.isCompleted) held.complete();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(db.close);
      }
    });
  }

  Future<void> openApp(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    double textScale = 1,
    Parser? parser,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      DaybookApp(
        db: db,
        clock: () => now,
        foodsPath: Future.value(''),
        // Only a test that saves in the food screen needs a parser.
        workerFactory: parser == null
            ? null
            : (_) => ParseWorker.inlineWith(parser),
      ),
    );
    await settle(tester);
  }

  /// Chooses the Summary tab and waits for the calories card of [Day view].
  Future<void> openSummary(WidgetTester tester, {Finder? until}) async {
    await tester.tap(find.widgetWithText(NavigationDestination, 'Summary'));
    await settle(tester);
    await waitFor(tester, until ?? find.textContaining('kcal eaten'));
  }

  Future<void> seedGoals({
    int kcal = 2138,
    int addBack = 100,
    Now? from,
    MacroMode mode = MacroMode.grams,
    double p = 150,
    double c = 227,
    double f = 70,
    Map<int, double>? overrides,
    required WidgetTester tester,
  }) => tester.runAsync(
    () => db.saveGoals(
      GoalInput(
        activity: ActivityLevel.lightlyActive,
        rate: WeeklyRate.stay,
        ownCalories: kcal,
        addBackPercent: addBack,
        macroMode: mode,
        protein: p,
        carbs: c,
        fat: f,
        nutrientOverrides: overrides,
      ),
      from ?? at('2026-11-01', 8, 0),
    ),
  );

  Future<StoredMeal> seedMeal(
    WidgetTester tester,
    String date,
    int slotId,
    List<MealLineInput> lines,
  ) => tester
      .runAsync(
        () => db.saveMeal(
          now: summaryNow,
          localDate: date,
          slotId: slotId,
          lines: lines,
        ),
      )
      .then((m) => m!);

  Future<void> seedRun(WidgetTester tester, double kcal, [String? date]) =>
      tester.runAsync(
        () => db
            .into(db.cardioSessions)
            .insert(
              CardioSessionsCompanion.insert(
                localDate: date ?? '2026-11-12',
                startedAtMs: summaryNow.utcMs,
                tzOffsetMinutes: -360,
                activityName: 'Running',
                durationSeconds: 1800,
                kcalEstimated: Value(kcal),
              ),
            ),
      );

  /// The sample day of summary.html frame 1: breakfast (slot 1) and lunch
  /// (slot 2), goals 2,138 and a 383.44 kcal run. The foods are fractional on
  /// purpose: 175.6 + 314.4 + 575.4 + 200.4 = 1,265.8 is shown 1,266, where
  /// rounding each food first gives 1,265. Exercise shows 383, so left is
  /// 2,138 + 383 - 1,266 = 1,255. Protein 86.6 g shows 87 (the foods round to
  /// 86), fat 48.6 g shows 49.
  Future<void> sampleDay(
    WidgetTester tester, {
    String date = '2026-11-12',
  }) async {
    await seedGoals(tester: tester);
    await seedMeal(tester, date, 1, [
      food(
        'Egg, whole, cooked, NS as to cooking method',
        {
          Nutrients.energy: 175.6,
          Nutrients.protein: 12.4,
          Nutrients.carbs: 1,
          Nutrients.fat: 12.4,
          Nutrients.cholesterol: 372,
        },
        ref: 'usda:egg',
        quantity: 2,
        unit: 'egg',
      ),
      food(
        'Bread, sour dough, toasted',
        {
          Nutrients.energy: 314.4,
          Nutrients.protein: 8.4,
          Nutrients.carbs: 33,
          Nutrients.fat: 17.6,
          Nutrients.fiber: 2.5,
        },
        ref: 'usda:bread',
        quantity: 2,
        unit: 'slice',
      ),
    ]);
    await seedMeal(tester, date, 2, [
      food(
        'Chicken, NS as to part and cooking method, NS as to skin eaten',
        {
          Nutrients.energy: 575.4,
          Nutrients.protein: 65.8,
          Nutrients.carbs: 20,
          Nutrients.fat: 15.5,
          Nutrients.cholesterol: 307,
          Nutrients.sugar: 41,
          Nutrients.iron: 7.4676,
          Nutrients.sodium: 1837,
          Nutrients.fiber: 3.66,
        },
        ref: 'usda:chicken',
        quantity: 200,
        unit: 'g',
      ),
      food('Apple, raw', {
        Nutrients.energy: 200.4,
        Nutrients.protein: 0,
        Nutrients.carbs: 33,
        Nutrients.fat: 3.1,
      }, ref: 'usda:apple'),
    ]);
    await seedRun(tester, 383.44, date);
  }
}
