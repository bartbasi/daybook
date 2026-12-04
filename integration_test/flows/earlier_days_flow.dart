// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// The flows of speed targets 2 and 4 that need data from earlier days: log a
// saved meal or "same as yesterday" (2 taps from Home), and start yesterday's
// or last week's workout (1 tap from the Workouts tab). Written once and used
// twice: by test/speed/food_speed_test.dart and test/speed/workout_speed_test.dart
// (the whole app, an in-memory database) and by integration_test/flows_test.dart
// (a real build, the real database file).
//
// The earlier days are written before the app opens so that the app starts on
// a database that already holds them, as it does for a person with history.
// [seedEarlierDays] writes them through the app's own data layer, with dates
// counted back from the clock it is given. On a device,
// [seedEarlierDaysOnDevice] opens the app's real database file
// (AppDatabase.open, the same call app.main() makes, so the same path), seeds
// it, and closes it completely before the app is started. [removeEarlierDays]
// takes everything the seeding wrote out again, and can be called twice.
//
// At the start of each flow, a check compares the app's clock with the seeded
// day (and the food flow also with the seeded meal slot). If the run crossed
// midnight, or moved into the next meal slot, since the seeding, the flow stops
// at once with a plain message. A crossing in the middle of a flow shows as an
// ordinary wait that gave up. It never passes on other data.
//
// Every counted tap goes through the TapCounter and nothing scrolls before
// one: the workout taps are tapInView, and the food taps are plain counted
// taps made after a check that the chip is in view from side to side. So no
// scroll is hidden in a count. Each flow reads only its own rows and deletes
// what it seeded and what it created. Until runPastWorkoutFlow has run and
// deleted the seeds, the seeded workouts sit first under "Start again", so the
// row of the workout that runWorkoutFlow finishes would be third and may be
// below the fold. flows_test.dart therefore runs runPastWorkoutFlow first.

import 'package:daybook/app.dart';
import 'package:daybook/app_scope.dart';
import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/food_library_data.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/workout_data.dart';
import 'package:daybook/screens/home/home_screen.dart';
import 'package:daybook/screens/workouts/workout_screen.dart';
import 'package:daybook/strings.dart';
import 'package:daybook/util/dates.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/speed/tap_counter.dart';
import 'flow_helpers.dart';
import 'food_flow.dart';
import 'weight_flow.dart' show appDatabase;

const savedMealName = 'Flow test meal';
const _routineName = 'Flow seed routine';

// Two exercises that are in assets/exercises/wger_exercises.json.
const _benchRef = 'wger:73';
const _benchName = 'Bench Press';
const _secondRef = 'wger:184';
const _secondName = 'Deadlifts';

const _eggs = MealLineInput(
  foodRef: 'usda:2707153',
  foodName: 'Egg, whole, cooked, NS as to cooking method',
  quantity: 2,
  unitLabel: '',
  baseQuantity: 100,
  baseUnit: 'g',
  nutrients: {Nutrients.energy: 176},
);
const _coffee = MealLineInput(
  foodRef: 'usda:2710373',
  foodName: 'Coffee, NS as to type',
  quantity: 1,
  unitLabel: 'small',
  baseQuantity: 360,
  baseUnit: 'g',
  nutrients: {Nutrients.energy: 4},
);

/// What [seedEarlierDays] wrote, by id, and the day it counted back from.
class EarlierDays {
  const EarlierDays({
    required this.today,
    required this.slotId,
    required this.mealId,
    required this.savedMealId,
    required this.routineId,
    required this.yesterdayWorkoutId,
    required this.lastWeekWorkoutId,
  });

  /// The day the seeding ran on, 'YYYY-MM-DD'. Yesterday and last week are
  /// counted back from it.
  final String today;

  /// The meal slot the clock picked at seed time, and that yesterday's meal
  /// was logged in.
  final int slotId;
  final int mealId;
  final int savedMealId;
  final int routineId;

  /// Finished workouts: yesterday's (3 sets, 2 exercises) and the one from
  /// the same weekday last week (2 sets, 1 exercise).
  final int yesterdayWorkoutId;
  final int lastWeekWorkoutId;
}

