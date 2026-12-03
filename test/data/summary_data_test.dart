// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/goal_data.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/summary_data.dart';
import 'package:daybook/math/calorie_budget.dart';
import 'package:daybook/util/dates.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 6.1: the data behind the Summary tab. Rows are put in directly, so
// nothing here depends on how the screens save things.

void main() {
  late AppDatabase db;
  var clock = 0;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    clock = 0;
  });
  tearDown(() => db.close());

  /// A goals row: a fixed calorie number from [from], with macro goals in
  /// grams when given, and nutrient goal changes.
  Future<int> goalRow(
    String from,
    int kcal, {
    double? protein,
    double? carbs,
    double? fat,
    int addBack = 100,
    Map<int, double> overrides = const {},
  }) async {
    final id = await db
        .into(db.goals)
        .insert(
          GoalsCompanion.insert(
            effectiveFrom: from,
            calorieMode: 'fixed',
            calories: Value(kcal),
            activityFactor: 1.375,
            targetKgPerWeek: 0,
            macroMode: 'grams',
            exerciseAddBackPercent: Value(addBack),
            proteinTarget: Value(protein),
            carbsTarget: Value(carbs),
            fatTarget: Value(fat),
          ),
        );
    for (final o in overrides.entries) {
      await db
          .into(db.goalNutrients)
          .insert(
            GoalNutrientsCompanion.insert(
              goalId: id,
              nutrientId: o.key,
              targetAmount: o.value,
            ),
          );
    }
    return id;
  }

  Future<int> slotId(String name) async => (await (db.select(
    db.mealSlots,
  )..where((s) => s.name.equals(name))).getSingle()).id;

  /// A meal on [date] with one entry per record: (food ref, name, nutrients).
  /// Meals are logged in call order unless [loggedAt] is given.
  Future<int> addMeal(
    String date,
    List<(String, String, Map<int, double>)> entries, {
    String slot = 'Breakfast',
    int? loggedAt,
  }) async {
    final meal = await db
        .into(db.meals)
        .insert(
          MealsCompanion.insert(
            localDate: date,
            slotId: await slotId(slot),
            loggedAtMs: loggedAt ?? ++clock,
            tzOffsetMinutes: -360,
          ),
        );
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final id = await db
          .into(db.mealEntries)
          .insert(
            MealEntriesCompanion.insert(
              mealId: meal,
              position: i,
              foodRef: e.$1,
              foodName: e.$2,
              quantity: 2,
              unitLabel: 'cup',
              baseQuantity: 100,
              baseUnit: 'g',
            ),
          );
      for (final n in e.$3.entries) {
        await db
            .into(db.mealEntryNutrients)
            .insert(
              MealEntryNutrientsCompanion.insert(
                entryId: id,
                nutrientId: n.key,
                amount: n.value,
              ),
            );
      }
    }
    return meal;
  }

  Future<int> eat(String date, double kcal, {String slot = 'Breakfast'}) =>
      addMeal(date, [
        ('local:1', 'Food', {Nutrients.energy: kcal}),
      ], slot: slot);

  NutrientLine line(DaySummary d, int id) =>
      d.nutrients.firstWhere((n) => n.id == id);

  WeekNutrient weekLine(WeekSummary w, int id) =>
      w.nutrients.firstWhere((n) => n.id == id);

  /// The seven days of the week starting Monday 2026-11-02.
  String nov(int i) => addDays('2026-11-02', i);

  group('a day', () {
    test('lists every tracked nutrient in the order of nutrients.dart', () async {
      final d = await db.daySummary('2026-11-12');
      expect(d.nutrients.map((n) => n.id), [
        for (final n in Nutrients.tracked) n.id,
      ]);
    });

    test('not listed is not zero', () async {
      await goalRow('2026-01-01', 2000);
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.protein: 0, Nutrients.energy: 100}),
        ('b', 'B', {Nutrients.energy: 50}),
      ]);
      final d = await db.daySummary('2026-11-12');
      // Protein has a stored 0 on one entry: a total of 0.
      expect(line(d, Nutrients.protein).total, 0);
      expect(line(d, Nutrients.protein).listed, isTrue);
      // Nothing has added sugar: not listed.
      expect(line(d, Nutrients.addedSugar).total, isNull);
      expect(line(d, Nutrients.addedSugar).listed, isFalse);
      expect(line(d, Nutrients.addedSugar).percent, isNull);
      expect(line(d, Nutrients.addedSugar).over, isFalse);
      expect(d.totals.containsKey(Nutrients.addedSugar), isFalse);
    });

    test('totals are unrounded sums and the percent comes from them', () async {
      await goalRow('2026-01-01', 2138, protein: 150, carbs: 227, fat: 70);
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.fat: 30.26}),
        ('b', 'B', {Nutrients.fat: 18.26}),
      ]);
      final f = line(await db.daySummary('2026-11-12'), Nutrients.fat);
      expect(f.total, closeTo(48.52, 1e-9));
      expect(f.goal, 70);
      expect(f.percent, 69); // 69.3, shown as 49 g of 70
      expect(f.over, isFalse);
    });

    test('over the goal reports the percent above 100 and the flag', () async {
      await goalRow('2026-01-01', 2000);
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.cholesterol: 679}),
      ]);
      final c = line(await db.daySummary('2026-11-12'), Nutrients.cholesterol);
      expect(c.goal, 300);
      expect(c.percent, 226);
      expect(c.over, isTrue);
    });

    test('exactly the goal is 100 and not over', () async {
      await goalRow('2026-01-01', 2000);
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.cholesterol: 300}),
      ]);
      final c = line(await db.daySummary('2026-11-12'), Nutrients.cholesterol);
      expect(c.percent, 100);
      expect(c.over, isFalse);
    });

    test('a nutrient with no goal has no percent and is never over', () async {
      await goalRow('2026-01-01', 2000);
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.sugar: 41, Nutrients.transFat: 1}),
      ]);
      final d = await db.daySummary('2026-11-12');
      for (final id in [Nutrients.sugar, Nutrients.transFat]) {
        expect(line(d, id).goal, isNull);
        expect(line(d, id).percent, isNull);
        expect(line(d, id).over, isFalse);
      }
      expect(line(d, Nutrients.sugar).total, 41);
    });

    test('without macro goals protein, carbs and fat have no goal', () async {
      await goalRow('2026-01-01', 2000);
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.protein: 20}),
      ]);
      final p = line(await db.daySummary('2026-11-12'), Nutrients.protein);
      expect(p.goal, isNull);
      expect(p.percent, isNull);
    });

    test(
      'calories use the calorie goal; a changed goal beats the Daily Value',
      () async {
        await goalRow('2026-01-01', 2138, overrides: {Nutrients.sodium: 1500});
        await eat('2026-11-12', 1266);
        await addMeal('2026-11-12', [
          ('a', 'A', {Nutrients.sodium: 750}),
        ]);
        final d = await db.daySummary('2026-11-12');
        expect(line(d, Nutrients.energy).goal, 2138);
        expect(line(d, Nutrients.energy).percent, 59); // 1266 / 2138
        expect(line(d, Nutrients.sodium).goal, 1500);
        expect(line(d, Nutrients.sodium).percent, 50);
        expect(line(d, Nutrients.potassium).goal, 4700);
      },
    );

    test('a day with no food: no totals, a budget and hasFood false', () async {
      await goalRow('2026-01-01', 2000);
      final d = await db.daySummary('2026-11-12');
      expect(d.hasFood, isFalse);
      expect(d.totals, isEmpty);
      expect(d.nutrients.every((n) => !n.listed), isTrue);
      expect(d.shownEaten, 0);
      expect(d.shownBudget, 2000);
    });

    test('before any goals there is no budget and no goals', () async {
      await eat('2026-11-12', 300);
      final d = await db.daySummary('2026-11-12');
      expect(d.budget, isNull);
      expect(d.shownBudget, isNull);
      expect(d.over, isFalse);
      expect(d.hasFood, isTrue);
      expect(d.shownEaten, 300);
      expect(line(d, Nutrients.sodium).goal, isNull);
    });

    test('the goals row that applied on the day is the one used', () async {
      await goalRow('2026-01-01', 2000, protein: 100, carbs: 200, fat: 60);
      await goalRow('2026-11-10', 1800, protein: 120, carbs: 150, fat: 50);
      expect(
        line(await db.daySummary('2026-11-09'), Nutrients.protein).goal,
        100,
      );
      expect(
        line(await db.daySummary('2026-11-12'), Nutrients.protein).goal,
        120,
      );
    });

    test(
      'a meal stored just after midnight is on the day it was stored',
      () async {
        await goalRow('2026-01-01', 2000);
        // 00:20 local on the 13th, stored on the 12th (the user chose it).
        await addMeal(
          '2026-11-12',
          [
            ('a', 'A', {Nutrients.energy: 200}),
          ],
          loggedAt: DateTime.utc(2026, 11, 13, 6, 20).millisecondsSinceEpoch,
        );
        expect((await db.daySummary('2026-11-12')).eatenKcal, 200);
        expect((await db.daySummary('2026-11-13')).hasFood, isFalse);
      },
    );

    test('a deleted meal is not counted', () async {
      await goalRow('2026-01-01', 2000);
      final id = await eat('2026-11-12', 300);
      await db.deleteMeal(id);
      final d = await db.daySummary('2026-11-12');
      expect(d.hasFood, isFalse);
      expect(d.totals, isEmpty);
    });

    test('calories equal budgetForDay: food, cardio, a finished and an '
        'unfinished workout', () async {
      await goalRow('2026-01-01', 2138);
      await eat('2026-11-12', 490);
      await eat('2026-11-12', 776, slot: 'Lunch');
      await db
          .into(db.cardioSessions)
          .insert(
            CardioSessionsCompanion.insert(
              localDate: '2026-11-12',
              startedAtMs: 0,
              tzOffsetMinutes: -360,
              activityName: 'Running',
              durationSeconds: 1800,
              kcalEstimated: const Value(383),
            ),
          );
      await db
          .into(db.cardioSessions)
          .insert(
            CardioSessionsCompanion.insert(
              localDate: '2026-11-12',
              startedAtMs: 1,
              tzOffsetMinutes: -360,
              activityName: 'Deleted',
              durationSeconds: 60,
              kcalEstimated: const Value(900),
              deletedAtMs: const Value(5),
            ),
          );
      await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              localDate: '2026-11-12',
              startedAtMs: 0,
              tzOffsetMinutes: -360,
              endedAtMs: const Value(1),
              kcalOverride: const Value(100),
            ),
          );
      await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              localDate: '2026-11-12',
              startedAtMs: 2,
              tzOffsetMinutes: -360,
              kcalOverride: const Value(700), // still running: counts nothing
            ),
          );
      final d = await db.daySummary('2026-11-12');
      final b = (await db.budgetForDay('2026-11-12'))!;
      expect(d.budget!.foodKcal, b.foodKcal);
      expect(d.budget!.goal, b.goal);
      expect(d.budget!.exerciseKcal, b.exerciseKcal);
      expect(d.budget!.left, b.left);
      expect(d.shownEaten, 1266);
      expect(d.shownBudget, 2138 + 483);
      expect(d.budget!.shownLeft, 2138 + 483 - 1266);
      expect(d.eatenKcal, 1266);
    });
  });

  group('top foods of a day', () {
    test(
      'the sample: largest first, shares 62, 14, 10, 8, 5, 1, 0, 0, 0',
      () async {
        await addMeal('2026-11-12', [
          ('egg', 'Egg', {Nutrients.protein: 11.696}),
          ('cream', 'Cream', {Nutrients.protein: 0.86}),
          ('coffee', 'Coffee', {Nutrients.protein: 0}),
          ('bread', 'Bread', {Nutrients.protein: 7.052}),
          ('butter', 'Butter', {Nutrients.protein: 0}),
        ]);
        await addMeal('2026-11-12', [
          ('chicken', 'Chicken', {Nutrients.protein: 53.664}),
          ('milk', 'Milk', {Nutrients.protein: 8.256}),
          ('rice', 'Rice', {Nutrients.protein: 4.472}),
          ('apple', 'Apple', {Nutrients.protein: 0}),
          ('nothing', 'No protein value', {Nutrients.energy: 80}),
        ], slot: 'Lunch');
        final t = await db.topFoods('2026-11-12', Nutrients.protein);
        expect(t.total, closeTo(86, 1e-9));
        expect(t.foods.map((f) => f.foodName), [
          'Chicken',
          'Egg',
          'Milk',
          'Bread',
          'Rice',
          'Cream',
          'Coffee', // 0 g, in the order logged
          'Butter',
          'Apple',
        ]);
        expect(t.foods.map((f) => f.share), [62, 14, 10, 8, 5, 1, 0, 0, 0]);
        expect(t.foods.map((f) => f.share).reduce((a, b) => a + b), 100);
        final chicken = t.foods.first;
        expect(chicken.slotName, 'Lunch');
        expect(chicken.quantity, 2);
        expect(chicken.unitLabel, 'cup');
        expect(chicken.foodRef, 'chicken');
        expect(chicken.amount, 53.664);
        expect(chicken.mealId, (await db.select(db.meals).get()).last.id);
      },
    );

    test('shares add to 100 by the largest remainder', () async {
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.fiber: 1}),
        ('b', 'B', {Nutrients.fiber: 1}),
        ('c', 'C', {Nutrients.fiber: 1}),
      ]);
      final t = await db.topFoods('2026-11-12', Nutrients.fiber);
      expect(t.foods.map((f) => f.share), [34, 33, 33]);
    });

    test('equal amounts keep the order logged, not the slot order', () async {
      await addMeal(
        '2026-11-12',
        [
          ('l', 'Lunch food', {Nutrients.fiber: 5}),
        ],
        slot: 'Lunch',
        loggedAt: 100,
      );
      await addMeal(
        '2026-11-12',
        [
          ('b', 'Breakfast food', {Nutrients.fiber: 5}),
        ],
        loggedAt: 200,
      );
      final t = await db.topFoods('2026-11-12', Nutrients.fiber);
      expect(t.foods.map((f) => f.foodName), ['Lunch food', 'Breakfast food']);
      expect(t.foods.map((f) => f.share), [50, 50]);
    });

    test('a nutrient only zeros have: listed, total 0, shares 0', () async {
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.fiber: 0}),
      ]);
      final t = await db.topFoods('2026-11-12', Nutrients.fiber);
      expect(t.total, 0);
      expect(t.foods.single.share, 0);
    });

    test('a nutrient no entry has, and a day with no food', () async {
      await eat('2026-11-12', 100);
      final t = await db.topFoods('2026-11-12', Nutrients.fiber);
      expect(t.total, isNull);
      expect(t.foods, isEmpty);
      final e = await db.topFoods('2026-11-13', Nutrients.fiber);
      expect(e.total, isNull);
      expect(e.foods, isEmpty);
    });
  });

  group('a week', () {
    // Mon 2026-11-02 to Sun 2026-11-08.
    test('seven days, Monday first, the Monday and the Sunday edge', () async {
      for (final d in [nov(0), nov(3), nov(6)]) {
        final w = await db.weekSummary(d);
        expect(w.monday, '2026-11-02');
        expect(w.sunday, '2026-11-08');
        expect(w.days.map((x) => x.localDate), [
          for (var i = 0; i < 7; i++) nov(i),
        ]);
      }
      // The day after the Sunday belongs to the next week.
      expect((await db.weekSummary('2026-11-09')).monday, '2026-11-09');
    });

    test('a day just outside the week is not counted in it', () async {
      await goalRow('2026-01-01', 2000);
      await eat('2026-11-01', 999); // the Sunday before
      await eat('2026-11-09', 999); // the Monday after
      await eat(nov(0), 100);
      await eat(nov(6), 300);
      final w = await db.weekSummary(nov(3));
      expect(w.daysWithFood, 2);
      expect(w.shownEaten, 400);
    });

    test('7 days of food: the average is over 7', () async {
      await goalRow('2026-01-01', 2000, protein: 150, carbs: 200, fat: 70);
      for (var i = 0; i < 7; i++) {
        await addMeal(nov(i), [
          ('a', 'A', {Nutrients.energy: 2000.0 + i, Nutrients.protein: 100}),
        ]);
      }
      final w = await db.weekSummary(nov(3));
      expect(w.daysWithFood, 7);
      expect(w.shownEaten, 14000 + 21);
      expect(w.shownAverageKcal, 2003);
      final p = weekLine(w, Nutrients.protein);
      expect(p.total, 700);
      expect(p.average, 100);
      expect(p.goal, 150);
      expect(p.percent, 67);
      expect(p.over, isFalse);
    });

    test('3 days of food: averages are over 3, not 7', () async {
      await goalRow('2026-01-01', 2000, protein: 100, carbs: 200, fat: 70);
      await addMeal(nov(0), [
        ('a', 'A', {Nutrients.energy: 1500, Nutrients.protein: 90}),
      ]);
      await addMeal(nov(2), [
        ('a', 'A', {Nutrients.energy: 2000, Nutrients.protein: 120}),
      ]);
      await addMeal(nov(6), [
        ('a', 'A', {Nutrients.energy: 2500, Nutrients.protein: 150}),
      ]);
      final w = await db.weekSummary(nov(3));
      expect(w.daysWithFood, 3);
      expect(w.shownEaten, 6000);
      expect(w.shownAverageKcal, 2000);
      final p = weekLine(w, Nutrients.protein);
      expect(p.average, 120);
      expect(p.percent, 120);
      expect(p.over, isTrue);
      // Under or over compares only the days with food: 3 x 2000 - 6000.
      expect(w.shownBudget, 6000);
      expect(w.shownUnder, 0);
    });

    test('a week with no food has no averages and no totals', () async {
      await goalRow('2026-01-01', 2000);
      final w = await db.weekSummary(nov(3));
      expect(w.daysWithFood, 0);
      expect(w.shownEaten, 0);
      expect(w.shownAverageKcal, isNull);
      expect(w.shownBudget, isNull);
      expect(w.shownUnder, isNull);
      expect(w.days.every((d) => d.shownBudget == 2000), isTrue);
      for (final n in w.nutrients) {
        expect(n.total, isNull);
        expect(n.average, isNull);
        expect(n.percent, isNull);
      }
    });

    test('a nutrient is not listed for the week when no entry has it', () async {
      await goalRow('2026-01-01', 2000);
      await addMeal(nov(1), [
        ('a', 'A', {Nutrients.fiber: 0, Nutrients.energy: 10}),
      ]);
      await addMeal(nov(2), [
        ('a', 'A', {Nutrients.energy: 10}),
      ]);
      final w = await db.weekSummary(nov(3));
      final fiber = weekLine(w, Nutrients.fiber);
      expect(fiber.total, 0); // one zero on one day is a number
      expect(fiber.average, 0); // 0 over 2 days with food
      expect(weekLine(w, Nutrients.sugar).listed, isFalse);
    });

    test('each day uses its own goals row, exercise and over', () async {
      await goalRow('2026-01-01', 2000, protein: 100, carbs: 200, fat: 60);
      await goalRow(nov(3), 1800, protein: 120, carbs: 150, fat: 50);
      for (var i = 0; i < 7; i++) {
        await addMeal(nov(i), [
          ('a', 'A', {Nutrients.energy: 1900, Nutrients.protein: 90}),
        ]);
      }
      await db
          .into(db.cardioSessions)
          .insert(
            CardioSessionsCompanion.insert(
              localDate: nov(4),
              startedAtMs: 0,
              tzOffsetMinutes: -360,
              activityName: 'Running',
              durationSeconds: 1800,
              kcalOverride: const Value(300),
            ),
          );
      final w = await db.weekSummary(nov(1));
      expect(w.days.map((d) => d.shownBudget), [
        2000, 2000, 2000, // Mon to Wed: the first row
        1800, 2100, 1800, 1800, // Thu on: the second, Fri with 300 exercise
      ]);
      expect(w.days.map((d) => d.over), [
        false,
        false,
        false,
        true,
        false,
        true,
        true,
      ]);
      expect(w.shownBudget, 3 * 2000 + 1800 + 2100 + 1800 + 1800);
      expect(w.shownUnder, w.shownBudget! - 7 * 1900);
      final p = weekLine(w, Nutrients.protein);
      // Goals 100 on three days and 120 on four: the mean is 111.43.
      expect(p.goal, closeTo((3 * 100 + 4 * 120) / 7, 1e-9));
      expect(p.average, 90);
      expect(p.percent, 81);
    });

    test('a week over a month boundary', () async {
      await goalRow('2026-01-01', 2000);
      await eat('2026-09-30', 100);
      await eat('2026-10-01', 200);
      await eat('2026-09-28', 300);
      final w = await db.weekSummary('2026-10-02');
      expect(w.monday, '2026-09-28');
      expect(w.sunday, '2026-10-04');
      expect(w.days[2].localDate, '2026-09-30');
      expect(w.shownEaten, 600);
      expect(w.daysWithFood, 3);
    });

    test('a week over a year boundary', () async {
      await goalRow('2026-01-01', 2000);
      await eat('2026-12-31', 100);
      await eat('2027-01-03', 200);
      final w = await db.weekSummary('2026-12-30');
      expect(w.monday, '2026-12-28');
      expect(w.sunday, '2027-01-03');
      expect(w.days.map((d) => d.localDate), [
        '2026-12-28',
        '2026-12-29',
        '2026-12-30',
        '2026-12-31',
        '2027-01-01',
        '2027-01-02',
        '2027-01-03',
      ]);
      expect(w.shownEaten, 300);
    });

    test('a daylight saving week has seven distinct days', () async {
      // US time ends Sunday 2026-11-01 (a 25 hour day) and starts Sunday
      // 2026-03-08 (a 23 hour day).
      await goalRow('2020-01-01', 2000);
      for (final (sunday, monday) in [
        ('2026-11-01', '2026-10-26'),
        ('2026-03-08', '2026-03-02'),
      ]) {
        await eat(sunday, 100);
        final w = await db.weekSummary(sunday);
        expect(w.monday, monday);
        expect(w.days.map((d) => d.localDate).toSet().length, 7);
        expect(w.days.last.localDate, sunday);
        expect(w.days.last.hasFood, isTrue);
        expect(w.daysWithFood, 1);
      }
    });

    test('week top foods group the same food across days', () async {
      await addMeal(nov(0), [
        ('egg', 'Egg', {Nutrients.protein: 12}),
        ('rice', 'Rice', {Nutrients.protein: 4}),
      ]);
      await addMeal(nov(2), [
        ('egg', 'Egg', {Nutrients.protein: 12}),
        ('chicken', 'Chicken', {Nutrients.protein: 20}),
      ]);
      await addMeal(nov(5), [
        ('egg', 'Egg', {Nutrients.protein: 12}),
        ('apple', 'Apple', {Nutrients.protein: 0}),
        ('plain', 'No protein', {Nutrients.energy: 1}),
      ]);
      await addMeal(nov(7), [
        ('egg', 'Egg next week', {Nutrients.protein: 99}),
      ]);
      final t = await db.weekTopFoods(nov(3), Nutrients.protein);
      expect(t.total, 60);
      expect(t.foods.map((f) => f.foodRef), ['egg', 'chicken', 'rice', 'apple']);
      expect(t.foods.map((f) => f.amount), [36, 20, 4, 0]);
      expect(t.foods.map((f) => f.timesLogged), [3, 1, 1, 1]);
      // 36/60 is 60%, 20/60 is 33.3%, 4/60 is 6.7%: 60 + 33 + 7 = 100.
      expect(t.foods.map((f) => f.share), [60, 33, 7, 0]);
      expect(t.foods.first.foodName, 'Egg');
    });

    test('week top foods for a nutrient nothing has', () async {
      await eat(nov(0), 100);
      final t = await db.weekTopFoods(nov(3), Nutrients.fiber);
      expect(t.total, isNull);
      expect(t.foods, isEmpty);
    });
  });

  group('streams', () {
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    MealLineInput lineOf(double kcal, {int? existingId}) => MealLineInput(
      foodRef: 'local:1',
      foodName: 'Food',
      quantity: 1,
      unitLabel: 'serving',
      baseQuantity: 1,
      baseUnit: 'serving',
      nutrients: {Nutrients.energy: kcal},
      existingId: existingId,
    );

    final at = Now.fromLocal('2026-11-12', 720, -360);

    test('the day re-emits after a meal is saved, edited and deleted, and '
        'after a goal change', () async {
      await goalRow('2026-01-01', 2000);
      final seen = <(double, int?)>[];
      final sub = db
          .watchDaySummary('2026-11-12')
          .listen(
            (d) => seen.add((
              d.eatenKcal,
              line(d, Nutrients.energy).goal?.toInt(),
            )),
          );
      await settle();
      final m = await db.saveMeal(
        now: at,
        localDate: '2026-11-12',
        slotId: await slotId('Breakfast'),
        lines: [lineOf(100)],
      );
      await settle();
      await db.editMeal(
        m.meal.id,
        now: at,
        lines: [lineOf(250, existingId: m.entries.single.entry.id)],
      );
      await settle();
      await db.deleteMeal(m.meal.id);
      await settle();
      await db.saveGoals(
        const GoalInput(
          activity: ActivityLevel.lightlyActive,
          rate: WeeklyRate.stay,
          ownCalories: 1700,
        ),
        at,
      );
      await settle();
      await sub.cancel();
      expect(seen.first, (0.0, 2000));
      expect(seen.map((s) => s.$1), containsAllInOrder([0.0, 100, 250, 0.0]));
      expect(seen.last.$2, 1700);
    });

    test('top foods and the week re-emit too', () async {
      await goalRow('2026-01-01', 2000);
      final day = <int>[];
      final week = <int>[];
      final weekFoods = <int>[];
      final s1 = db
          .watchTopFoods('2026-11-12', Nutrients.protein)
          .listen((t) => day.add(t.foods.length));
      final s2 = db
          .watchWeekSummary('2026-11-12')
          .listen((w) => week.add(w.daysWithFood));
      final s3 = db
          .watchWeekTopFoods('2026-11-12', Nutrients.protein)
          .listen((t) => weekFoods.add(t.foods.length));
      await settle();
      await addMeal('2026-11-12', [
        ('a', 'A', {Nutrients.protein: 5}),
      ]);
      await settle();
      final before = week.length;
      await db
          .into(db.weightEntries)
          .insert(
            WeightEntriesCompanion.insert(
              localDate: '2026-11-12',
              measuredAtMs: 0,
              tzOffsetMinutes: -360,
              weightKg: 80,
              createdAtMs: 0,
              updatedAtMs: 0,
            ),
          );
      await settle();
      await s1.cancel();
      await s2.cancel();
      await s3.cancel();
      expect(day.first, 0);
      expect(day.last, 1);
      expect(week.first, 0);
      expect(week.last, 1);
      expect(weekFoods.first, 0);
      expect(weekFoods.last, 1);
      expect(week.length, greaterThan(before)); // the weigh-in re-emitted
    });
  });
}
