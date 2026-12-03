// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// The sample day, end to end (plan row 6.3; home.html frame 2 and summary.html
// frame 1). The whole app runs on an in-memory database with the real parser
// and the real bundled USDA data (assets/food/usda.sqlite.gz, loaded the way
// test/speed/food_speed_test.dart loads it). Nothing about the day is seeded
// except what the brief gives as setup: the goals (2,138 kcal, 150 g protein,
// 227 g carbs, 70 g fat), the body weight of 181.8 lb behind the 383 kcal run,
// and one earlier Running session so the cardio screen opens with Running
// picked. Breakfast, lunch and the run are entered through the screens.
//
// Breakfast is the brief's meal, word for word. The brief has no lunch, so the
// lunch is this test's reading of the frame's "Chicken, rice, 2% milk, apple"
// (776 kcal, 66 g protein, 86 g carbs): the four items typed below.

import 'dart:io';

import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/met_table.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/weight_data.dart';
import 'package:daybook/parser/parser.dart';
import 'package:daybook/parser/search_index.dart';
import 'package:daybook/screens/cardio/cardio_screen.dart';
import 'package:daybook/screens/summary/nutrient_row.dart';
import 'package:daybook/strings.dart';
import 'package:daybook/util/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../../integration_test/flows/food_flow.dart';
import '../screens/summary_harness.dart';
import '../speed/tap_counter.dart';

const lunchText = 'chicken 200g, rice 1 cup, 2% milk, apple';

