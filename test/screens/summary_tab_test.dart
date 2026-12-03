// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/nutrients.dart';
import 'package:daybook/screens/summary/nutrient_detail_screen.dart';
import 'package:daybook/screens/summary/nutrient_row.dart';
import 'package:daybook/screens/summary/week_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'summary_harness.dart';

// The Summary tab, day view (task 6.2; summary.html frame 1) over the sample
// day: breakfast and lunch, goals 2,138 and a 383 kcal run. Eaten 1,265, so
// 1,256 left (Home's own test uses the same day).

void main() {
  final h = SummaryHarness();
  h.register();

  const tall = Size(400, 2600);

  Finder row(int id) =>
      find.byWidgetPredicate((w) => w is NutrientRow && w.id == id);
  Finder inRow(int id, String text) =>
      find.descendant(of: row(id), matching: find.text(text));
  NutrientBarPainter bar(WidgetTester tester, int id) =>
      tester
              .widget<CustomPaint>(
                find.descendant(
                  of: row(id),
                  matching: find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is NutrientBarPainter,
                  ),
                ),
              )
              .painter!
          as NutrientBarPainter;
  Finder prev(String what) => find.byWidgetPredicate(
    (w) => w is IconButton && w.tooltip == 'Previous $what',
  );
  Finder next(String what) => find.byWidgetPredicate(
    (w) => w is IconButton && w.tooltip == 'Next $what',
  );
  Future<void> tapAndWait(WidgetTester tester, Finder f, Finder until) async {
    await tester.tap(f);
    await settle(tester);
    await waitFor(tester, until);
  }

  h.appTest("the day's numbers are the numbers Home shows, in one test", (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    // Home: the big number and the line under it.
    expect(find.text('1,256'), findsOneWidget);
    final sum = RegExp(r'Goal ([\d,]+) \+ exercise ([\d,]+) - food ([\d,]+)');
    final line = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere(sum.hasMatch);
    final m = sum.firstMatch(line)!;
    final goal = m[1], exercise = m[2], food = m[3];
    expect(find.text('86 of 150 g'), findsOneWidget);

    await h.openSummary(tester);
    expect(find.text(food!), findsOneWidget);
    expect(find.text('kcal eaten'), findsOneWidget);
    expect(
      find.text('Budget 2,521 = goal $goal + exercise $exercise. 1,256 left.'),
      findsOneWidget,
    );
    // The same figures, literally.
    expect(food, '1,265');
    expect(goal, '2,138');
    expect(exercise, '383');
    // The shown grams are Home's: 86 of 150 there, 86 g here.
    expect(inRow(Nutrients.protein, '86 g'), findsOneWidget);
    expect(inRow(Nutrients.protein, '57% of 150'), findsOneWidget);
  });

  h.appTest('every tracked nutrient in order, with its amount, percent and '
      'bar', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    final rows = tester
        .widgetList<NutrientRow>(find.byType(NutrientRow))
        .map((r) => r.id)
        .toList();
    expect(rows, [
      for (final n in Nutrients.tracked)
        if (n.id != Nutrients.energy) n.id,
    ]);
    expect(find.text('Nutrients, tap one for its top foods'), findsOneWidget);
    // Fat 48.5 g shows as 49 and 69% (from the unrounded total).
    expect(inRow(Nutrients.fat, '49 g'), findsOneWidget);
    expect(inRow(Nutrients.fat, '69% of 70'), findsOneWidget);
    expect(inRow(Nutrients.fiber, '6 g'), findsOneWidget);
    expect(inRow(Nutrients.fiber, '22% of 28'), findsOneWidget);
    // Iron keeps one decimal below 10; the frame's 42% is a slip, it is 41.
    expect(inRow(Nutrients.iron, '7.5 mg'), findsOneWidget);
    expect(inRow(Nutrients.iron, '41% of 18'), findsOneWidget);
    expect(find.text('42% of 18'), findsNothing);
    expect(inRow(Nutrients.sodium, '1,837 mg'), findsOneWidget);
    expect(inRow(Nutrients.sodium, '80% of 2,300'), findsOneWidget);
    expect(bar(tester, Nutrients.protein).fraction, closeTo(0.57, 0.001));
    expect(bar(tester, Nutrients.protein).hatched, isFalse);
  });

  h.appTest('no goal and not listed are words, with no bar fill', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    // Sugar: eaten, no Daily Value.
    expect(inRow(Nutrients.sugar, '41 g'), findsOneWidget);
    expect(inRow(Nutrients.sugar, 'no goal'), findsOneWidget);
    expect(bar(tester, Nutrients.sugar).fraction, 0);
    // Added sugar: no food has it, but it has a goal.
    expect(inRow(Nutrients.addedSugar, 'not listed'), findsOneWidget);
    expect(inRow(Nutrients.addedSugar, 'goal 50'), findsOneWidget);
    expect(inRow(Nutrients.addedSugar, '0 g'), findsNothing);
    expect(bar(tester, Nutrients.addedSugar).fraction, 0);
    // Trans fat: neither.
    expect(inRow(Nutrients.transFat, 'not listed'), findsOneWidget);
    expect(inRow(Nutrients.transFat, 'no goal'), findsOneWidget);
  });

  h.appTest('over is the word, a hatched full bar and the real percent', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(inRow(Nutrients.cholesterol, 'Over'), findsOneWidget);
    expect(inRow(Nutrients.cholesterol, '679 mg'), findsOneWidget);
    expect(inRow(Nutrients.cholesterol, '226% of 300'), findsOneWidget);
    final b = bar(tester, Nutrients.cholesterol);
    expect(b.hatched, isTrue);
    expect(b.fraction, 1);
    // Not over: no word, no hatching.
    expect(inRow(Nutrients.sodium, 'Over'), findsNothing);
    expect(bar(tester, Nutrients.sodium).hatched, isFalse);
  });

  h.appTest('a goal of 0 g shows the goal and no percent, not "no goal"', (
    tester,
  ) async {
    await h.seedGoals(tester: tester, p: 0, c: 0, f: 0);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Egg', {Nutrients.energy: 100, Nutrients.protein: 12}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(inRow(Nutrients.protein, 'goal 0'), findsOneWidget);
    expect(inRow(Nutrients.protein, 'no goal'), findsNothing);
    expect(bar(tester, Nutrients.protein).fraction, 0);
    expect(bar(tester, Nutrients.protein).hatched, isFalse);
  });

  h.appTest('a row reads as one line to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(
      find.bySemanticsLabel('Protein, 86 grams, 57 percent of 150'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Cholesterol, over, 679 milligrams, 226 percent of 300',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Added sugar, not listed, goal 50'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Sugar, 41 grams, no goal'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '1,265 kcal eaten. Budget 2,521: goal 2,138 plus exercise 383. '
        '1,256 left.',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  h.appTest('over the budget the card says how many kcal over', (tester) async {
    await h.seedGoals(tester: tester, kcal: 1000);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Cake', {Nutrients.energy: 1200}),
    ]);
    await h.openApp(tester, size: tall);
    // Home says 200 kcal over; so does the Summary.
    expect(find.text('kcal over'), findsOneWidget);
    await h.openSummary(tester);
    expect(
      find.text('Budget 1,000 = goal 1,000 + exercise 0. 200 over.'),
      findsOneWidget,
    );
  });

  h.appTest('a day with no exercise shows exercise 0, with an add-back below '
      '100% the part that counts', (tester) async {
    await h.seedGoals(tester: tester, addBack: 50);
    await h.seedRun(tester, 383);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Toast', {Nutrients.energy: 500}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    // 50% of 383 is 191.5, shown 192, the same number Home shows.
    expect(
      find.text('Budget 2,330 = goal 2,138 + exercise 192. 1,830 left.'),
      findsOneWidget,
    );
  });

  h.appTest('before any goals only what was eaten is shown', (tester) async {
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Toast', {Nutrients.energy: 500}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.text('500'), findsOneWidget);
    expect(find.text('kcal eaten'), findsOneWidget);
    expect(find.textContaining('Budget'), findsNothing);
    expect(find.textContaining(' left'), findsNothing);
    // Without goals no nutrient has one either.
    expect(inRow(Nutrients.protein, 'no goal'), findsOneWidget);
  });

  h.appTest('a day with nothing logged says so and lists no nutrients', (
    tester,
  ) async {
    await h.seedGoals(tester: tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.text('Nothing logged on this day.'), findsOneWidget);
    expect(find.byType(NutrientRow), findsNothing);
    expect(
      find.text('Budget 2,138 = goal 2,138 + exercise 0. 2,138 left.'),
      findsOneWidget,
    );
  });

  h.appTest('< and > move one day and stop at today', (tester) async {
    await h.sampleDay(tester);
    await h.seedMeal(tester, '2026-11-11', 1, [
      food('Soup', {Nutrients.energy: 321, Nutrients.protein: 9}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.text('Thu, Nov 12'), findsOneWidget);
    // On today, > does nothing.
    expect(tester.widget<IconButton>(next('day')).onPressed, isNull);
    await tapAndWait(tester, prev('day'), find.text('321'));
    expect(find.text('Wed, Nov 11'), findsOneWidget);
    expect(find.text('1,265'), findsNothing);
    expect(inRow(Nutrients.protein, '9 g'), findsOneWidget);
    expect(tester.widget<IconButton>(next('day')).onPressed, isNotNull);
    await tapAndWait(tester, next('day'), find.text('1,265'));
    expect(find.text('Thu, Nov 12'), findsOneWidget);
    expect(tester.widget<IconButton>(next('day')).onPressed, isNull);
  });

  h.appTest('Day and Week switch, and < and > move a week and stop at this '
      'week', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tapAndWait(
      tester,
      find.widgetWithText(SegmentedButton<bool>, 'Week'),
      find.text('Mon, Nov 9 to Sun, Nov 15'),
    );
    await tester.tap(find.text('Week'));
    await settle(tester);
    expect(find.text('Mon, Nov 9 to Sun, Nov 15'), findsOneWidget);
    expect(tester.widget<IconButton>(next('week')).onPressed, isNull);
    await tapAndWait(
      tester,
      prev('week'),
      find.text('Mon, Nov 2 to Sun, Nov 8'),
    );
    expect(find.text('Nothing logged this week.'), findsOneWidget);
    expect(tester.widget<IconButton>(next('week')).onPressed, isNotNull);
    await tapAndWait(
      tester,
      next('week'),
      find.text('Mon, Nov 9 to Sun, Nov 15'),
    );
    expect(tester.widget<IconButton>(next('week')).onPressed, isNull);
    // Back to Day: today.
    await tester.tap(find.text('Day'));
    await settle(tester);
    await waitFor(tester, find.text('kcal eaten'));
    expect(find.text('Thu, Nov 12'), findsOneWidget);
  });

  h.appTest("Home's budget card opens the Summary on Home's day", (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.seedMeal(tester, '2026-11-11', 1, [
      food('Soup', {Nutrients.energy: 321}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    // Wander off to yesterday and to the other view, then go Home.
    await tapAndWait(tester, prev('day'), find.text('321'));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Today'));
    await settle(tester);
    expect(find.text('kcal left'), findsOneWidget);
    await tester.tap(find.text('kcal left'));
    await settle(tester);
    await waitFor(tester, find.text('1,265'));
    expect(find.text('Thu, Nov 12'), findsOneWidget);
    expect(find.text('1,265'), findsOneWidget);
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 1);
  });

  h.appTest('choosing the Summary tab again shows today, in the Day view', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tapAndWait(tester, prev('day'), find.text('Wed, Nov 11'));
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Summary'));
    await settle(tester);
    await waitFor(tester, find.text('1,265'));
    expect(find.text('Thu, Nov 12'), findsOneWidget);
  });

  h.appTest('left open across midnight, the tab on today moves to the new '
      'today', (tester) async {
    await h.sampleDay(tester);
    await h.seedMeal(tester, '2026-11-13', 2, [
      food('Soup', {Nutrients.energy: 321}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.text('1,265'), findsOneWidget);
    h.now = at('2026-11-13', 0, 30);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
    await waitFor(tester, find.text('321'));
    expect(find.text('Fri, Nov 13'), findsOneWidget);
    expect(find.text('1,265'), findsNothing);
    // The old today is one day back now, and > is off on the new today.
    expect(tester.widget<IconButton>(next('day')).onPressed, isNull);
  });

  h.appTest('a failed read says so in words and shows no zeros', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    h.gate.failReadsOf = 'FROM "meal_entry_nutrients"';
    await h.openSummary(tester, until: find.textContaining('Could not load'));
    expect(
      find.text(
        'Could not load the summary. It will try again when something '
        'changes.',
      ),
      findsOneWidget,
    );
    expect(find.text('kcal eaten'), findsNothing);
    expect(find.byType(NutrientRow), findsNothing);
  });

  h.appTest('tapping a nutrient opens its top foods', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tester.tap(row(Nutrients.protein));
    await settle(tester);
    expect(find.byType(NutrientDetailScreen), findsOneWidget);
  });

  for (final width in [344.0, 673.0]) {
    for (final scale in [1.0, 2.0]) {
      h.appTest('day view: no overflow at ${width.toInt()} dp, text x$scale, '
          'and 48 dp targets', (tester) async {
        await h.sampleDay(tester);
        await h.openApp(tester, size: Size(width, 6000), textScale: scale);
        await h.openSummary(tester);
        expect(tester.takeException(), isNull);
        for (final f in [
          prev('day'),
          next('day'),
          find.widgetWithText(SegmentedButton<bool>, 'Day'),
          row(Nutrients.protein),
          row(Nutrients.addedSugar),
          row(Nutrients.cholesterol),
        ]) {
          final s = tester.getSize(f.first);
          expect(s.height, greaterThanOrEqualTo(48));
          if (f == prev('day') || f == next('day')) {
            expect(s.width, greaterThanOrEqualTo(48));
          }
        }
        // The long names wrap and are never cut.
        expect(find.text('Saturated fat'), findsOneWidget);
        // Week view too.
        await tester.tap(find.text('Week'));
        await settle(tester);
        await waitFor(tester, find.byType(WeekView));
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(WeekView)).width,
          lessThanOrEqualTo(600),
        );
      });
    }
  }
}
