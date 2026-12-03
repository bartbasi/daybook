// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/screens/more/meal_slots_screen.dart';
import 'package:daybook/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'settings_harness.dart';

// Task 8.2: the meal slots screen (settings.html frame 3). Every slot and rule
// action with its refusals, in plain words beside the field.

MealLineInput _line(String name) => MealLineInput(
  foodRef: 'usda:1',
  foodName: name,
  quantity: 1,
  unitLabel: '',
  baseQuantity: 100,
  baseUnit: 'g',
  nutrients: {Nutrients.energy: 100, Nutrients.protein: 5},
);

void main() {
  final h = SettingsHarness()..register();

  Future<void> openSlots(WidgetTester tester) async {
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.tap(find.text('Meal slots').first);
    await settle(tester);
    await waitFor(tester, find.text(S.mealSlotsHeading));
  }

  Future<List<String>> order(WidgetTester tester) async => [
    for (final u in await h.real(tester, () => h.db.mealSlotsWithUse()))
      u.slot.name,
  ];

  /// The "Rename" button on the row of [name] (the defaults, in order).
  Finder renameOf(String name) => find
      .widgetWithText(TextButton, 'Rename')
      .at(['Breakfast', 'Lunch', 'Dinner', 'Snack'].indexOf(name));

  Future<void> enterName(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
  }

  /// Opens the menu of the slot [name] and taps [item].
  Future<void> menu(WidgetTester tester, String name, String item) async {
    await tester.tap(find.byTooltip(S.mealSlotMenuSpoken(name)));
    await settle(tester);
    await tester.tap(find.text(item).last);
    await settle(tester);
  }

  /// In the time picker: switch to typing and enter [hour] and [minute].
  Future<void> typeTime(WidgetTester tester, int hour, int minute) async {
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '$hour');
    await tester.enterText(fields.at(1), minute.toString().padLeft(2, '0'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await settle(tester);
  }

  h.appTest('the slots show in order with how often each is used', (
    tester,
  ) async {
    await h.real(tester, () async {
      for (var i = 0; i < 2; i++) {
        await h.db.saveMeal(
          now: at('2026-11-10', 8, i),
          localDate: '2026-11-10',
          slotId: 1,
          lines: [_line('Oats')],
        );
      }
    });
    await openSlots(tester);
    for (final n in ['Breakfast', 'Lunch', 'Dinner', 'Snack']) {
      expect(find.text(n), findsWidgets, reason: n);
    }
    expect(find.text('Used 2 times'), findsOneWidget);
    expect(find.text('Used 0 times'), findsNWidgets(3));
  });

  h.appTest('Rename shows the new name from the row read back', (tester) async {
    await openSlots(tester);
    await tester.tap(renameOf('Lunch'));
    await settle(tester);
    await enterName(tester, '  Brunch ');
    expect(find.text('Brunch'), findsWidgets);
    expect(find.text('Renamed to Brunch.'), findsOneWidget);
    expect(await order(tester), ['Breakfast', 'Brunch', 'Dinner', 'Snack']);
  });

  h.appTest('Rename refuses a blank name and a name that is taken, beside '
      'the field', (tester) async {
    await openSlots(tester);
    await tester.tap(renameOf('Lunch'));
    await settle(tester);
    await enterName(tester, '   ');
    expect(find.text('Type a name for the slot.'), findsOneWidget);
    // The sheet stays, so the user can fix it.
    expect(find.byType(TextField), findsOneWidget);
    await enterName(tester, 'dinner');
    expect(find.text('Another slot already has that name.'), findsOneWidget);
    expect(await order(tester), ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
  });

  h.appTest('+ Add slot adds one at the end, with the same refusals', (
    tester,
  ) async {
    await openSlots(tester);
    await tester.tap(find.text('+ Add slot'));
    await settle(tester);
    await enterName(tester, '');
    expect(find.text('Type a name for the slot.'), findsOneWidget);
    await enterName(tester, 'Snack');
    expect(find.text('Another slot already has that name.'), findsOneWidget);
    await enterName(tester, 'Supper');
    expect(find.text('Added Supper.'), findsOneWidget);
    expect(await order(tester), [
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snack',
      'Supper',
    ]);
    expect(find.text('Supper'), findsWidgets);
  });

  h.appTest('Remove hides the slot, keeps its meals, and offers Undo', (
    tester,
  ) async {
    await h.real(tester, () async {
      await h.db.saveMeal(
        now: at('2026-11-10', 18, 0),
        localDate: '2026-11-10',
        slotId: 3,
        lines: [_line('Pasta')],
      );
    });
    await openSlots(tester);
    await menu(tester, 'Dinner', 'Remove');
    expect(
      find.text('Removed Dinner. Meals already logged in it are kept.'),
      findsOneWidget,
    );
    expect(find.text('Undo'), findsOneWidget);
    expect(await order(tester), ['Breakfast', 'Lunch', 'Snack']);
    // The meal is still there, in the hidden slot.
    expect(
      await h.real(tester, () async => (await h.db.select(h.db.meals).get()).length),
      1,
    );
    // Its time rule went with it.
    final rules = await h.real(tester, () => h.db.getMealSlotRules());
    expect(rules.where((r) => r.slotId == 3), isEmpty);
  });

  h.appTest('Undo after Remove brings the slot, its place and every time '
      'rule back exactly', (tester) async {
    await h.real(tester, () async {
      await h.db.saveMeal(
        now: at('2026-11-10', 8, 0),
        localDate: '2026-11-10',
        slotId: 1,
        lines: [_line('Oats')],
      );
    });
    final before = await h.real(tester, () => h.db.getMealSlotRules());
    await openSlots(tester);
    // Breakfast holds the 12:00 am rule.
    await menu(tester, 'Breakfast', 'Remove');
    expect(
      find.text('Removed Breakfast. Meals already logged in it are kept.'),
      findsOneWidget,
    );
    expect(await order(tester), ['Lunch', 'Dinner', 'Snack']);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(await order(tester), ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
    final after = await h.real(tester, () => h.db.getMealSlotRules());
    expect(
      [for (final r in after) (r.startMinute, r.slotId)],
      [for (final r in before) (r.startMinute, r.slotId)],
    );
    // The message is gone, and its Undo with it: one Undo.
    expect(find.text('Undo'), findsNothing);
    expect(find.textContaining('Removed Breakfast'), findsNothing);
    expect(find.text('Breakfast'), findsWidgets);
  });

  h.appTest('Undo after Remove is refused in plain words when another slot '
      'took the name meanwhile', (tester) async {
    await openSlots(tester);
    await menu(tester, 'Snack', 'Remove');
    expect(find.text('Undo'), findsOneWidget);
    // Another slot with the name appears while the message is showing.
    await h.real(tester, () => h.db.addMealSlot('Snack'));
    await settle(tester);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Another slot already has that name.'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(await order(tester), ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
    // The new Snack is the slot that is there, not the removed one.
    final slots = await h.real(tester, () => h.db.mealSlotsWithUse());
    expect(slots.last.slot.id, isNot(4));
  });

  h.appTest('adding a slot after Remove replaces the message, so no stale '
      'Undo is left', (tester) async {
    await openSlots(tester);
    await menu(tester, 'Snack', 'Remove');
    await tester.tap(find.text('+ Add slot'));
    await settle(tester);
    await enterName(tester, 'Snack');
    expect(find.text('Added Snack.'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
  });

  h.appTest('the last slot cannot be removed, and the screen says why', (
    tester,
  ) async {
    await h.real(tester, () async {
      await h.db.archiveMealSlot(1);
      await h.db.archiveMealSlot(2);
      await h.db.archiveMealSlot(3);
    });
    await openSlots(tester);
    await menu(tester, 'Snack', 'Remove');
    expect(find.text(S.mealSlotProblem('lastSlot')), findsOneWidget);
    expect(await order(tester), ['Snack']);
  });

  h.appTest('Move up and Move down in the row menu reorder, and say so', (
    tester,
  ) async {
    await openSlots(tester);
    await menu(tester, 'Lunch', S.moveUp);
    expect(find.text('Moved Lunch to number 1.'), findsOneWidget);
    expect(await order(tester), ['Lunch', 'Breakfast', 'Dinner', 'Snack']);
    await menu(tester, 'Lunch', S.moveDown);
    expect(await order(tester), ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
    // The first row cannot go up and the last cannot go down.
    await tester.tap(find.byTooltip(S.mealSlotMenuSpoken('Breakfast')));
    await settle(tester);
    final disabled = find.byWidgetPredicate(
      (w) => w is PopupMenuItem && !w.enabled,
    );
    expect(disabled, findsOneWidget);
    expect(
      find.descendant(of: disabled, matching: find.text(S.moveUp)),
      findsOneWidget,
    );
  });

  h.appTest('dragging the handle reorders', (tester) async {
    await openSlots(tester);
    final handle = find.byIcon(Icons.drag_handle).first;
    await tester.timedDrag(handle, const Offset(0, 260), const Duration(seconds: 1));
    await settle(tester);
    final names = await order(tester);
    expect(names.first, isNot('Breakfast'));
    expect(names.toSet(), {'Breakfast', 'Lunch', 'Dinner', 'Snack'});
  });

  // The rules.

  h.appTest('the default meal by time of day lists the rules in time order, '
      'and the 12:00 am rule has no Remove', (tester) async {
    await openSlots(tester);
    await tester.scrollUntilVisible(
      find.text('+ Add a time'),
      200,
      scrollable: scrollIn<MealSlotsScreen>(),
    );
    expect(find.text(S.mealRulesHeading), findsOneWidget);
    for (final t in [
      'From 12:00 am, Breakfast',
      'From 10:30 am, Lunch',
      'From 2:30 pm, Snack',
      'From 5:00 pm, Dinner',
      'From 9:00 pm, Snack',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.widgetWithText(TextButton, 'Remove'), findsNWidgets(4));
    expect(find.widgetWithText(TextButton, 'Change'), findsNWidgets(5));
  });

  Future<void> toRules(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('+ Add a time'),
      200,
      scrollable: scrollIn<MealSlotsScreen>(),
    );
    await settle(tester);
  }

  h.appTest('Remove on a rule removes it and says which', (tester) async {
    await openSlots(tester);
    await toRules(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Remove').last);
    await settle(tester);
    expect(find.text('Removed: From 9:00 pm, Snack.'), findsOneWidget);
    expect(find.text('From 9:00 pm, Snack'), findsNothing);
    expect((await h.real(tester, () => h.db.getMealSlotRules())), hasLength(4));
  });

  h.appTest('Change points a rule at another slot', (tester) async {
    await openSlots(tester);
    await toRules(tester);
    // The second Change is the 10:30 am rule.
    await tester.tap(find.widgetWithText(TextButton, 'Change').at(1));
    await settle(tester);
    await tester.tap(find.widgetWithText(RadioListTile<int>, 'Dinner'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('Saved: From 10:30 am, Dinner.'), findsOneWidget);
    expect(find.text('From 10:30 am, Dinner'), findsOneWidget);
  });

  h.appTest('Change moves a rule to a time from the time picker', (
    tester,
  ) async {
    await openSlots(tester);
    await toRules(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Change').at(1));
    await settle(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, '10:30 am'));
    await settle(tester);
    await typeTime(tester, 11, 15);
    expect(find.widgetWithText(OutlinedButton, '11:15 am'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('From 11:15 am, Lunch'), findsOneWidget);
    expect(find.text('From 10:30 am, Lunch'), findsNothing);
  });

  h.appTest('the 12:00 am rule keeps its time and can change its slot', (
    tester,
  ) async {
    await openSlots(tester);
    await toRules(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Change').first);
    await settle(tester);
    expect(find.widgetWithText(OutlinedButton, '12:00 am'), findsNothing);
    await tester.tap(find.widgetWithText(RadioListTile<int>, 'Snack'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('From 12:00 am, Snack'), findsOneWidget);
  });

  h.appTest('+ Add a time asks for a time, and refuses one that is taken', (
    tester,
  ) async {
    await openSlots(tester);
    await toRules(tester);
    await tester.tap(find.text('+ Add a time'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('Pick a time of day.'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, S.mealRulePickTime));
    await settle(tester);
    await typeTime(tester, 5, 0);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(
      find.text('Another default already starts at that time.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, '5:00 pm'));
    await settle(tester);
    await typeTime(tester, 6, 0);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('From 6:00 pm, Breakfast'), findsOneWidget);
    expect(await h.real(tester, () => h.db.getMealSlotRules()), hasLength(6));
  });

  // Layout and spoken labels.

  for (final size in [const Size(344, 700), const Size(673, 800)]) {
    for (final scale in [1.0, 2.0]) {
      h.appTest('layout at ${size.width.toInt()} dp, text scale ${scale.toInt()}: '
          'nothing overflows, targets are 48 dp, the sheet clears the keyboard', (
        tester,
      ) async {
        await h.openApp(tester, size: size, textScale: scale);
        await h.openSettings(tester);
        await tester.tap(find.text('Meal slots').first);
        await settle(tester);
        await waitFor(tester, find.text(S.mealSlotsHeading));
        void targets() {
          for (final type in [TextButton, FilledButton, OutlinedButton, PopupMenuButton<dynamic>]) {
            for (final e in find.byType(type).evaluate()) {
              final box = e.renderObject! as RenderBox;
              expect(box.size.height, greaterThanOrEqualTo(47.9), reason: '$type');
              expect(box.size.width, greaterThanOrEqualTo(47.9), reason: '$type');
            }
          }
        }

        targets();
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('+ Add a time'),
          200,
          scrollable: scrollIn<MealSlotsScreen>(),
        );
        targets();
        expect(tester.takeException(), isNull);

        // The rename sheet with the keyboard up: Save stays above it.
        await tester.scrollUntilVisible(
          find.text('Breakfast'),
          -200,
          scrollable: scrollIn<MealSlotsScreen>(),
        );
        await tester.tap(renameOf('Breakfast'));
        await settle(tester);
        tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
        addTearDown(tester.view.resetViewInsets);
        await settle(tester);
        final save = tester.getRect(find.widgetWithText(FilledButton, 'Save'));
        expect(save.bottom, lessThanOrEqualTo(size.height * 0.6 + 0.5));
        expect(tester.takeException(), isNull);
      });
    }
  }

  h.appTest('each control says what it does', (tester) async {
    final handle = tester.ensureSemantics();
    await openSlots(tester);
    expect(find.bySemanticsLabel('Reorder Lunch'), findsOneWidget);
    expect(find.byTooltip('Options for Lunch'), findsOneWidget);
    await toRules(tester);
    expect(
      find.bySemanticsLabel('Change: From 10:30 am, Lunch'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Remove: From 10:30 am, Lunch'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