void main() {
  final h = SummaryHarness()..register();
  late Directory tmp;
  late sqlite.Database usda;
  late SqliteUsdaFoods loader;
  late Parser parser;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('daybook_sample_day');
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

  Finder row(int id) =>
      find.byWidgetPredicate((w) => w is NutrientRow && w.id == id);
  Finder inRow(int id, String text) =>
      find.descendant(of: row(id), matching: find.text(text));

  Finder field(String label) => find.widgetWithText(TextField, label);

  /// Home's "Goal G + exercise E - food F" line, as its three numbers.
  List<String> homeBudgetLine(WidgetTester tester) {
    final sum = RegExp(r'Goal ([\d,]+) \+ exercise ([\d,]+) - food ([\d,]+)');
    final line = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere(sum.hasMatch, orElse: () => '');
    expect(line, isNotEmpty, reason: 'Home shows the Goal + exercise - food line');
    final m = sum.firstMatch(line)!;
    return [m[1]!, m[2]!, m[3]!];
  }

  h.appTest('the sample day: breakfast and lunch typed, a 30 minute run '
      'logged, and Home and Summary show the same 1,266 of 2,521, 1,255 left', (
    tester,
  ) async {
    // Setup the brief gives: goals, a weigh-in, and an earlier Running.
    await h.seedGoals(tester: tester);
    await tester.runAsync(() async {
      await h.db.saveWeight(181.8, UnitSystem.imperial, at('2026-11-12', 7, 2));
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
    h.now = at('2026-11-12', 7, 2); // Breakfast by the clock
    await h.openApp(tester, size: const Size(400, 2600), parser: parser);

    // Breakfast, typed as the brief words it: 2 counted taps.
    final taps = TapCounter(tester);
    final breakfast = await logTypedMeal(
      tester,
      taps,
      sampleMeal,
      lines: 5,
      kcal: 490,
    );
    taps.expectCount(2, flow: '+ Food, type, Save');
    expect(breakfast.slotName, 'Breakfast');

    // The run: Home, Cardio, 30 min, 3.1 mi, Save.
    h.now = at('2026-11-12', 12, 0);
    await tester.tap(find.widgetWithText(FilledButton, S.addCardio));
    await settle(tester);
    await waitFor(tester, find.widgetWithText(ActionChip, S.cardioOther));
    await tester.enterText(field(S.cardioDuration), '30');
    await tester.tap(field(S.cardioDistance));
    await tester.pump();
    await tester.enterText(field(S.cardioDistance), '3.1');
    await settle(tester);
    expect(find.text('383 kcal estimate'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, S.save));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CardioScreen), findsNothing);

    // Lunch, 776 kcal: 12:30 pm is Lunch by the clock.
    h.now = at('2026-11-12', 12, 30);
    final lunch = await logTypedMeal(
      tester,
      TapCounter(tester),
      lunchText,
      lines: 4,
      kcal: 776,
    );
    expect(lunch.slotName, 'Lunch');

    // The frame's clock, 3:10 pm. Home first.
    h.now = at('2026-11-12', 15, 10);
    await waitFor(tester, find.text('1,255'));
    await settle(tester);
    expect(find.text('1,255'), findsOneWidget, reason: 'Home: kcal left');
    expect(homeBudgetLine(tester), ['2,138', '383', '1,266']);
    // Frame: Protein 86 of 150 g, Carbs 120 of 227 g, Fat 49 of 70 g.
    expect(find.text('86 of 150 g'), findsOneWidget);
    expect(find.text('120 of 227 g'), findsOneWidget);
    expect(find.text('49 of 70 g'), findsOneWidget);
    // Frame: Breakfast 490 kcal, Lunch 776 kcal, Running 383 kcal, weight.
    expect(find.text('490 kcal'), findsWidgets);
    expect(find.text('776 kcal'), findsWidgets);
    expect(find.text('383 kcal'), findsWidgets);
    expect(find.text('181.8 lb'), findsWidgets);
    expect(find.text('Nothing yet. Tap to add.'), findsNWidgets(2));

    // The Summary tab, same day, same numbers.
    await h.openSummary(tester);
    expect(find.text('1,266'), findsOneWidget, reason: 'Summary: eaten');
    expect(find.text('kcal eaten'), findsOneWidget);
    expect(
      find.text('Budget 2,521 = goal 2,138 + exercise 383. 1,255 left.'),
      findsOneWidget,
    );

    // Macros and nutrients, summary.html frame 1. Iron is 41% (decision
    // 122), not the frame's 42%.
    expect(inRow(Nutrients.protein, '86 g'), findsOneWidget);
    expect(inRow(Nutrients.protein, '58% of 150'), findsOneWidget);
    expect(inRow(Nutrients.carbs, '120 g'), findsOneWidget);
    expect(inRow(Nutrients.carbs, '53% of 227'), findsOneWidget);
    expect(inRow(Nutrients.fat, '49 g'), findsOneWidget);
    expect(inRow(Nutrients.fat, '69% of 70'), findsOneWidget);
    expect(inRow(Nutrients.fiber, '6 g'), findsOneWidget);
    expect(inRow(Nutrients.fiber, '22% of 28'), findsOneWidget);
    expect(inRow(Nutrients.sugar, '41 g'), findsOneWidget);
    expect(inRow(Nutrients.sugar, 'no goal'), findsOneWidget);
    expect(inRow(Nutrients.addedSugar, 'not listed'), findsOneWidget);
    expect(inRow(Nutrients.addedSugar, 'goal 50 g'), findsOneWidget);
    expect(inRow(Nutrients.saturatedFat, '19 g'), findsOneWidget);
    expect(inRow(Nutrients.saturatedFat, '93% of 20'), findsOneWidget);
    expect(inRow(Nutrients.transFat, 'not listed'), findsOneWidget);
    expect(inRow(Nutrients.transFat, 'no goal'), findsOneWidget);
    expect(inRow(Nutrients.cholesterol, 'Over'), findsOneWidget);
    expect(inRow(Nutrients.cholesterol, '679 mg'), findsOneWidget);
    expect(inRow(Nutrients.cholesterol, '226% of 300'), findsOneWidget);
    expect(inRow(Nutrients.sodium, '1,837 mg'), findsOneWidget);
    expect(inRow(Nutrients.sodium, '80% of 2,300'), findsOneWidget);
    expect(inRow(Nutrients.potassium, '1,627 mg'), findsOneWidget);
    expect(inRow(Nutrients.potassium, '35% of 4,700'), findsOneWidget);
    expect(inRow(Nutrients.calcium, '481 mg'), findsOneWidget);
    expect(inRow(Nutrients.calcium, '37% of 1,300'), findsOneWidget);
    expect(inRow(Nutrients.iron, '7.5 mg'), findsOneWidget);
    expect(inRow(Nutrients.iron, '41% of 18'), findsOneWidget);
    expect(find.text('42% of 18'), findsNothing);
  });
}
