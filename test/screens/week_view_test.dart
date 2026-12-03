// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/nutrients.dart';
import 'package:daybook/screens/summary/nutrient_detail_screen.dart';
import 'package:daybook/screens/summary/nutrient_row.dart';
import 'package:daybook/screens/summary/week_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'summary_harness.dart';

// The Summary tab, week view (task 6.2; summary.html frame 3). The sample week
// is Mon, Nov 2 to Sun, Nov 8 with the frame's numbers.

void main() {
  final h = SummaryHarness();
  h.register();

  const tall = Size(400, 2600);

  Finder d(String text) => find.descendant(
    of: find.byType(NutrientDetailScreen),
    matching: find.text(text),
  );

  Finder row(int id) =>
      find.byWidgetPredicate((w) => w is NutrientRow && w.id == id);
  Finder inRow(int id, String text) =>
      find.descendant(of: row(id), matching: find.text(text));
  List<DayBarPainter> bars(WidgetTester tester) => [
    for (final c in tester.widgetList<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DayBarPainter,
      ),
    ))
      c.painter! as DayBarPainter,
  ];

  /// One food a day, [kcal] and [protein], and the day's saved goal and run.
  Future<void> eat(WidgetTester tester, String date, int kcal) =>
      h.seedMeal(tester, date, 1, [
        food('Plate', {
          Nutrients.energy: kcal.toDouble(),
          Nutrients.protein: 100,
        }),
      ]);

  /// The frame's week. Budgets 2,154 up to Saturday and 2,138 on Sunday, plus
  /// each day's run.
  Future<void> frameWeek(WidgetTester tester) async {
    await h.seedGoals(tester: tester, kcal: 2154, from: at('2026-10-18', 8, 0));
    await h.seedGoals(tester: tester, kcal: 2138, from: at('2026-11-08', 8, 0));
    const eaten = [2090, 2175, 1940, 2050, 2380, 1960, 2110];
    const runs = [242.0, 0.0, 231.0, 253.0, 0.0, 384.0, 0.0];
    for (var i = 0; i < 7; i++) {
      final date = '2026-11-0${2 + i}';
      await eat(tester, date, eaten[i]);
      if (runs[i] > 0) await h.seedRun(tester, runs[i], date);
    }
  }

  Future<void> openWeek(
    WidgetTester tester, {
    Size size = tall,
    double scale = 1,
  }) async {
    await h.openApp(tester, size: size, textScale: scale);
    await h.openSummary(tester, until: find.byType(NavigationBar));
    await tester.tap(find.text('Week'));
    await settle(tester);
    await waitFor(tester, find.byType(WeekView));
  }

  h.appTest('the frame week: average, sentence, bars with budget lines, over '
      'hatched', (tester) async {
    h.now = at('2026-11-08', 21, 0);
    await frameWeek(tester);
    await openWeek(tester);
    expect(find.text('Mon, Nov 2 to Sun, Nov 8'), findsOneWidget);
    expect(find.text('2,101'), findsOneWidget);
    expect(find.text('kcal a day, average'), findsOneWidget);
    expect(
      find.text('Eaten 14,705 of a 16,172 budget this week: 1,467 under.'),
      findsOneWidget,
    );
    final b = bars(tester);
    expect(
      [for (final p in b) p.eaten],
      [2090, 2175, 1940, 2050, 2380, 1960, 2110],
    );
    expect(
      [for (final p in b) p.budget],
      [2396, 2154, 2385, 2407, 2154, 2538, 2138],
    );
    expect(
      [for (final p in b) p.hatched],
      [false, true, false, false, true, false, false],
    );
    // The kcal number of each day, and the word for the over days.
    expect(find.text('2,090'), findsOneWidget);
    expect(find.text('over'), findsNWidgets(2));
    expect(find.textContaining('Bars are kcal eaten'), findsOneWidget);
  });

  h.appTest('each day reads as one spoken node', (tester) async {
    final semantics = tester.ensureSemantics();
    h.now = at('2026-11-08', 21, 0);
    await frameWeek(tester);
    await openWeek(tester);
    expect(
      find.bySemanticsLabel('Monday: 2,090 of 2,396 kcal'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Tuesday: 2,175 of 2,154 kcal, over'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  h.appTest('nutrient averages: a day with food counts, same row as the day', (
    tester,
  ) async {
    h.now = at('2026-11-08', 21, 0);
    await frameWeek(tester);
    await openWeek(tester);
    expect(
      find.text("Daily average, tap one for the week's top foods"),
      findsOneWidget,
    );
    expect(inRow(Nutrients.protein, '100 g'), findsOneWidget);
    expect(inRow(Nutrients.protein, '67% of 150'), findsOneWidget);
    expect(inRow(Nutrients.sugar, 'not listed'), findsOneWidget);
    expect(inRow(Nutrients.sugar, 'no goal'), findsOneWidget);
  });

  h.appTest(
    '3 days of food: the others are empty, and days to come are blank',
    (tester) async {
      h.now = at('2026-11-05', 15, 0); // Thursday
      await h.seedGoals(
        tester: tester,
        kcal: 2000,
        from: at('2026-10-18', 8, 0),
      );
      await eat(tester, '2026-11-02', 1800);
      await eat(tester, '2026-11-03', 2000);
      await eat(tester, '2026-11-05', 2200);
      final semantics = tester.ensureSemantics();
      await openWeek(tester);
      // Back one week: this test's week is the one with today in it.
      expect(find.text('Mon, Nov 2 to Sun, Nov 8'), findsOneWidget);
      expect(
        find.text('2,000'),
        findsNWidgets(2),
      ); // 6,000 over 3 days, and Tuesday's bar
      expect(
        find.text('Eaten 6,000 of a 6,000 budget this week: 0 under.'),
        findsOneWidget,
      );
      final b = bars(tester);
      expect([for (final p in b) p.eaten], [1800, 2000, 0, 2200, 0, 0, 0]);
      // A day with no food has its line; a day to come has none.
      expect(
        [for (final p in b) p.budget],
        [2000, 2000, 2000, 2000, null, null, null],
      );
      expect(
        find.bySemanticsLabel('Wednesday: nothing logged'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Friday: not yet'), findsOneWidget);
      expect(find.text('1,800'), findsOneWidget);
      semantics.dispose();
    },
  );

  h.appTest('a week with no food says so and shows no averages', (
    tester,
  ) async {
    await h.seedGoals(tester: tester);
    await openWeek(tester);
    expect(find.text('Nothing logged this week.'), findsOneWidget);
    expect(find.byType(NutrientRow), findsNothing);
    expect(find.textContaining('Daily average'), findsNothing);
    expect(find.textContaining('kcal a day'), findsNothing);
    expect(find.textContaining('this week:'), findsNothing);
  });

  h.appTest('a first week where goals start midweek: the average has every '
      'day, the sentence only the days with a budget', (tester) async {
    h.now = at('2026-11-08', 21, 0);
    await h.seedGoals(tester: tester, kcal: 2000, from: at('2026-11-04', 8, 0));
    await eat(tester, '2026-11-02', 1000); // before any goals
    await eat(tester, '2026-11-04', 1500);
    await eat(tester, '2026-11-05', 1700);
    final semantics = tester.ensureSemantics();
    await openWeek(tester);
    expect(find.text('1,400'), findsOneWidget); // 4,200 over 3 days
    expect(
      find.text('Eaten 3,200 of a 4,000 budget this week: 800 under.'),
      findsOneWidget,
    );
    expect(bars(tester).first.budget, isNull);
    expect(find.bySemanticsLabel('Monday: 1,000 kcal'), findsOneWidget);
    semantics.dispose();
  });

  h.appTest("a week's goal is the mean of the days' goals, shown whole", (
    tester,
  ) async {
    h.now = at('2026-11-08', 21, 0);
    await h.seedGoals(
      tester: tester,
      from: at('2026-10-18', 8, 0),
      overrides: {Nutrients.sodium: 2300},
    );
    await h.seedGoals(
      tester: tester,
      from: at('2026-11-07', 8, 0),
      overrides: {Nutrients.sodium: 1500},
    );
    // Five days at 2,300 and two at 1,500: 14,500 over 7 is 2,071.43.
    for (var i = 0; i < 7; i++) {
      await h.seedMeal(tester, '2026-11-0${2 + i}', 1, [
        food('Plate', {Nutrients.energy: 100, Nutrients.sodium: 1000}),
      ]);
    }
    await openWeek(tester);
    expect(
      find.descendant(
        of: row(Nutrients.sodium),
        matching: find.textContaining('% of 2,071'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('2,071.'), findsNothing);
    await tester.tap(row(Nutrients.sodium));
    await settle(tester);
    await waitFor(tester, find.textContaining('Top foods'));
    expect(d('Goal 2,071 mg. 48% of the goal.'), findsOneWidget);
  });

  // B4: a typed goal that is the same on every day with food is shown as on
  // the day. Only a real mean of differing goals is written like an amount.
  Future<void> sevenSodiumDays(WidgetTester tester) async {
    for (var i = 0; i < 7; i++) {
      await h.seedMeal(tester, '2026-11-0${2 + i}', 1, [
        food('Plate', {Nutrients.energy: 100, Nutrients.iron: 10}),
      ]);
    }
  }

  h.appTest('a typed decimal goal the same on every day shows its decimals on '
      'the week', (tester) async {
    h.now = at('2026-11-08', 21, 0);
    await h.seedGoals(
      tester: tester,
      from: at('2026-10-18', 8, 0),
      overrides: {Nutrients.iron: 28.5},
    );
    await sevenSodiumDays(tester);
    await openWeek(tester);
    expect(
      find.descendant(
        of: row(Nutrients.iron),
        matching: find.textContaining('% of 28.5'),
      ),
      findsOneWidget,
    );
    await tester.tap(row(Nutrients.iron));
    await settle(tester);
    await waitFor(tester, find.textContaining('Top foods'));
    expect(d('Goal 28.5 mg. 35% of the goal.'), findsOneWidget);
  });

  h.appTest('differing typed goals show as a mean, like an amount', (
    tester,
  ) async {
    h.now = at('2026-11-08', 21, 0);
    await h.seedGoals(
      tester: tester,
      from: at('2026-10-18', 8, 0),
      overrides: {Nutrients.iron: 28.5},
    );
    await h.seedGoals(
      tester: tester,
      from: at('2026-11-07', 8, 0),
      overrides: {Nutrients.iron: 20.5},
    );
    await sevenSodiumDays(tester);
    await openWeek(tester);
    // Five days at 28.5 and two at 20.5: 183.5 over 7 is 26.21.
    expect(
      find.descendant(
        of: row(Nutrients.iron),
        matching: find.textContaining('% of 26'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('26.2'), findsNothing);
    await tester.tap(row(Nutrients.iron));
    await settle(tester);
    await waitFor(tester, find.textContaining('Top foods'));
    expect(d('Goal 26 mg. 38% of the goal.'), findsOneWidget);
  });

  h.appTest('over the week budget the sentence says over, with no minus', (
    tester,
  ) async {
    h.now = at('2026-11-08', 21, 0);
    await h.seedGoals(tester: tester, kcal: 1000, from: at('2026-10-18', 8, 0));
    await eat(tester, '2026-11-02', 1200);
    await eat(tester, '2026-11-03', 1300);
    await openWeek(tester);
    expect(
      find.text('Eaten 2,500 of a 2,000 budget this week: 500 over.'),
      findsOneWidget,
    );
  });

  h.appTest("tapping a nutrient lists the week's top foods, with no meal to "
      'open', (tester) async {
    h.now = at('2026-11-08', 21, 0);
    await frameWeek(tester);
    await openWeek(tester);
    await tester.tap(row(Nutrients.protein));
    await settle(tester);
    await waitFor(tester, find.text('Top foods for the week'));
    expect(find.byType(NutrientDetailScreen), findsOneWidget);
    expect(d('Mon, Nov 2 to Sun, Nov 8'), findsOneWidget);
    expect(d('Daily average'), findsOneWidget);
    expect(d('100 g'), findsOneWidget);
    expect(d('Goal 150 g. 67% of the goal.'), findsOneWidget);
    // One row for the food, its total for the week, all of the share.
    expect(d('Plate'), findsOneWidget);
    expect(d('700 g'), findsOneWidget);
    expect(d('100%'), findsOneWidget);
    await tester.tap(d('Plate'));
    await settle(tester);
    expect(find.text('Editing Breakfast'), findsNothing);
  });

  for (final width in [344.0, 673.0]) {
    for (final scale in [1.0, 2.0]) {
      h.appTest('week view: no overflow at ${width.toInt()} dp, text x$scale, '
          'and 48 dp rows', (tester) async {
        h.now = at('2026-11-08', 21, 0);
        await frameWeek(tester);
        await openWeek(tester, size: Size(width, 6000), scale: scale);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(row(Nutrients.protein)).height,
          greaterThanOrEqualTo(48),
        );
        expect(find.text('Mon'), findsOneWidget);
        // The seven bars are painted at their full height, each in its own
        // column of the width.
        final paints = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is DayBarPainter,
        );
        expect(paints, findsNWidgets(7));
        for (var i = 0; i < 7; i++) {
          final size = tester.getSize(paints.at(i));
          expect(size.height, 140);
          expect(size.width, greaterThan(0));
          expect(size.width, lessThanOrEqualTo(width / 7));
        }
        expect(bars(tester), hasLength(7));
      });
    }
  }
}
