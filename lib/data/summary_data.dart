// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:drift/drift.dart' show ResultSetImplementation;

import '../math/calorie_budget.dart';
import '../math/summary_math.dart';
import '../util/dates.dart';
import 'database.dart';
import 'food_data.dart';
import 'goal_data.dart';
import 'nutrients.dart';

// The data behind the Summary tab: a day's totals against goals, which foods
// gave the most of a nutrient, and the week. Everything is read from the same
// places Home reads (the day's calories come from budgetForDay, the goals
// from goalsForDay), so the numbers agree by construction. Totals are
// unrounded; rounding is for display, and the screen does it. No user-facing
// text here.

/// One tracked nutrient on one day.
class NutrientLine {
  const NutrientLine({
    required this.id,
    required this.total,
    required this.goal,
    required this.percent,
    required this.over,
  });

  final int id;

  /// The unrounded total, or null when "not listed": no entry that day has a
  /// stored value for it. A stored 0 is a total of 0, not "not listed".
  final double? total;

  /// The goal that applied on the day, or null for "no goal".
  final double? goal;

  /// Whole percent of the goal from the unrounded total (see [percentOfGoal]).
  /// Above 100 when over. Null when there is no goal or no total.
  final int? percent;

  /// The shown percent is above 100, so 100.4 of 100 reads "100%" and is not
  /// over. False when there is no percent (no goal, or a goal of 0).
  final bool over;

  bool get listed => total != null;
}

/// One day: calories and the budget (from budgetForDay), and every tracked
/// nutrient except calories in the order of [Nutrients.tracked]. Calories are
/// not a nutrient line: they live only in the budget part.
class DaySummary {
  const DaySummary({
    required this.localDate,
    required this.budget,
    required this.hasFood,
    required this.totals,
    required this.goals,
    required this.nutrients,
  });

  final String localDate;

  /// From budgetForDay, the same object Home shows. Null before any goals.
  final DayBudget? budget;

  /// The day has at least one logged entry.
  final bool hasFood;

  /// Unrounded totals; a nutrient is in it only if some entry has it.
  final Map<int, double> totals;

  /// The goal for each nutrient that has one on this day.
  final Map<int, double> goals;
  final List<NutrientLine> nutrients;

  /// The day's calories eaten, unrounded.
  double get eatenKcal => totals[Nutrients.energy] ?? 0;

  /// Calories eaten as shown: the same number Home shows.
  int get shownEaten => budget?.shownFood ?? roundForDisplay(eatenKcal);

  /// Goal plus add-back as shown (the budget), or null before any goals.
  int? get shownBudget =>
      budget == null ? null : budget!.shownGoal + budget!.shownAddBack;

  /// Eaten is above the budget, as Home counts it (shown left below zero).
  bool get over => budget != null && budget!.shownLeft < 0;
}

/// One entry that gave some of a nutrient on a day.
class TopFood {
  const TopFood({
    required this.entryId,
    required this.mealId,
    required this.foodRef,
    required this.foodName,
    required this.quantity,
    required this.unitLabel,
    required this.slotName,
    required this.amount,
    required this.share,
  });

  final int entryId;

  /// The meal the entry is in, so the screen can open it.
  final int mealId;
  final String foodRef;
  final String foodName;

  /// The amount as logged ("200 g", "2 egg").
  final double quantity;
  final String unitLabel;
  final String slotName;

  /// The unrounded amount of the nutrient.
  final double amount;

  /// Whole percent of the total; the shares add to 100.
  final int share;
}

/// One food over a week: every entry of the same food added together.
class WeekTopFood {
  const WeekTopFood({
    required this.foodRef,
    required this.foodName,
    required this.amount,
    required this.share,
  });

  /// The food's ref; [foodName] is the name on its latest logged entry in the
  /// week, so a food renamed between two days shows its newer name.
  final String foodRef;
  final String foodName;
  final double amount;
  final int share;
}

/// Foods largest first, with the total they add up to. [total] is null when
/// no entry has a value for the nutrient.
class TopFoods<T> {
  const TopFoods(this.nutrientId, this.total, this.foods);

  final int nutrientId;
  final double? total;
  final List<T> foods;
}

/// A nutrient over a week, per day with food logged.
class WeekNutrient {
  const WeekNutrient({
    required this.id,
    required this.total,
    required this.average,
    required this.goal,
    required this.percent,
    required this.over,
    this.goalVaries = false,
  });

  final int id;

  /// The unrounded sum over the week, or null when no entry in the week has a
  /// value for it ("not listed").
  final double? total;

  /// [total] over the days with food logged. Null when [total] is null.
  final double? average;

  /// The mean of the goals that applied on the days with food (each day's
  /// own), or null when none of those days has a goal for it.
  final double? goal;

  /// The days' goals were not all the same, so [goal] is a true mean.
  final bool goalVaries;

  /// [average] as a whole percent of [goal].
  final int? percent;

  /// [percent] is above 100 (the shown percent, as for a day).
  final bool over;

  bool get listed => total != null;
}

/// Monday to Sunday.
class WeekSummary {
  const WeekSummary({
    required this.monday,
    required this.days,
    required this.nutrients,
  });

