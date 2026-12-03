// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:daybook/data/goal_data.dart' show MacroMode;
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/screens/summary/nutrient_detail_screen.dart';
import 'package:daybook/screens/summary/nutrient_row.dart';
import 'package:daybook/screens/summary/summary_tab.dart';
import 'package:daybook/screens/summary/week_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'summary_harness.dart';

// The Summary tab, day view (task 6.2; summary.html frame 1) over the sample
// day: breakfast and lunch, goals 2,138 and a 383.44 kcal run. The foods are
// fractional: 1,265.8 eaten shows 1,266 (rounding each food first would give
// 1,265), so 1,255 left.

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
    expect(find.text('1,255'), findsOneWidget);
    final sum = RegExp(r'Goal ([\d,]+) \+ exercise ([\d,]+) - food ([\d,]+)');
    final line = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere(sum.hasMatch);
    final m = sum.firstMatch(line)!;
    final goal = m[1], exercise = m[2], food = m[3];
    expect(find.text('87 of 150 g'), findsOneWidget);

    await h.openSummary(tester);
    expect(find.text(food!), findsOneWidget);
    expect(find.text('kcal eaten'), findsOneWidget);
    expect(
      find.text('Budget 2,521 = goal $goal + exercise $exercise. 1,255 left.'),
      findsOneWidget,
    );
    // The same figures, literally.
    expect(food, '1,266');
    expect(goal, '2,138');
    expect(exercise, '383');
    // The shown grams are Home's: 87 of 150 there, 87 g here.
    expect(inRow(Nutrients.protein, '87 g'), findsOneWidget);
    expect(inRow(Nutrients.protein, '58% of 150'), findsOneWidget);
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
    expect(bar(tester, Nutrients.protein).fraction, closeTo(0.58, 0.001));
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
    expect(inRow(Nutrients.addedSugar, 'goal 50 g'), findsOneWidget);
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
    expect(inRow(Nutrients.protein, 'goal 0 g'), findsOneWidget);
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
      find.bySemanticsLabel('Protein, 87 grams, 58 percent of 150 grams'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Cholesterol, over, 679 milligrams, 226 percent of 300 milligrams',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Added sugar, not listed, goal 50 grams'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Sugar, 41 grams, no goal'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '1,266 kcal eaten. Budget 2,521: goal 2,138 plus exercise 383. '
        '1,255 left.',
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
    expect(find.text('1,266'), findsNothing);
    expect(inRow(Nutrients.protein, '9 g'), findsOneWidget);
    expect(tester.widget<IconButton>(next('day')).onPressed, isNotNull);
    await tapAndWait(tester, next('day'), find.text('1,266'));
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
    await waitFor(tester, find.text('1,266'));
    expect(find.text('Thu, Nov 12'), findsOneWidget);
    expect(find.text('1,266'), findsOneWidget);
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
    await waitFor(tester, find.text('1,266'));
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
    expect(find.text('1,266'), findsOneWidget);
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
    expect(find.text('1,266'), findsNothing);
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

  Future<void> resumeApp(WidgetTester tester) async {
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
  }

  Future<void> chooseTab(WidgetTester tester, String name) async {
    await tester.tap(find.widgetWithText(NavigationDestination, name));
    await settle(tester);
  }

  // Item 2 and 8: the reset happens when the tab is left.

  h.appTest('leaving the tab on Week brings back the Day view on today', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tapAndWait(tester, prev('day'), find.text('Wed, Nov 11'));
    await tapAndWait(tester, find.text('Week'), find.byType(WeekView));
    await chooseTab(tester, 'Weight');
    await chooseTab(tester, 'Summary');
    await waitFor(tester, find.text('1,266'));
    expect(find.byType(WeekView), findsNothing);
    expect(find.text('Thu, Nov 12'), findsOneWidget);
    expect(find.text('1,266'), findsOneWidget);
  });

  h.appTest('a hidden tab that was left on Week does not keep reading the '
      'week', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tapAndWait(tester, find.text('Week'), find.byType(WeekView));
    await chooseTab(tester, 'Weight');
    final before = h.gate.log.length;
    // One more run on today changes a table the week reads.
    await h.seedRun(tester, 100);
    await settle(tester);
    await settle(tester);
    // Home and today's day read again; nothing reads another day. A week read
    // is for the seven days of the week, so a day before today would show.
    final reads = h.gate.logArgs.sublist(before);
    expect(reads, isNotEmpty);
    final dates = {
      for (final args in reads)
        for (final a in args)
          if (a is String && RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(a)) a,
    };
    expect(dates, {'2026-11-12'});
  });

  // Item 3: the clamp, and > off for any day on or after today.

  h.appTest('on a Monday, < to Sunday and > in the Week view never goes past '
      'today', (tester) async {
    h.now = at('2026-11-09', 9, 0);
    await h.seedGoals(tester: tester);
    await h.seedMeal(tester, '2026-11-09', 1, [
      food('Toast', {Nutrients.energy: 321}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.text('Mon, Nov 9'), findsOneWidget);
    await tapAndWait(tester, prev('day'), find.text('Sun, Nov 8'));
    await tapAndWait(tester, find.text('Week'), find.byType(WeekView));
    expect(find.text('Mon, Nov 2 to Sun, Nov 8'), findsOneWidget);
    await tapAndWait(
      tester,
      next('week'),
      find.text('Mon, Nov 9 to Sun, Nov 15'),
    );
    expect(tester.widget<IconButton>(next('week')).onPressed, isNull);
    // Back to Day: today, not a day that has not come.
    await tapAndWait(tester, find.text('Day'), find.text('321'));
    expect(find.text('Mon, Nov 9'), findsOneWidget);
    expect(find.text('Mon, Nov 16'), findsNothing);
    expect(find.text('Sun, Nov 15'), findsNothing);
    expect(tester.widget<IconButton>(next('day')).onPressed, isNull);
  });

  // Item 7: the switch has its own row, so the title never breaks.

  h.appTest('the title is on one line at 344 dp and text x2', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: const Size(344, 800), textScale: 2);
    await h.openSummary(tester);
    final title = find.descendant(
      of: find.byType(SummaryTab),
      matching: find.text('Summary'),
    );
    final paragraph = tester.renderObject<RenderParagraph>(title);
    // One box for the whole word: it is on one line.
    expect(
      paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 7),
      ),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });

  // Item 5: the same fractional day on Home and on the Summary.

  h.appTest('the calories card has a bar of eaten against the budget', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    final b = tester.widget<CustomPaint>(find.byKey(caloriesBar));
    final p = b.painter! as NutrientBarPainter;
    // 1,266 of 2,521.
    expect(p.fraction, closeTo(1266 / 2521, 0.001));
    expect(p.hatched, isFalse);
  });

  h.appTest('over the budget the calories bar is full and hatched', (
    tester,
  ) async {
    await h.seedGoals(tester: tester, kcal: 1000);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Cake', {Nutrients.energy: 1200}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    final p =
        tester.widget<CustomPaint>(find.byKey(caloriesBar)).painter!
            as NutrientBarPainter;
    expect(p.fraction, 1);
    expect(p.hatched, isTrue);
  });

  h.appTest('before any goals there is no calories bar', (tester) async {
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Toast', {Nutrients.energy: 500}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.byKey(caloriesBar), findsNothing);
  });

  // Item 6: the line that explains "not listed".

  h.appTest('the note about "not listed" is under the list only when a row '
      'says it', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(
      find.text(
        '"not listed": none of today\'s foods has a value for it in the '
        'data, so no total is shown rather than a wrong 0.',
      ),
      findsOneWidget,
    );
  });

  h.appTest('with every nutrient listed there is no note', (tester) async {
    await h.seedGoals(tester: tester);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Everything', {for (final n in Nutrients.tracked) n.id: 1.0}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(find.text('not listed'), findsNothing);
    expect(find.textContaining('"not listed"'), findsNothing);
  });

  h.appTest('on another day the note says this day', (tester) async {
    await h.sampleDay(tester, date: '2026-11-11');
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tapAndWait(tester, prev('day'), find.text('Wed, Nov 11'));
    await waitFor(tester, find.textContaining('"not listed"'));
    expect(find.textContaining("this day's foods"), findsOneWidget);
  });

  // Item 13: goals read the same everywhere, with the precision of the Goals
  // screens.

  h.appTest('goals keep their decimals and a goal of 0 shows its unit', (
    tester,
  ) async {
    await h.seedGoals(
      tester: tester,
      overrides: {
        Nutrients.fiber: 28.5,
        Nutrients.iron: 1.25,
        Nutrients.addedSugar: 0,
      },
    );
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Plate', {
        Nutrients.energy: 100,
        Nutrients.fiber: 5,
        Nutrients.iron: 1,
      }),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(inRow(Nutrients.fiber, '18% of 28.5'), findsOneWidget);
    expect(inRow(Nutrients.iron, '80% of 1.25'), findsOneWidget);
    expect(inRow(Nutrients.addedSugar, 'goal 0 g'), findsOneWidget);
  });

  h.appTest("macro goals set as percentages show whole grams, as Home's meters "
      'do', (tester) async {
    // 30% of 2,138 kcal is 160.35 g of protein, 40% is 213.8 g of carbs.
    await h.seedGoals(tester: tester, mode: MacroMode.percent, p: 30, c: 40, f: 30);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Plate', {
        Nutrients.energy: 100,
        Nutrients.protein: 100,
        Nutrients.carbs: 50,
      }),
    ]);
    await h.openApp(tester, size: tall);
    expect(find.text('100 of 160 g'), findsOneWidget);
    expect(find.text('50 of 214 g'), findsOneWidget);
    await h.openSummary(tester);
    expect(inRow(Nutrients.protein, '62% of 160'), findsOneWidget);
    expect(inRow(Nutrients.carbs, '23% of 214'), findsOneWidget);
    expect(find.textContaining('160.35'), findsNothing);
  });

  // M3: a shell redraw does not make the streams again.

  h.appTest('a shell redraw does not read the day again', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    final before = h.gate.log.length;
    await resumeApp(tester);
    await resumeApp(tester);
    // The app's own settings are read when it comes back; the day is not.
    expect(
      h.gate.log.sublist(before).where((q) => !q.contains('FROM "settings"')),
      isEmpty,
    );
  });

  // M2: while a new day is read, nothing of the old day is under its header.

  h.appTest('while the new day is read, the old day is not shown under its '
      'header', (tester) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    h.gate.hold = Completer<void>();
    await tester.tap(prev('day'));
    await settle(tester);
    expect(find.text('Wed, Nov 11'), findsOneWidget);
    expect(find.byType(NutrientRow), findsNothing);
    expect(find.text('kcal eaten'), findsNothing);
    expect(find.text('1,266'), findsNothing);
    h.gate.hold!.complete();
    await settle(tester);
    await waitFor(tester, find.text('Nothing logged on this day.'));
  });

  // M5: 100.4% shows "100%" and is not over.

  h.appTest('100.4% of a goal shows 100% and is not over', (tester) async {
    await h.seedGoals(tester: tester, p: 100);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Plate', {Nutrients.energy: 100, Nutrients.protein: 100.4}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    expect(inRow(Nutrients.protein, '100% of 100'), findsOneWidget);
    expect(inRow(Nutrients.protein, 'Over'), findsNothing);
    expect(bar(tester, Nutrients.protein).hatched, isFalse);
  });


  for (final width in [344.0, 673.0]) {
    for (final scale in [1.0, 2.0]) {
      h.appTest('day view: no overflow at ${width.toInt()} dp, text x$scale, '
          'and 48 dp targets', (tester) async {
        await h.sampleDay(tester);
        await h.openApp(tester, size: Size(width, 6000), textScale: scale);
        await h.openSummary(tester);
        expect(tester.takeException(), isNull);
        // The arrows are 48 dp both ways; the rest at least 48 dp high.
        for (final f in [prev('day'), next('day')]) {
          final size = tester.getSize(f.first);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        for (final f in [
          find.widgetWithText(SegmentedButton<bool>, 'Day'),
          row(Nutrients.protein),
          row(Nutrients.addedSugar),
          row(Nutrients.cholesterol),
        ]) {
          expect(tester.getSize(f.first).height, greaterThanOrEqualTo(48));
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