/// Writes the earlier days with the app's own data layer: saveMeal (a meal
/// logged yesterday in the meal slot the clock picks now), createSavedMeal,
/// createRoutine, startRoutine, adjustSet, logSet and finishWorkout (two
/// finished workouts of that routine, yesterday and last week). [now] sets
/// "today" and the clock offset.
Future<EarlierDays> seedEarlierDays(AppDatabase db, Now now) async {
  final today = now.localDate;
  final yesterday = addDays(today, -1);
  final lastWeek = addDays(today, -7);
  Now on(String date, int minuteOfDay) =>
      Now.fromLocal(date, minuteOfDay, now.offsetMinutes);

  final slot = await db.defaultMealSlot(now.minuteOfDay);
  final meal = await db.saveMeal(
    now: on(yesterday, 8 * 60),
    localDate: yesterday,
    slotId: slot.id,
    lines: [_eggs, _coffee],
  );
  final saved = (await db.createSavedMeal(
    name: savedMealName,
    items: [_eggs, _coffee],
    now: now,
  )).saved!.meal;

  final routine = await db.createRoutine(_routineName, [
    const RoutineExerciseInput(
      exerciseRef: _benchRef,
      exerciseName: _benchName,
      targetSets: 2,
    ),
    const RoutineExerciseInput(
      exerciseRef: _secondRef,
      exerciseName: _secondName,
      targetSets: 1,
    ),
  ], now);

  /// A finished workout of the routine on [date]: every set whose exercise is
  /// in [done] is typed in with its (kg, reps) and logged.
  Future<int> workout(String date, Map<String, (double, int)> done) async {
    final start = on(date, 17 * 60);
    final id = (await db.startRoutine(routine.routine.id, start)).workout!.id;
    final logAt = Now(
      utcMs: start.utcMs + 50 * 60000,
      offsetMinutes: now.offsetMinutes,
    );
    final sets =
        await (db.select(db.workoutSets)
              ..where((s) => s.workoutId.equals(id))
              ..orderBy([(s) => OrderingTerm.asc(s.position)]))
            .get();
    for (final s in sets) {
      final numbers = done[s.exerciseRef];
      if (numbers == null) continue;
      await db.adjustSet(s.id, weightKg: numbers.$1, reps: numbers.$2);
      await db.logSet(s.id, logAt);
    }
    await db.finishWorkout(
      id,
      Now(utcMs: logAt.utcMs + 120000, offsetMinutes: now.offsetMinutes),
    );
    return id;
  }

  // Last week's first, with other numbers: the prefill of a start comes from
  // the last time each exercise was done, which is yesterday's.
  final lastWeekId = await workout(lastWeek, {_benchRef: (60, 8)});
  final yesterdayId = await workout(yesterday, {
    _benchRef: (80, 5),
    _secondRef: (100, 3),
  });
  return EarlierDays(
    today: today,
    slotId: slot.id,
    mealId: meal.meal.id,
    savedMealId: saved.id,
    routineId: routine.routine.id,
    yesterdayWorkoutId: yesterdayId,
    lastWeekWorkoutId: lastWeekId,
  );
}

/// On a device: opens the app's real database file the way app.main() does,
/// seeds it by the real clock, and closes it completely. Call before
/// app.main(), so the app is the only one with the file open.
Future<EarlierDays> seedEarlierDaysOnDevice() async {
  final db = AppDatabase.open();
  try {
    return await seedEarlierDays(db, systemNow());
  } finally {
    await db.close();
  }
}

/// Deletes every row [seedEarlierDays] wrote, by its id: the workouts (their
/// sets go with them), the routine, yesterday's meal and the saved meal. Safe
/// when some or all of the rows are gone already, and so safe to call after a
/// flow failed halfway, and to call twice. [settle] runs after each delete:
/// the screens reload after a write, and a second write started before that
/// waits for them.
Future<void> removeEarlierDays(
  AppDatabase db,
  EarlierDays seed, {
  Future<void> Function()? settle,
}) async {
  final steps = <Future<int> Function()>[
    () =>
        (db.delete(db.workouts)..where(
              (w) =>
                  w.id.isIn([seed.yesterdayWorkoutId, seed.lastWeekWorkoutId]),
            ))
            .go(),
    () => (db.delete(
      db.routines,
    )..where((r) => r.id.equals(seed.routineId))).go(),
    () => (db.delete(db.meals)..where((m) => m.id.equals(seed.mealId))).go(),
    () => (db.delete(
      db.savedMeals,
    )..where((s) => s.id.equals(seed.savedMealId))).go(),
  ];
  for (final step in steps) {
    await step();
    if (settle != null) await settle();
  }
}

Now _appNow(WidgetTester tester) => tester
    .element(find.byType(HomeShell, skipOffstage: false))
    .getInheritedWidgetOfExactType<AppScope>()!
    .clock();

void _expectSameDay(Now appNow, EarlierDays seed) {
  if (appNow.localDate != seed.today) {
    fail(
      'The run crossed midnight after the earlier days were seeded: they were '
      'counted back from ${seed.today} and the app says ${appNow.localDate}. '
      'Run it again.',
    );
  }
}