  final String monday;

  /// Seven days, Monday first. Days after today are here with no food.
  final List<DaySummary> days;
  final List<WeekNutrient> nutrients;

  String get sunday => addDays(monday, 6);
  Iterable<DaySummary> get _withFood => days.where((d) => d.hasFood);

  // The days the budget sentence is about: food and a budget. A day with food
  // but no goals yet is left out, so budget minus eaten is always under.
  Iterable<DaySummary> get _budgeted =>
      _withFood.where((d) => d.shownBudget != null);

  int get daysWithFood => _withFood.length;

  // The headline ("2,101 kcal a day, average"): every day with food.

  /// Calories eaten over ALL days with food: the sum of each day's shown
  /// number. For the headline only; the budget sentence uses
  /// [shownEatenOnBudgetDays].
  int get shownEatenAllDays => _withFood.fold(0, (a, d) => a + d.shownEaten);

  /// [shownEatenAllDays] over [daysWithFood], for the headline. Null for a
  /// week with no food.
  int? get shownAverageKcal => daysWithFood == 0
      ? null
      : roundForDisplay(shownEatenAllDays / daysWithFood);

  // The budget sentence ("N under budget"): days with food AND a budget.

  /// Calories eaten over the days with food that have a budget. For the
  /// budget sentence only: [shownBudget] minus this is [shownUnder].
  int get shownEatenOnBudgetDays =>
      _budgeted.fold(0, (a, d) => a + d.shownEaten);

  /// The budgets of the days with food and a budget (each its own goal and
  /// exercise), or null when there is none.
  int? get shownBudget => _budgeted.isEmpty
      ? null
      : _budgeted.fold<int>(0, (a, d) => a + d.shownBudget!);

  /// [shownBudget] minus [shownEatenOnBudgetDays]: positive is under,
  /// negative is over. Null when there is no such day.
  int? get shownUnder =>
      shownBudget == null ? null : shownBudget! - shownEatenOnBudgetDays;
}

extension SummaryData on AppDatabase {
  // The goal of a nutrient on a day, from the one place goals are stored: the
  // goals row for calories and macros (null with no macro goals), else the
  // Daily Value with the user's changes. Null is "no goal".
  Map<int, double> _goalsOf(GoalsForDay? g) {
    if (g == null) return {};
    final m = g.macros;
    // The goals row comes last, so a stray nutrient-goal row for calories or a
    // macro can never replace it.
    return {
      ...g.nutrientGoals,
      if (g.calories != null) Nutrients.energy: g.calories!.toDouble(),
      if (m != null) ...{
        Nutrients.protein: m.proteinG,
        Nutrients.carbs: m.carbsG,
        Nutrients.fat: m.fatG,
      },
    };
  }

  // The tables a summary depends on. Weigh-ins feed no goal or summary number
  // (a calculated goal is written to goals when it is saved); the table is
  // watched only because the lead asked for it.
  List<ResultSetImplementation> get _summaryTables => [
    goals,
    goalNutrients,
    cardioSessions,
    workouts,
    weightEntries,
    meals,
    mealEntries,
    mealEntryNutrients,
    mealSlots,
  ];

  /// A day's totals against the goals that applied on it.
  Future<DaySummary> daySummary(String localDate) => transaction(() async {
    final log = await loadDay(localDate);
    final goals = _goalsOf(await goalsForDay(localDate));
    final totals = log.totals;
    return DaySummary(
      localDate: localDate,
      budget: await budgetForDay(localDate),
      hasFood: log.meals.any((m) => m.entries.isNotEmpty),
      totals: totals,
      goals: goals,
      nutrients: [
        for (final n in Nutrients.tracked)
          if (n.id != Nutrients.energy) _line(n.id, totals[n.id], goals[n.id]),
      ],
    );
  });

  NutrientLine _line(int id, double? total, double? goal) {
    final percent = total == null ? null : percentOfGoal(total, goal);
    return NutrientLine(
      id: id,
      total: total,
      goal: goal,
      percent: percent,
      over: percent != null && percent > 100,
    );
  }

  Stream<DaySummary> watchDaySummary(String localDate) =>
      liveQuery(this, _summaryTables, () => daySummary(localDate));

