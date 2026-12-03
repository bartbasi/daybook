// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/nutrients.dart';
import 'package:daybook/screens/food/food_entry_screen.dart';
import 'package:daybook/screens/summary/nutrient_detail_screen.dart';
import 'package:daybook/screens/summary/nutrient_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'summary_harness.dart';

// The nutrient detail screen, day form (task 6.2; summary.html frame 2), over
// the sample day.

void main() {
  final h = SummaryHarness();
  h.register();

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
  }) async {
    await h.sampleDay(tester);
    await h.openApp(tester, size: size, textScale: scale);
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
    expect(d('86 g'), findsOneWidget);
    expect(d('Goal 150 g. 57% of the goal.'), findsOneWidget);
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
    // Shares add to 100: 77 + 14 + 9 + 0.
    for (final s in ['77%', '14%', '9%', '0%']) {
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