/// Speed target 2 with earlier-day data, from Home, in two parts, each 2
/// counted taps (+ Food, then the chip). First the "Same as yesterday" chip.
/// Then yesterday's meal is deleted, because with its chip in the row the saved
/// meal chip is second and may reach past the screen edge, and the saved meal
/// chip is tried. Each meal is checked against what is stored and undone, and
/// each chip must be in view without a swipe. Deletes the meals it made and
/// what the seeding wrote for food, and ends on Home.
Future<void> runEarlierDaysFoodFlow(
  WidgetTester tester,
  EarlierDays seed,
) async {
  final db = appDatabase(tester);
  final keep = (await storedMealIds(tester)).difference({seed.mealId});
  try {
    _expectSameDay(_appNow(tester), seed);
    final slot = (await tester.runAsync(
      () => db.defaultMealSlot(_appNow(tester).minuteOfDay),
    ))!;
    if (slot.id != seed.slotId) {
      fail(
        'The run moved into another meal slot after the earlier days were '
        'seeded, so yesterday\'s meal is not in this one. Run it again.',
      );
    }
    final yesterday = (await storedMeals(tester))
        .singleWhere((m) => m.meal.id == seed.mealId);

    var taps = TapCounter(tester);
    final same = await logWithChip(
      tester,
      taps,
      S.chipSameAsYesterday,
      what: S.chipSameAsYesterdayShort,
    );
    taps.expectCount(2, flow: '+ Food, Same as yesterday');
    expect(same.meal.id, isNot(seed.mealId));
    expect(same.meal.localDate, seed.today);
    expect(same.meal.slotId, seed.slotId);
    expect(same.meal.savedMealId, isNull);
    // A copy of yesterday's meal, entry by entry.
    expect(same.entries, hasLength(yesterday.entries.length));
    for (var i = 0; i < same.entries.length; i++) {
      expect(same.entries[i].entry.foodRef, yesterday.entries[i].entry.foodRef);
      expect(
        same.entries[i].entry.quantity,
        yesterday.entries[i].entry.quantity,
      );
    }
    expect(same.totals, yesterday.totals);
    await undoOnHome(tester, TapCounter(tester), same);
    // Yesterday's own meal was not touched.
    final after = (await storedMeals(tester))
        .singleWhere((m) => m.meal.id == seed.mealId);
    expect(after.meal, yesterday.meal);
    expect(after.totals, yesterday.totals);

    // With yesterday's chip in the row, the saved meal chip is second, and on
    // a phone-width screen it reaches past the right edge. This flow keeps the
    // strict check that the whole chip is in view, so the saved meal is tried
    // on a day with nothing logged yesterday: the seeded meal is deleted
    // first. The cut-off chip is covered by the two "visible part" tests in
    // test/speed/food_speed_test.dart.
    await tester.runAsync(
      () => (db.delete(db.meals)..where((m) => m.id.equals(seed.mealId))).go(),
    );
    await pumpSome(tester);
    taps = TapCounter(tester);
    final usual = await logWithChip(
      tester,
      taps,
      savedMealName,
      what: savedMealName,
    );
    taps.expectCount(2, flow: '+ Food, the saved meal chip');
    expect(usual.meal.localDate, seed.today);
    expect(usual.meal.slotId, seed.slotId);
    expect(usual.meal.savedMealId, seed.savedMealId);
    expect(
      [for (final e in usual.entries) e.entry.foodRef],
      [_eggs.foodRef, _coffee.foodRef],
    );
    expect(usual.totals[Nutrients.energy], closeTo(180, 0.5));
    await undoOnHome(tester, TapCounter(tester), usual);
  } finally {
    await tester.runAsync(() async {
      await (db.delete(db.meals)..where((m) => m.id.isNotIn(keep))).go();
    });
    await pumpSome(tester);
    await tester.runAsync(
      () => (db.delete(
        db.savedMeals,
      )..where((s) => s.id.equals(seed.savedMealId))).go(),
    );
    await pumpSome(tester);
  }
}

