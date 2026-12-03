// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/data/database.dart';
import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/util/units.dart';
import 'package:drift/drift.dart' show OrderingTerm, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('units default to imperial', () async {
    expect(await db.getUnits(), UnitSystem.imperial);
  });

  test('setUnits changes the setting and getUnits reads it back', () async {
    await db.setUnits(UnitSystem.metric);
    expect(await db.getUnits(), UnitSystem.metric);
    await db.setUnits(UnitSystem.imperial);
    expect(await db.getUnits(), UnitSystem.imperial);
    expect(
      await (db.select(db.settings)..where((s) => s.key.equals('units'))).get(),
      hasLength(1),
    );
  });

  test('watchUnits emits the current value, then each change', () async {
    final seen = <UnitSystem>[];
    final sub = db.watchUnits().listen(seen.add);
    await pumpEventQueue();
    await db.setUnits(UnitSystem.metric);
    await pumpEventQueue();
    await db.setUnits(UnitSystem.metric); // no change, no emit
    await pumpEventQueue();
    await db.setUnits(UnitSystem.imperial);
    await pumpEventQueue();
    await sub.cancel();
    expect(seen, [UnitSystem.imperial, UnitSystem.metric, UnitSystem.imperial]);
  });

  test('a missing units row reads as imperial', () async {
    await db.delete(db.settings).go();
    expect(await db.getUnits(), UnitSystem.imperial);
  });

  group('meal slots', () {
    Future<int> idOf(String name) async => (await (db.select(
      db.mealSlots,
    )..where((s) => s.name.equals(name))).getSingle()).id;

    Future<List<String>> active() async => [
      for (final s in await db.mealSlotsWithUse()) s.slot.name,
    ];

    Future<List<(String, int, bool)>> stored() async => [
      for (final s in await (db.select(
        db.mealSlots,
      )..orderBy([(s) => OrderingTerm.asc(s.position)])).get())
        (s.name, s.position, s.archived),
    ];

    Future<void> expectPositions() async {
      final all = await stored();
      expect(
        [for (final s in all) s.$2],
        [for (var i = 0; i < all.length; i++) i],
      );
      // Slots that are not archived come first.
      expect([
        for (final s in all) s.$3,
      ], [...all.map((s) => s.$3)]..sort((a, b) => (a ? 1 : 0) - (b ? 1 : 0)));
    }

    Future<int> addMeal(int slotId) => db.customInsert(
      'INSERT INTO meals (local_date, slot_id, logged_at_ms, tz_offset_minutes) '
      "VALUES ('2026-11-01', ?, 1, 0)",
      variables: [Variable.withInt(slotId)],
    );

    Future<void> expectRefused(Future<Object?> f, MealSlotProblem why) =>
        expectLater(
          f,
          throwsA(
            isA<MealSlotRefused>().having((e) => e.problem, 'problem', why),
          ),
        );

    test(
      'rename keeps the id, trims, and past meals show the new name',
      () async {
        final lunch = await idOf('Lunch');
        final meal = await addMeal(lunch);
        final row = await db.renameMealSlot(lunch, '  Midday meal ');
        expect((row.id, row.name, row.position), (lunch, 'Midday meal', 1));
        expect((await db.loadMeal(meal))!.meal.slotId, lunch);
        expect((await db.loadMeal(meal))!.slotName, 'Midday meal');
      },
    );

    test(
      'rename refuses a blank name, a taken name and an unknown slot',
      () async {
        final lunch = await idOf('Lunch');
        await expectRefused(
          db.renameMealSlot(lunch, '   '),
          MealSlotProblem.blankName,
        );
        await expectRefused(
          db.renameMealSlot(lunch, ''),
          MealSlotProblem.blankName,
        );
        await expectRefused(
          db.renameMealSlot(lunch, 'breakfast'),
          MealSlotProblem.nameTaken,
        );
        await expectRefused(
          db.renameMealSlot(lunch, ' SNACK '),
          MealSlotProblem.nameTaken,
        );
        await expectRefused(
          db.renameMealSlot(999, 'X'),
          MealSlotProblem.noSuchSlot,
        );
        expect(await active(), ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
      },
    );

    test('rename to its own name in another case is allowed', () async {
      final lunch = await idOf('Lunch');
      expect((await db.renameMealSlot(lunch, 'LUNCH')).name, 'LUNCH');
    });

    test(
      'add puts the slot at the end and refuses blank and taken names',
      () async {
        final row = await db.addMealSlot('  Brunch ');
        expect((row.name, row.position, row.archived), ('Brunch', 4, false));
        expect(await active(), [
          'Breakfast',
          'Lunch',
          'Dinner',
          'Snack',
          'Brunch',
        ]);
        await expectRefused(db.addMealSlot(' '), MealSlotProblem.blankName);
        await expectRefused(
          db.addMealSlot('brunch'),
          MealSlotProblem.nameTaken,
        );
        await expectPositions();
      },
    );

    test(
      'reorder stores 0 to n-1 and refuses anything but the active slots',
      () async {
        final ids = [
          for (final n in ['Snack', 'Breakfast', 'Dinner', 'Lunch'])
            await idOf(n),
        ];
        final out = await db.reorderMealSlots(ids);
        expect(
          [for (final s in out) s.name],
          ['Snack', 'Breakfast', 'Dinner', 'Lunch'],
        );
        expect([for (final s in out) s.position], [0, 1, 2, 3]);
        expect(await active(), ['Snack', 'Breakfast', 'Dinner', 'Lunch']);
        await expectRefused(
          db.reorderMealSlots(ids.take(3).toList()),
          MealSlotProblem.noSuchSlot,
        );
        await expectRefused(
          db.reorderMealSlots([...ids.take(3), ids.first]),
          MealSlotProblem.noSuchSlot,
        );
        await expectRefused(
          db.reorderMealSlots([...ids.take(3), 999]),
          MealSlotProblem.noSuchSlot,
        );
        expect(await active(), ['Snack', 'Breakfast', 'Dinner', 'Lunch']);
      },
    );

    test(
      'archive hides the slot, keeps its meals and its name on them',
      () async {
        final lunch = await idOf('Lunch');
        final meal = await addMeal(lunch);
        final out = await db.archiveMealSlot(lunch);
        expect([for (final s in out.left) s.name], ['Breakfast', 'Dinner', 'Snack']);
        expect(await active(), ['Breakfast', 'Dinner', 'Snack']);
        expect((await db.watchMealSlots().first).map((s) => s.name), [
          'Breakfast',
          'Dinner',
          'Snack',
        ]);
        expect((await db.loadMeal(meal))!.slotName, 'Lunch');
        expect((await db.loadMeal(meal))!.meal.slotId, lunch);
        await expectPositions();
      },
    );

    test('archive refuses the last slot that is not archived', () async {
      for (final n in ['Breakfast', 'Lunch', 'Dinner']) {
        await db.archiveMealSlot(await idOf(n));
      }
      final snack = await idOf('Snack');
      await expectRefused(db.archiveMealSlot(snack), MealSlotProblem.lastSlot);
      await expectRefused(db.archiveMealSlot(999), MealSlotProblem.noSuchSlot);
      expect(await active(), ['Snack']);
    });

    test(
      'an archived slot name can be used again, and it stays archived',
      () async {
        final snack = await idOf('Snack');
        await db.archiveMealSlot(snack);
        final again = await db.addMealSlot('Snack');
        expect(again.id, isNot(snack));
        expect(await active(), ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
        expect((await stored()).last, ('Snack', 4, true));
        await expectPositions();
        // A slot cannot be archived twice.
        await expectRefused(
          db.archiveMealSlot(snack),
          MealSlotProblem.noSuchSlot,
        );
      },
    );

    test('use counts the meals in each slot, archived or not', () async {
      final lunch = await idOf('Lunch');
      await addMeal(lunch);
      await addMeal(lunch);
      await addMeal(await idOf('Dinner'));
      final uses = {
        for (final s in await db.mealSlotsWithUse()) s.slot.name: s.meals,
      };
      expect(uses, {'Breakfast': 0, 'Lunch': 2, 'Dinner': 1, 'Snack': 0});
    });

    test('the watches emit again after each change', () async {
      final slots = <List<String>>[];
      final uses = <List<int>>[];
      final a = db.watchMealSlotsWithUse().listen((l) {
        slots.add([for (final s in l) s.slot.name]);
        uses.add([for (final s in l) s.meals]);
      });
      await pumpEventQueue();
      final lunch = await idOf('Lunch');
      await addMeal(lunch);
      await pumpEventQueue();
      await db.renameMealSlot(lunch, 'Midday');
      await pumpEventQueue();
      await db.addMealSlot('Brunch');
      await pumpEventQueue();
      await a.cancel();
      expect(slots.first, ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
      expect(slots.last, ['Breakfast', 'Midday', 'Dinner', 'Snack', 'Brunch']);
      expect(uses.last, [0, 1, 0, 0, 0]);
    });
  });

  group('default meal by time of day', () {
    Future<int> idOf(String name) async => (await (db.select(
      db.mealSlots,
    )..where((s) => s.name.equals(name))).getSingle()).id;

    Future<List<(int, String)>> rules() async {
      final names = {
        for (final s in await db.select(db.mealSlots).get()) s.id: s.name,
      };
      return [
        for (final r in await db.getMealSlotRules())
          (r.startMinute, names[r.slotId]!),
      ];
    }

    Future<void> expectRefused(Future<Object?> f, MealSlotProblem why) =>
        expectLater(
          f,
          throwsA(
            isA<MealSlotRefused>().having((e) => e.problem, 'problem', why),
          ),
        );

    test('a fresh install has the brief defaults', () async {
      Future<String> at(int h, int m) async =>
          (await db.defaultMealSlot(h * 60 + m)).name;
      expect(await at(0, 0), 'Breakfast');
      expect(await at(10, 29), 'Breakfast');
      expect(await at(10, 30), 'Lunch');
      expect(await at(14, 30), 'Snack');
      expect(await at(17, 0), 'Dinner');
      expect(await at(21, 0), 'Snack');
      expect(await at(23, 59), 'Snack');
      expect(await rules(), [
        (0, 'Breakfast'),
        (630, 'Lunch'),
        (870, 'Snack'),
        (1020, 'Dinner'),
        (1260, 'Snack'),
      ]);
    });

    test(
      'add puts the rule in time order and defaultMealSlot follows it',
      () async {
        final out = await db.addMealSlotRule(7 * 60, await idOf('Snack'));
        expect(
          [for (final r in out) r.startMinute],
          [0, 420, 630, 870, 1020, 1260],
        );
        expect((await db.defaultMealSlot(7 * 60)).name, 'Snack');
        expect((await db.defaultMealSlot(7 * 60 - 1)).name, 'Breakfast');
        expect((await db.defaultMealSlot(10 * 60 + 29)).name, 'Snack');
      },
    );

    test('add refuses a taken minute, a bad minute, and an archived or unknown slot', () async {
      final dinner = await idOf('Dinner');
      await expectRefused(
        db.addMealSlotRule(630, dinner),
        MealSlotProblem.minuteTaken,
      );
      await expectRefused(
        db.addMealSlotRule(0, dinner),
        MealSlotProblem.minuteTaken,
      );
      await expectRefused(
        db.addMealSlotRule(-1, dinner),
        MealSlotProblem.badMinute,
      );
      await expectRefused(
        db.addMealSlotRule(1440, dinner),
        MealSlotProblem.badMinute,
      );
      await expectRefused(
        db.addMealSlotRule(500, 999),
        MealSlotProblem.noSuchSlot,
      );
      // Brunch is new and never has a rule; archive it and use it.
      final brunch = (await db.addMealSlot('Brunch')).id;
      await db.archiveMealSlot(brunch);
      await expectRefused(
        db.addMealSlotRule(500, brunch),
        MealSlotProblem.noSuchSlot,
      );
      expect((await rules()).length, 5);
    });

    test('change moves a rule or points it at another slot', () async {
      final dinner = await idOf('Dinner');
      var out = await db.changeMealSlotRule(630, newStartMinute: 11 * 60);
      expect([for (final r in out) r.startMinute], [0, 660, 870, 1020, 1260]);
      expect((await db.defaultMealSlot(10 * 60 + 45)).name, 'Breakfast');
      out = await db.changeMealSlotRule(660, slotId: dinner);
      expect((await rules())[1], (660, 'Dinner'));
      expect((await db.defaultMealSlot(11 * 60)).name, 'Dinner');
      out = await db.changeMealSlotRule(
        660,
        newStartMinute: 600,
        slotId: await idOf('Lunch'),
      );
      expect((await rules())[1], (600, 'Lunch'));
      expect(out.length, 5);
    });

    test('change refuses a taken minute, a bad minute, an archived slot, an unknown rule', () async {
      final lunch = await idOf('Lunch');
      await expectRefused(
        db.changeMealSlotRule(630, newStartMinute: 870),
        MealSlotProblem.minuteTaken,
      );
      await expectRefused(
        db.changeMealSlotRule(630, newStartMinute: 0),
        MealSlotProblem.minuteTaken,
      );
      await expectRefused(
        db.changeMealSlotRule(630, newStartMinute: 1440),
        MealSlotProblem.badMinute,
      );
      await expectRefused(
        db.changeMealSlotRule(631, slotId: lunch),
        MealSlotProblem.noSuchRule,
      );
      final brunch = (await db.addMealSlot('Brunch')).id;
      await db.archiveMealSlot(brunch);
      await expectRefused(
        db.changeMealSlotRule(630, slotId: brunch),
        MealSlotProblem.noSuchSlot,
      );
      // The 12:00 am rule keeps its time but may change its slot.
      await expectRefused(
        db.changeMealSlotRule(0, newStartMinute: 60),
        MealSlotProblem.firstRule,
      );
      await db.changeMealSlotRule(0, slotId: lunch);
      expect((await rules()).first, (0, 'Lunch'));
    });

    test(
      'remove makes the rule before it run longer, and keeps 12:00 am',
      () async {
        final out = await db.removeMealSlotRule(630);
        expect([for (final r in out) r.startMinute], [0, 870, 1020, 1260]);
        expect((await db.defaultMealSlot(11 * 60)).name, 'Breakfast');
        await expectRefused(
          db.removeMealSlotRule(0),
          MealSlotProblem.firstRule,
        );
        await expectRefused(
          db.removeMealSlotRule(631),
          MealSlotProblem.noSuchRule,
        );
      },
    );

    test('archiving a slot removes its rules and gives 12:00 am to the first slot left', () async {
      await db.archiveMealSlot(await idOf('Snack'));
      expect(await rules(), [
        (0, 'Breakfast'),
        (630, 'Lunch'),
        (1020, 'Dinner'),
      ]);
      expect((await db.defaultMealSlot(15 * 60)).name, 'Lunch');
      expect((await db.defaultMealSlot(23 * 60 + 59)).name, 'Dinner');
      await db.archiveMealSlot(await idOf('Breakfast'));
      expect(await rules(), [(0, 'Lunch'), (630, 'Lunch'), (1020, 'Dinner')]);
      expect((await db.defaultMealSlot(0)).name, 'Lunch');
    });

    test('the 12:00 am rule of an archived slot takes the slot of the next rule', () async {
      // Dinner first, so "the first slot" and "the next rule's slot" differ.
      await db.reorderMealSlots([
        await idOf('Dinner'),
        await idOf('Breakfast'),
        await idOf('Lunch'),
        await idOf('Snack'),
      ]);
      await db.archiveMealSlot(await idOf('Breakfast'));
      expect((await rules()).first, (0, 'Lunch'));
      expect((await db.defaultMealSlot(0)).name, 'Lunch');
      expect((await db.defaultMealSlot(10 * 60 + 29)).name, 'Lunch');
    });

    test('with no other rule the 12:00 am rule takes the first slot left', () async {
      for (final m in [630, 870, 1020, 1260]) {
        await db.removeMealSlotRule(m);
      }
      await db.reorderMealSlots([
        await idOf('Dinner'),
        await idOf('Breakfast'),
        await idOf('Lunch'),
        await idOf('Snack'),
      ]);
      await db.archiveMealSlot(await idOf('Breakfast'));
      expect(await rules(), [(0, 'Dinner')]);
    });

    // A5: Remove offers Undo, so a removed slot can come back as it was.
    group('restoring a removed slot', () {
      Future<List<String>> active() async => [
        for (final s in await db.mealSlotsWithUse()) s.slot.name,
      ];

      Future<int> addMeal(int slotId) => db.customInsert(
        'INSERT INTO meals (local_date, slot_id, logged_at_ms, '
        "tz_offset_minutes) VALUES ('2026-11-01', ?, 1, 0)",
        variables: [Variable.withInt(slotId)],
      );

      test('the slot that held the 12:00 am rule comes back with every rule '
          'and the order exactly as before', () async {
        final before = await rules();
        final order = await active();
        final removed = await db.archiveMealSlot(await idOf('Breakfast'));
        expect(await rules(), isNot(before));
        final back = await db.restoreMealSlot(removed);
        expect(await rules(), before);
        expect(await active(), order);
        expect([for (final s in back) s.name], order);
      });

      test('a slot from the middle goes back to its place', () async {
        final order = await active();
        final before = await rules();
        final removed = await db.archiveMealSlot(await idOf('Lunch'));
        expect(await active(), isNot(order));
        await db.restoreMealSlot(removed);
        expect(await active(), order);
        expect(await rules(), before);
      });

      test('its past meals still point at it', () async {
        final lunch = await idOf('Lunch');
        final meal = await addMeal(lunch);
        final removed = await db.archiveMealSlot(lunch);
        await db.restoreMealSlot(removed);
        expect(
          (await (db.select(db.meals)..where((m) => m.id.equals(meal))).getSingle())
              .slotId,
          lunch,
        );
      });

      test('the name used by another slot meanwhile refuses, and changes '
          'nothing', () async {
        final removed = await db.archiveMealSlot(await idOf('Snack'));
        await db.addMealSlot('Snack');
        final order = await active();
        final before = await rules();
        await expectRefused(
          db.restoreMealSlot(removed),
          MealSlotProblem.nameTaken,
        );
        expect(await active(), order);
        expect(await rules(), before);
      });

      test('a slot that is not removed refuses', () async {
        final removed = await db.archiveMealSlot(await idOf('Snack'));
        await db.restoreMealSlot(removed);
        await expectRefused(
          db.restoreMealSlot(removed),
          MealSlotProblem.noSuchSlot,
        );
      });
    });

    test('the rules watch emits again after each change', () async {
      final seen = <List<int>>[];
      final sub = db.watchMealSlotRules().listen(
        (l) => seen.add([for (final r in l) r.startMinute]),
      );
      await pumpEventQueue();
      await db.addMealSlotRule(300, await idOf('Snack'));
      await pumpEventQueue();
      await db.removeMealSlotRule(630);
      await pumpEventQueue();
      await sub.cancel();
      expect(seen.first, [0, 630, 870, 1020, 1260]);
      expect(seen.last, [0, 300, 870, 1020, 1260]);
    });
  });
}