  /// The entries of a day that have a value for [nutrientId], largest first.
  /// Ties stay in the order logged (meal logged time, then its id, then the
  /// line's position). Entries with 0 are listed with a 0% share; entries
  /// with no value are left out.
  Future<TopFoods<TopFood>> topFoods(String localDate, int nutrientId) async {
    final log = await loadDay(localDate);
    final meals = [...log.meals]
      ..sort((a, b) {
        final t = a.meal.loggedAtMs.compareTo(b.meal.loggedAtMs);
        return t != 0 ? t : a.meal.id.compareTo(b.meal.id);
      });
    final rows = <(StoredMeal, StoredEntry, double)>[
      for (final m in meals)
        for (final e in m.entries)
          if (e.nutrients[nutrientId] != null) (m, e, e.nutrients[nutrientId]!),
    ];
    final order = List<int>.generate(rows.length, (i) => i)
      ..sort((a, b) {
        final c = rows[b].$3.compareTo(rows[a].$3);
        return c != 0 ? c : a.compareTo(b);
      });
    final sorted = [for (final i in order) rows[i]];
    // Largest remainder, so the shares shown add to exactly 100 (see
    // sharesOf).
    final shares = sharesOf([for (final r in sorted) r.$3]);
    return TopFoods(
      nutrientId,
      rows.isEmpty ? null : rows.fold<double>(0, (a, r) => a + r.$3),
      [
        for (var i = 0; i < sorted.length; i++)
          TopFood(
            entryId: sorted[i].$2.entry.id,
            mealId: sorted[i].$1.meal.id,
            foodRef: sorted[i].$2.entry.foodRef,
            foodName: sorted[i].$2.entry.foodName,
            quantity: sorted[i].$2.entry.quantity,
            unitLabel: sorted[i].$2.entry.unitLabel,
            slotName: sorted[i].$1.slotName,
            amount: sorted[i].$3,
            share: shares[i],
          ),
      ],
    );
  }

  Stream<TopFoods<TopFood>> watchTopFoods(String localDate, int nutrientId) =>
      liveQuery(this, _summaryTables, () => topFoods(localDate, nutrientId));

  /// The Monday to Sunday week that contains [dayInWeek].
  Future<WeekSummary> weekSummary(String dayInWeek) => transaction(() async {
    final monday = mondayOf(dayInWeek);
    final days = <DaySummary>[
      for (var i = 0; i < 7; i++) await daySummary(addDays(monday, i)),
    ];
    final withFood = days.where((d) => d.hasFood).toList();
    return WeekSummary(
      monday: monday,
      days: days,
      nutrients: [
        for (final n in Nutrients.tracked)
          if (n.id != Nutrients.energy) _weekNutrient(n.id, days, withFood),
      ],
    );
  });

  WeekNutrient _weekNutrient(
    int id,
    List<DaySummary> days,
    List<DaySummary> withFood,
  ) {
    final listed = days.where((d) => d.totals[id] != null);
    final total = listed.isEmpty
        ? null
        : listed.fold<double>(0, (a, d) => a + d.totals[id]!);
    final average = total == null || withFood.isEmpty
        ? null
        : total / withFood.length;
    final goalDays = withFood.where((d) => d.goals[id] != null).toList();
    final varies = goalDays.any(
      (d) => d.goals[id] != goalDays.first.goals[id],
    );
    // The same goal every day is that goal exactly, not a sum divided back.
    final goal = goalDays.isEmpty
        ? null
        : !varies
        ? goalDays.first.goals[id]
        : goalDays.fold<double>(0, (a, d) => a + d.goals[id]!) /
              goalDays.length;
    final percent = average == null ? null : percentOfGoal(average, goal);
    return WeekNutrient(
      id: id,
      total: total,
      average: average,
      goal: goal,
      percent: percent,
      over: percent != null && percent > 100,
      goalVaries: varies,
    );
  }

  Stream<WeekSummary> watchWeekSummary(String dayInWeek) =>
      liveQuery(this, _summaryTables, () => weekSummary(dayInWeek));

  /// The week's foods for [nutrientId]: the same food (by its ref) on several
  /// days is one row with its total for the week, largest first, ties in the
  /// order first logged. Entries with no value are left out.
  Future<TopFoods<WeekTopFood>> weekTopFoods(
    String dayInWeek,
    int nutrientId,
  ) => transaction(() async {
    final monday = mondayOf(dayInWeek);
    final amount = <String, double>{};
    final name = <String, String>{};
    for (var i = 0; i < 7; i++) {
      final day = (await topFoods(addDays(monday, i), nutrientId));
      // topFoods is by size; restore the order logged for "first logged".
      final entries = [...day.foods]
        ..sort((a, b) => a.entryId.compareTo(b.entryId));
      for (final f in entries) {
        amount[f.foodRef] = (amount[f.foodRef] ?? 0) + f.amount;
        // The latest logged name wins (days run Monday on, entries in the
        // order logged).
        name[f.foodRef] = f.foodName;
      }
    }
    final refs = amount.keys.toList();
    final order = List<int>.generate(refs.length, (i) => i)
      ..sort((a, b) {
        final c = amount[refs[b]]!.compareTo(amount[refs[a]]!);
        return c != 0 ? c : a.compareTo(b);
      });
    final sorted = [for (final i in order) refs[i]];
    final shares = sharesOf([for (final r in sorted) amount[r]!]);
    return TopFoods(
      nutrientId,
      refs.isEmpty ? null : amount.values.fold<double>(0, (a, b) => a + b),
      [
        for (var i = 0; i < sorted.length; i++)
          WeekTopFood(
            foodRef: sorted[i],
            foodName: name[sorted[i]]!,
            amount: amount[sorted[i]]!,
            share: shares[i],
          ),
      ],
    );
  });

  Stream<TopFoods<WeekTopFood>> watchWeekTopFoods(
    String dayInWeek,
    int nutrientId,
  ) => liveQuery(
    this,
    _summaryTables,
    () => weekTopFoods(dayInWeek, nutrientId),
  );
}