/// Speed target 4 with earlier-day data: from Home, the Workouts tab (its own
/// counter), then 1 counted tap on Start in the first "Start again" row,
/// yesterday's, and 1 counted tap on Start in the second, last week's. Each
/// start is checked against the database: the routine, the exercises and the
/// number of sets of the workout that was copied, the numbers of the last time
/// each exercise was done, and no set logged yet. A started workout is deleted
/// before the next start, since a running workout hides every Start. Deletes
/// what it created and what the seeding wrote for workouts, and ends on Home.
Future<void> runPastWorkoutFlow(WidgetTester tester, EarlierDays seed) async {
  final db = appDatabase(tester);
  final keep = (await tester.runAsync(
    () async => {for (final w in await db.select(db.workouts).get()) w.id},
  ))!.difference({seed.yesterdayWorkoutId, seed.lastWeekWorkoutId});
  Finder startIn(int id) => find.descendant(
    of: find.byKey(ValueKey('again-$id')),
    matching: find.widgetWithText(FilledButton, S.start),
  );
  Future<List<WorkoutSet>> setsOf(int id) =>
      (db.select(db.workoutSets)
            ..where((s) => s.workoutId.equals(id))
            ..orderBy([(s) => OrderingTerm.asc(s.position)]))
          .get();

  /// One counted tap on the Start of [rowId], then the new workout's sets.
  Future<List<WorkoutSet>> startFrom(int rowId, String flow) async {
    final before = (await tester.runAsync(
      () async => {for (final w in await db.select(db.workouts).get()) w.id},
    ))!;
    final taps = TapCounter(tester);
    await tapInView(tester, taps, startIn(rowId));
    taps.expectCount(1, flow: flow);
    late int newId;
    await until(tester, () async {
      final now = {for (final w in await db.select(db.workouts).get()) w.id};
      if (now.difference(before).length != 1) return false;
      newId = now.difference(before).single;
      return true;
    }, 'one new workout');
    await waitForWidget(
      tester,
      find.byType(WorkoutScreen),
      'the workout screen',
    );
    final workout = (await tester.runAsync(
      () => (db.select(
        db.workouts,
      )..where((w) => w.id.equals(newId))).getSingle(),
    ))!;
    expect(workout.routineId, seed.routineId);
    expect(workout.endedAtMs, isNull);
    expect(workout.localDate, seed.today);
    final sets = (await tester.runAsync(() => setsOf(newId)))!;
    expect(sets.every((s) => s.completedAtMs == null), isTrue);
    // Dropped here, so the next Start is offered. The screen closes by itself.
    await tester.runAsync(
      () => (db.delete(db.workouts)..where((w) => w.id.equals(newId))).go(),
    );
    await waitUntilGone(
      tester,
      find.byType(WorkoutScreen),
      'the workout screen to close',
    );
    await waitForWidget(tester, find.text(S.startAgainTitle), 'Start again');
    return sets;
  }

  try {
    _expectSameDay(_appNow(tester), seed);
    expect(find.byType(HomeScreen), findsOneWidget);

    // Home, then the Workouts tab: 1 counted tap, the way to Start.
    final tab = TapCounter(tester);
    await tapInView(
      tester,
      tab,
      find.widgetWithText(NavigationDestination, S.tabWorkouts),
    );
    tab.expectCount(1, flow: 'Home to the Workouts tab');
    final yesterdayRow = find.byKey(
      ValueKey('again-${seed.yesterdayWorkoutId}'),
    );
    final lastWeekRow = find.byKey(ValueKey('again-${seed.lastWeekWorkoutId}'));
    await waitForWidget(tester, yesterdayRow, 'yesterday\'s workout row');
    await waitForWidget(tester, lastWeekRow, 'last week\'s workout row');
    expect(
      tester.getTopLeft(yesterdayRow).dy,
      lessThan(tester.getTopLeft(lastWeekRow).dy),
      reason: 'yesterday first, last week second',
    );

    // Yesterday's: 3 sets, bench then deadlift, from the last time of each.
    final y = await startFrom(
      seed.yesterdayWorkoutId,
      'Start yesterday\'s workout',
    );
    expect(
      [for (final s in y) s.exerciseRef],
      [_benchRef, _benchRef, _secondRef],
    );
    expect([for (final s in y) s.weightKg], [80, 80, 100]);
    expect([for (final s in y) s.reps], [5, 5, 3]);

    // Last week's: 2 bench sets, with yesterday's numbers (the last time).
    final w = await startFrom(
      seed.lastWeekWorkoutId,
      'Start last week\'s workout',
    );
    expect([for (final s in w) s.exerciseRef], [_benchRef, _benchRef]);
    expect([for (final s in w) s.weightKg], [80, 80]);
    expect([for (final s in w) s.reps], [5, 5]);
  } finally {
    // Workouts first (their sets go with them), then the routine. One
    // statement at a time, with frames between, as in workout_flow.dart.
    await tester.runAsync(
      () => (db.delete(db.workouts)..where((w) => w.id.isNotIn(keep))).go(),
    );
    await pumpSome(tester);
    await tester.runAsync(
      () => (db.delete(
        db.routines,
      )..where((r) => r.id.equals(seed.routineId))).go(),
    );
    await pumpSome(tester);
    if (find.byType(WorkoutScreen).evaluate().isEmpty &&
        find.byType(NavigationBar).evaluate().isNotEmpty) {
      await TapCounter(tester)
          .tap(find.widgetWithText(NavigationDestination, S.tabToday));
      await pumpSome(tester);
    }
  }
}
