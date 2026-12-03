// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:io';

import 'package:daybook/data/goal_data.dart' show MacroMode;
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/parser/parser.dart';
import 'package:daybook/parser/search_index.dart';
import 'package:daybook/screens/food/food_entry_screen.dart';
import 'package:daybook/screens/food/food_line_tile.dart';
import 'package:daybook/screens/summary/nutrient_detail_screen.dart';
import 'package:daybook/screens/summary/nutrient_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'summary_harness.dart';

// The nutrient detail screen, day form (task 6.2; summary.html frame 2), over
// the sample day.

void main() {
  final h = SummaryHarness();
  h.register();

  // A parser, for the one test that saves in the food screen.
  late Directory tmp;
  late sqlite.Database usda;
  late SqliteUsdaFoods loader;
  late Parser parser;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('daybook_detail');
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

  const tall = Size(400, 2600);

  // Only what the detail screen shows: the Summary tab stays under it.
  Finder d(String text) => find.descendant(
    of: find.byType(NutrientDetailScreen),
    matching: find.text(text),
  );

  Future<void> openNutrient(
    WidgetTester tester,
    int id, {
    Size size = tall,
    double scale = 1,
    bool withParser = false,
  }) async {
    await h.sampleDay(tester);
    await h.openApp(
      tester,
      size: size,
      textScale: scale,
      parser: withParser ? parser : null,
    );
    await h.openSummary(tester);
    await tester.tap(
      find.byWidgetPredicate((w) => w is NutrientRow && w.id == id),
    );
    await settle(tester);
    await waitFor(tester, find.byType(NutrientDetailScreen));
    await waitFor(tester, find.textContaining('Top foods'));
  }

  h.appTest('the header is the day line; rows are by size with what was '
      'logged, the meal and the share, and a 0% row is listed', (tester) async {
    await openNutrient(tester, Nutrients.protein);
    expect(d('Protein'), findsWidgets);
    expect(d('Thu, Nov 12'), findsWidgets);
    expect(d('87 g'), findsOneWidget);
    expect(d('Goal 150 g. 58% of the goal.'), findsOneWidget);
    expect(d('Top foods today'), findsOneWidget);
    // Largest first.
    final names = [
      'Chicken, NS as to part and cooking method, NS as to skin eaten',
      'Egg, whole, cooked, NS as to cooking method',
      'Bread, sour dough, toasted',
      'Apple, raw',
    ];
    final ys = [for (final n in names) tester.getTopLeft(d(n)).dy];
    expect(ys, [...ys]..sort());
    expect(d('200 g, lunch'), findsOneWidget);
    expect(d('2 egg, breakfast'), findsOneWidget);
    expect(d('2 slice, breakfast'), findsOneWidget);
    expect(d('1, lunch'), findsOneWidget);
    // Shares add to 100: 76 + 14 + 10 + 0.
    for (final s in ['76%', '14%', '10%', '0%']) {
      expect(d(s), findsOneWidget);
    }
    expect(d('66 g'), findsOneWidget);
    expect(d('0 g'), findsOneWidget);
  });

  h.appTest('an over nutrient says so in its header', (tester) async {
    await openNutrient(tester, Nutrients.cholesterol);
    expect(d('679 mg'), findsOneWidget);
    expect(d('Goal 300 mg. 226% of the goal, over.'), findsOneWidget);
  });

  h.appTest('a nutrient that is not listed says so and lists nothing', (
    tester,
  ) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is NutrientRow && w.id == Nutrients.addedSugar,
      ),
    );
    await settle(tester);
    await waitFor(
      tester,
      d("None of this day's foods has a value for it, so there is no total."),
    );
    expect(d('not listed'), findsOneWidget);
    expect(find.textContaining('Top foods'), findsNothing);
    expect(d('Apple, raw'), findsNothing);
  });

  h.appTest('tapping a food opens its meal in Food entry', (tester) async {
    await openNutrient(tester, Nutrients.protein);
    await tester.tap(d('Apple, raw'));
    await settle(tester);
    await waitFor(tester, find.byType(FoodEntryScreen));
    expect(find.text('Editing Lunch'), findsOneWidget);
    // Its entries are there as lines.
    expect(find.text('Apple, raw'), findsWidgets);
    // Close it: the detail is still under it.
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(NutrientDetailScreen), findsOneWidget);
  });

  // Item 1 of the review: a meal opened from here gets the same messages Home
  // shows, on this screen.
  Future<void> openLunchFromDetail(
    WidgetTester tester, {
    bool withParser = false,
  }) async {
    await openNutrient(tester, Nutrients.protein, withParser: withParser);
    await tester.tap(d('Apple, raw'));
    await settle(tester);
    await waitFor(tester, find.byType(FoodEntryScreen));
    await waitFor(tester, find.byType(FoodLineTile));
  }

  Future<void> deleteLunch(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete meal'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  h.appTest('a meal deleted from the detail offers Undo, which puts back the '
      'meal and its row, once', (tester) async {
    await openLunchFromDetail(tester);
    await deleteLunch(tester);
    expect(find.byType(FoodEntryScreen), findsNothing);
    expect(d('Lunch deleted, 776 kcal'), findsOneWidget);
    expect(d('Apple, raw'), findsNothing);
    expect(d('21 g'), findsOneWidget);
    await tester.tap(d('Undo'));
    await settle(tester);
    await waitFor(tester, d('Apple, raw'));
    expect(d('Apple, raw'), findsOneWidget);
    expect(d('87 g'), findsOneWidget);
    // One Undo: the held rows are dropped with the message.
    expect(d('Undo'), findsNothing);
    expect(find.textContaining('deleted'), findsNothing);
    final meals = await tester.runAsync(() => h.db.select(h.db.meals).get());
    expect(meals, hasLength(2));
  });

  h.appTest('the Undo of a deleted meal is gone after ten seconds', (
    tester,
  ) async {
    await openLunchFromDetail(tester);
    await deleteLunch(tester);
    expect(d('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    expect(d('Undo'), findsNothing);
    expect(find.textContaining('deleted'), findsNothing);
    final meals = await tester.runAsync(() => h.db.select(h.db.meals).get());
    expect(meals, hasLength(1));
  });

  // Back at once: the message and its Undo follow the user to the Summary tab.
  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
  }

  h.appTest('going back at once hands the Undo of a deleted meal to the '
      'Summary tab', (tester) async {
    await openLunchFromDetail(tester);
    await deleteLunch(tester);
    await goBack(tester);
    expect(find.byType(NutrientDetailScreen), findsNothing);
    expect(find.text('Lunch deleted, 776 kcal'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    // The day is without the lunch, and Undo brings it back.
    await tester.tap(find.text('Undo'));
    await settle(tester);
    await waitFor(tester, find.text('1,266'));
    expect(find.text('1,266'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    final meals = await tester.runAsync(() => h.db.select(h.db.meals).get());
    expect(meals, hasLength(2));
  });

  h.appTest('the message handed to the tab goes after ten seconds there', (
    tester,
  ) async {
    await openLunchFromDetail(tester);
    await deleteLunch(tester);
    await goBack(tester);
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Undo'), findsNothing);
    expect(find.textContaining('deleted'), findsNothing);
    final meals = await tester.runAsync(() => h.db.select(h.db.meals).get());
    expect(meals, hasLength(1));
  });

  h.appTest('a saved message handed to the tab has no Undo', (tester) async {
    await openLunchFromDetail(tester, withParser: true);
    await tester.tap(
      find.widgetWithText(
        FoodLineTile,
        'Chicken, NS as to part and cooking method, NS as to skin eaten',
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Remove from meal'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await waitFor(tester, d('Lunch saved, 200 kcal'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await goBack(tester);
    expect(find.byType(NutrientDetailScreen), findsNothing);
    expect(find.text('Lunch saved, 200 kcal'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });

  Future<void> chooseTab(WidgetTester tester, String name) async {
    await tester.tap(find.widgetWithText(NavigationDestination, name));
    await settle(tester);
  }

  // B1: the message handed to the tab must not read the closed detail screen,
  // so a redraw of the tab after the screen is gone must not throw.
  h.appTest('a deleted-meal message handed to the tab survives leaving the tab '
      'and coming back, and its Undo works', (tester) async {
    await openLunchFromDetail(tester);
    await deleteLunch(tester);
    await goBack(tester);
    expect(find.text('Lunch deleted, 776 kcal'), findsOneWidget);
    await chooseTab(tester, 'Today');
    await chooseTab(tester, 'Summary');
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Lunch deleted, 776 kcal'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    await waitFor(tester, find.text('1,266'));
    final meals = await tester.runAsync(() => h.db.select(h.db.meals).get());
    expect(meals, hasLength(2));
  });

  h.appTest('a saved message handed to the tab survives leaving the tab and '
      'coming back', (tester) async {
    await openLunchFromDetail(tester, withParser: true);
    await tester.tap(
      find.widgetWithText(
        FoodLineTile,
        'Chicken, NS as to part and cooking method, NS as to skin eaten',
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Remove from meal'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await waitFor(tester, d('Lunch saved, 200 kcal'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await goBack(tester);
    await chooseTab(tester, 'Today');
    await chooseTab(tester, 'Summary');
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Lunch saved, 200 kcal'), findsOneWidget);
  });

  h.appTest('a meal edited and saved from the detail shows the message and the '
      'numbers change', (tester) async {
    await openLunchFromDetail(tester, withParser: true);
    await tester.tap(
      find.widgetWithText(
        FoodLineTile,
        'Chicken, NS as to part and cooking method, NS as to skin eaten',
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Remove from meal'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await waitFor(tester, d('Lunch saved, 200 kcal'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FoodEntryScreen), findsNothing);
    expect(d('Lunch saved, 200 kcal'), findsOneWidget);
    // An edit has no Undo.
    expect(d('Undo'), findsNothing);
    // 12.4 + 8.4 = 20.8 g of 150.
    await waitFor(tester, d('21 g'));
    expect(d('Goal 150 g. 14% of the goal.'), findsOneWidget);
    expect(d('87 g'), findsNothing);
  });

  h.appTest('closing an edit with typed text offers Undo, which reopens it', (
    tester,
  ) async {
    await openLunchFromDetail(tester);
    await tester.enterText(find.byType(TextField), '1 banana');
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(d('Changes to Lunch not saved'), findsOneWidget);
    await tester.tap(d('Undo'));
    await settle(tester);
    await waitFor(tester, find.byType(FoodEntryScreen));
    expect(find.text('Editing Lunch'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '1 banana',
    );
  });

  // B2: the Undo of "not saved" reopens the food screen from the detail
  // screen, so it is not handed to the tab; the message is.
  h.appTest('a not-saved message handed to the tab has no Undo', (tester) async {
    await openLunchFromDetail(tester);
    await tester.enterText(find.byType(TextField), '1 banana');
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    // On the detail screen itself the Undo is there.
    expect(d('Changes to Lunch not saved'), findsOneWidget);
    expect(d('Undo'), findsOneWidget);
    await goBack(tester);
    expect(find.byType(NutrientDetailScreen), findsNothing);
    expect(find.text('Changes to Lunch not saved'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });

  // B3: the system Back (the phone's gesture or button) hands the message over
  // the same way as the arrow in the app bar.
  h.appTest("the system Back hands a deleted meal's Undo to the tab", (
    tester,
  ) async {
    await openLunchFromDetail(tester);
    await deleteLunch(tester);
    expect(d('Undo'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(NutrientDetailScreen), findsNothing);
    expect(find.text('Lunch deleted, 776 kcal'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    await waitFor(tester, find.text('1,266'));
    final meals = await tester.runAsync(() => h.db.select(h.db.meals).get());
    expect(meals, hasLength(2));
  });

  h.appTest('every food row has a bar of its share', (tester) async {
    await openNutrient(tester, Nutrients.protein);
    final bars = [
      for (final c in tester.widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(NutrientDetailScreen),
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is NutrientBarPainter,
          ),
        ),
      ))
        (c.painter! as NutrientBarPainter).fraction,
    ];
    expect(bars, [0.76, 0.14, 0.10, 0.0]);
  });

  h.appTest('a goal keeps its decimals here too', (tester) async {
    await h.seedGoals(
      tester: tester,
      overrides: {Nutrients.iron: 1.25},
    );
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Plate', {Nutrients.energy: 100, Nutrients.iron: 1}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tester.tap(
      find.byWidgetPredicate((w) => w is NutrientRow && w.id == Nutrients.iron),
    );
    await settle(tester);
    await waitFor(tester, find.textContaining('Top foods'));
    expect(d('Goal 1.25 mg. 80% of the goal.'), findsOneWidget);
  });

  h.appTest('a macro goal set as a percentage shows whole grams in the header', (
    tester,
  ) async {
    await h.seedGoals(tester: tester, mode: MacroMode.percent, p: 30, c: 40, f: 30);
    await h.seedMeal(tester, '2026-11-12', 1, [
      food('Plate', {Nutrients.energy: 100, Nutrients.protein: 100}),
    ]);
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is NutrientRow && w.id == Nutrients.protein,
      ),
    );
    await settle(tester);
    await waitFor(tester, find.textContaining('Top foods'));
    expect(d('Goal 160 g. 62% of the goal.'), findsOneWidget);
  });

  h.appTest('Top foods today does not stay today after midnight', (
    tester,
  ) async {
    await openNutrient(tester, Nutrients.protein);
    expect(d('Top foods today'), findsOneWidget);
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
    expect(d('Top foods today'), findsNothing);
    expect(d('Top foods on Thu, Nov 12'), findsOneWidget);
  });

  h.appTest('a meal name is lowercased only when it is one plain word or '
      'lowercase after its first letter', (tester) async {
    await h.sampleDay(tester);
    await tester.runAsync(() => h.db.renameMealSlot(2, 'BBQ'));
    await tester.runAsync(() => h.db.renameMealSlot(1, 'Late Snack'));
    await h.openApp(tester, size: tall);
    await h.openSummary(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is NutrientRow && w.id == Nutrients.protein,
      ),
    );
    await settle(tester);
    await waitFor(tester, find.textContaining('Top foods'));
    expect(d('200 g, BBQ'), findsOneWidget);
    expect(d('2 egg, Late Snack'), findsOneWidget);
  });

  h.appTest('a food row reads as one line and opens the meal', (tester) async {
    final semantics = tester.ensureSemantics();
    await openNutrient(tester, Nutrients.protein);
    expect(
      find.bySemanticsLabel(
        'Egg, whole, cooked, NS as to cooking method, 12 grams, '
        '2 egg, breakfast, 14 percent. Opens the meal.',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  for (final width in [344.0, 673.0]) {
    h.appTest('no overflow at ${width.toInt()} dp and text x2, rows 48 dp', (
      tester,
    ) async {
      await openNutrient(
        tester,
        Nutrients.protein,
        size: Size(width, 3000),
        scale: 2,
      );
      expect(tester.takeException(), isNull);
      final r = d('Apple, raw');
      expect(
        tester
            .getSize(find.ancestor(of: r, matching: find.byType(InkWell)).first)
            .height,
        greaterThanOrEqualTo(48),
      );
    });
  }
}
