// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:drift/drift.dart';

import '../parser/name_key.dart';
import '../util/units.dart';
import 'database.dart';
import 'food_data.dart' show liveQuery;

/// Settings that describe this phone, not the user's data. An import never
/// takes these from a file and keeps this phone's own values. Export still
/// writes them. Add a key here when a setting is about this device (what it
/// allowed, what it is connected to).
const deviceOnlySettingKeys = ['rest_alert', ...healthSettingKeys];

/// Device-only settings that an import also clears: the next read of the health
/// store goes back 30 days, because the import replaced the rows that the last
/// read had filled in (see [healthLastReadKeys]).
const clearedOnImportSettingKeys = healthLastReadKeys;

extension SettingsData on AppDatabase {
  UnitSystem _unitsOf(Setting? row) =>
      row?.value == 'metric' ? UnitSystem.metric : UnitSystem.imperial;

  SimpleSelectStatement<$SettingsTable, Setting> get _unitsRow =>
      select(settings)..where((s) => s.key.equals('units'));

  /// The units setting. Imperial if the row is missing.
  Future<UnitSystem> getUnits() async =>
      _unitsOf(await _unitsRow.getSingleOrNull());

  /// Emits the current units, then again after every change.
  Stream<UnitSystem> watchUnits() =>
      _unitsRow.watchSingleOrNull().map(_unitsOf).distinct();

  Future<void> setUnits(UnitSystem units) => into(settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(key: 'units', value: units.name),
      );

  /// Whether the user asked to be alerted when a rest ends. Off if the row is
  /// missing.
  Future<bool> getRestAlert() async {
    final row = await (select(
      settings,
    )..where((s) => s.key.equals('rest_alert'))).getSingleOrNull();
    return row?.value == 'on';
  }

  Future<void> setRestAlert(bool on) => into(settings).insertOnConflictUpdate(
    SettingsCompanion.insert(key: 'rest_alert', value: on ? 'on' : 'off'),
  );

  // Meal slots and the default meal by time of day.
  //
  // Positions are stored 0 to n-1 over all slots, with the ones that are not
  // archived first, so the screen's order is the stored order. Archiving moves
  // a slot to the end. Slots are never deleted: past meals keep pointing at
  // them and show their name. Names are compared with nameKey.

  Future<List<MealSlot>> _activeSlots() =>
      (select(mealSlots)
            ..where((s) => s.archived.equals(false))
            ..orderBy([(s) => OrderingTerm.asc(s.position)]))
          .get();

  Future<MealSlot> _activeSlot(int id) async {
    final row =
        await (select(mealSlots)
              ..where((s) => s.id.equals(id) & s.archived.equals(false)))
            .getSingleOrNull();
    if (row == null) throw const MealSlotRefused(MealSlotProblem.noSuchSlot);
    return row;
  }

  /// The trimmed name, or throws if it is blank or another slot that is not
  /// archived already has it.
  Future<String> _slotName(String name, {int? exceptId}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const MealSlotRefused(MealSlotProblem.blankName);
    final key = nameKey(trimmed);
    for (final s in await _activeSlots()) {
      if (s.id != exceptId && nameKey(s.name) == key) {
        throw const MealSlotRefused(MealSlotProblem.nameTaken);
      }
    }
    return trimmed;
  }

  /// Positions 0 to n-1, slots that are not archived first.
  Future<void> _numberSlots() async {
    final all =
        await (select(mealSlots)..orderBy([
              (s) => OrderingTerm.asc(s.archived),
              (s) => OrderingTerm.asc(s.position),
              (s) => OrderingTerm.asc(s.id),
            ]))
            .get();
    for (var i = 0; i < all.length; i++) {
      if (all[i].position == i) continue;
      await (update(mealSlots)..where((s) => s.id.equals(all[i].id))).write(
        MealSlotsCompanion(position: Value(i)),
      );
    }
  }

  /// Renames a slot. Past meals keep it and show the new name. Returns the row
  /// read back.
  Future<MealSlot> renameMealSlot(int id, String name) => transaction(() async {
    await _activeSlot(id);
    final trimmed = await _slotName(name, exceptId: id);
    await (update(mealSlots)..where((s) => s.id.equals(id))).write(
      MealSlotsCompanion(name: Value(trimmed)),
    );
    return (select(mealSlots)..where((s) => s.id.equals(id))).getSingle();
  });

  /// Adds a slot after the others that are not archived. Returns the row read
  /// back.
  Future<MealSlot> addMealSlot(String name) => transaction(() async {
    final trimmed = await _slotName(name);
    final id = await into(mealSlots)
        .insert(MealSlotsCompanion.insert(name: trimmed, position: 1 << 30));
    await _numberSlots();
    return (select(mealSlots)..where((s) => s.id.equals(id))).getSingle();
  });

  /// Puts the slots that are not archived in the order given, which must list
  /// each of them once. Returns them in the new order.
  Future<List<MealSlot>> reorderMealSlots(List<int> ids) =>
      transaction(() async {
        final now = await _activeSlots();
        if (ids.length != now.length ||
            ids.toSet().length != ids.length ||
            !now.every((s) => ids.contains(s.id))) {
          throw const MealSlotRefused(MealSlotProblem.noSuchSlot);
        }
        for (var i = 0; i < ids.length; i++) {
          await (update(mealSlots)..where((s) => s.id.equals(ids[i]))).write(
            MealSlotsCompanion(position: Value(i)),
          );
        }
        await _numberSlots();
        return _activeSlots();
      });

  /// Hides a slot from pickers and from the default times. Its meals stay and
  /// keep its name. Its time rules are removed (the previous rule then runs
  /// longer); if the 12:00 am rule was its, that one points at the slot of the
  /// next rule, or the first slot left if there is none, so the day always has
  /// a rule. The last slot that is not archived cannot be archived. Returns
  /// the slots left and what [restoreMealSlot] needs to undo it.
  Future<ArchivedMealSlot> archiveMealSlot(int id) => transaction(() async {
    final slot = await _activeSlot(id);
    final order = [for (final s in await _activeSlots()) s.id];
    if (order.length < 2) {
      throw const MealSlotRefused(MealSlotProblem.lastSlot);
    }
    final rulesBefore = await getMealSlotRules();
    await (update(mealSlots)..where((s) => s.id.equals(id))).write(
      const MealSlotsCompanion(archived: Value(true)),
    );
    await _numberSlots();
    await (delete(mealSlotRules)..where(
          (r) => r.slotId.equals(id) & r.startMinute.isBiggerThanValue(0),
        ))
        .go();
    // The next rule's slot now starts at midnight.
    final next =
        await (select(mealSlotRules)
              ..where((r) => r.startMinute.isBiggerThanValue(0))
              ..orderBy([(r) => OrderingTerm.asc(r.startMinute)])
              ..limit(1))
            .getSingleOrNull();
    await (update(mealSlotRules)..where((r) => r.slotId.equals(id))).write(
      MealSlotRulesCompanion(
        slotId: Value(next?.slotId ?? (await _activeSlots()).first.id),
      ),
    );
    return ArchivedMealSlot(
      slot: slot,
      order: order,
      rules: rulesBefore,
      left: await _activeSlots(),
    );
  });

  /// Brings back a slot [archiveMealSlot] hid: it is not archived again, the
  /// slots are in the order they were, and the time rules are exactly the ones
  /// from just before the removal. Refused if the slot is not removed any more
  /// or another slot took its name meanwhile. Returns the slots, in order.
  Future<List<MealSlot>> restoreMealSlot(ArchivedMealSlot removed) =>
      transaction(() async {
        final row = await (select(
          mealSlots,
        )..where((s) => s.id.equals(removed.slot.id))).getSingleOrNull();
        if (row == null || !row.archived) {
          throw const MealSlotRefused(MealSlotProblem.noSuchSlot);
        }
        final key = nameKey(row.name);
        for (final s in await _activeSlots()) {
          if (nameKey(s.name) == key) {
            throw const MealSlotRefused(MealSlotProblem.nameTaken);
          }
        }
        await (update(mealSlots)..where((s) => s.id.equals(row.id))).write(
          const MealSlotsCompanion(archived: Value(false)),
        );
        // The old order first; a slot added since goes after them.
        final active = [for (final s in await _activeSlots()) s.id];
        final ordered = [
          for (final id in removed.order)
            if (active.contains(id)) id,
          for (final id in active)
            if (!removed.order.contains(id)) id,
        ];
        for (var i = 0; i < ordered.length; i++) {
          await (update(mealSlots)..where((s) => s.id.equals(ordered[i]))).write(
            MealSlotsCompanion(position: Value(i)),
          );
        }
        await _numberSlots();
        await delete(mealSlotRules).go();
        for (final r in removed.rules) {
          // A rule of a slot that is gone since cannot come back.
          if (!ordered.contains(r.slotId)) {
            throw const MealSlotRefused(MealSlotProblem.noSuchSlot);
          }
          await into(mealSlotRules).insert(
            MealSlotRulesCompanion.insert(
              startMinute: Value(r.startMinute),
              slotId: r.slotId,
            ),
          );
        }
        return _activeSlots();
      });

  /// The slots that are not archived, in order, each with the number of meals
  /// in it ("Used N times"). Every meal counts, whatever its day.
  Future<List<MealSlotUse>> mealSlotsWithUse() async {
    final n = meals.id.count();
    final counts = {
      for (final r
          in await (selectOnly(meals)
                ..addColumns([meals.slotId, n])
                ..groupBy([meals.slotId]))
              .get())
        r.read(meals.slotId)!: r.read(n)!,
    };
    return [
      for (final s in await _activeSlots()) MealSlotUse(s, counts[s.id] ?? 0),
    ];
  }

  Stream<List<MealSlotUse>> watchMealSlotsWithUse() =>
      liveQuery(this, [mealSlots, meals], mealSlotsWithUse);

  /// The default meal rules in time order.
  Future<List<MealSlotRule>> getMealSlotRules() => (select(
    mealSlotRules,
  )..orderBy([(r) => OrderingTerm.asc(r.startMinute)])).get();

  Stream<List<MealSlotRule>> watchMealSlotRules() =>
      liveQuery(this, [mealSlotRules, mealSlots], getMealSlotRules);

  void _checkMinute(int minute) {
    if (minute < 0 || minute > 1439) {
      throw const MealSlotRefused(MealSlotProblem.badMinute);
    }
  }

  Future<bool> _ruleAt(int minute) async =>
      (await (select(
        mealSlotRules,
      )..where((r) => r.startMinute.equals(minute))).getSingleOrNull()) !=
      null;

  /// Adds a rule: from [startMinute] (0 to 1439) the default is [slotId], until
  /// the next rule. Returns all rules.
  Future<List<MealSlotRule>> addMealSlotRule(int startMinute, int slotId) =>
      transaction(() async {
        _checkMinute(startMinute);
        if (await _ruleAt(startMinute)) {
          throw const MealSlotRefused(MealSlotProblem.minuteTaken);
        }
        await _activeSlot(slotId);
        await into(mealSlotRules).insert(
          MealSlotRulesCompanion.insert(
            startMinute: Value(startMinute),
            slotId: slotId,
          ),
        );
        return getMealSlotRules();
      });

  /// Moves the rule that starts at [startMinute] to [newStartMinute], points it
  /// at [slotId], or both. The 12:00 am rule cannot move. Returns all rules.
  Future<List<MealSlotRule>> changeMealSlotRule(
    int startMinute, {
    int? newStartMinute,
    int? slotId,
  }) => transaction(() async {
    if (!await _ruleAt(startMinute)) {
      throw const MealSlotRefused(MealSlotProblem.noSuchRule);
    }
    if (newStartMinute != null && newStartMinute != startMinute) {
      _checkMinute(newStartMinute);
      if (startMinute == 0) {
        throw const MealSlotRefused(MealSlotProblem.firstRule);
      }
      if (await _ruleAt(newStartMinute)) {
        throw const MealSlotRefused(MealSlotProblem.minuteTaken);
      }
    }
    if (slotId != null) await _activeSlot(slotId);
    await (update(
      mealSlotRules,
    )..where((r) => r.startMinute.equals(startMinute))).write(
      MealSlotRulesCompanion(
        startMinute: Value(newStartMinute ?? startMinute),
        slotId: slotId == null ? const Value.absent() : Value(slotId),
      ),
    );
    return getMealSlotRules();
  });

  /// Removes a rule; the one before it then runs longer. The 12:00 am rule
  /// cannot be removed. Returns the rules left.
  Future<List<MealSlotRule>> removeMealSlotRule(int startMinute) =>
      transaction(() async {
        if (startMinute == 0) {
          throw const MealSlotRefused(MealSlotProblem.firstRule);
        }
        if (!await _ruleAt(startMinute)) {
          throw const MealSlotRefused(MealSlotProblem.noSuchRule);
        }
        await (delete(
          mealSlotRules,
        )..where((r) => r.startMinute.equals(startMinute))).go();
        return getMealSlotRules();
      });
}

enum MealSlotProblem {
  /// The name is empty or only spaces.
  blankName,

  /// Another slot that is not archived has this name.
  nameTaken,

  /// No slot that is not archived has this id.
  noSuchSlot,

  /// It is the last slot that is not archived.
  lastSlot,

  /// A time outside 0 to 1439 minutes.
  badMinute,

  /// Another rule starts at this minute.
  minuteTaken,

  /// No rule starts at this minute.
  noSuchRule,

  /// The 12:00 am rule cannot be moved or removed.
  firstRule,
}

/// A meal slot write that was refused. Nothing was changed.
class MealSlotRefused implements Exception {
  const MealSlotRefused(this.problem);

  final MealSlotProblem problem;

  @override
  String toString() => 'MealSlotRefused(${problem.name})';
}

/// What archiving a slot did: the slots left, and what is needed to put it back
/// ([AppDatabase.restoreMealSlot]).
class ArchivedMealSlot {
  const ArchivedMealSlot({
    required this.slot,
    required this.order,
    required this.rules,
    required this.left,
  });

  /// The slot as it was.
  final MealSlot slot;

  /// The ids of the slots that were not archived, in order, before.
  final List<int> order;

  /// The time rules from just before.
  final List<MealSlotRule> rules;

  /// The slots left, in order.
  final List<MealSlot> left;
}

/// A slot and how many meals are in it.
class MealSlotUse {
  const MealSlotUse(this.slot, this.meals);

  final MealSlot slot;
  final int meals;
}

// Health sync (task 7.1). Off by default.
//
// These keys describe THIS PHONE, not the user's data, like `rest_alert`: a
// backup file must never switch sync on or carry a last-read time to another
// phone, so all of them are on [deviceOnlySettingKeys]. The two last-read times
// are also cleared by an import ([clearedOnImportSettingKeys]).

const healthSyncKey = 'health_sync';
const healthWeightsKey = 'health_weights';
const healthWorkoutsKey = 'health_workouts';
const healthWeightsLastReadKey = 'health_weights_last_read_ms';
const healthWorkoutsLastReadKey = 'health_workouts_last_read_ms';

/// The last-read time of each type, kept apart so that one type that could not
/// be read does not hold the other back.
const healthLastReadKeys = [
  healthWeightsLastReadKey,
  healthWorkoutsLastReadKey,
];

/// Every key above, for the device-only list.
const healthSettingKeys = [
  healthSyncKey,
  healthWeightsKey,
  healthWorkoutsKey,
  ...healthLastReadKeys,
];

/// The two things that are read from the health store.
enum HealthType { weights, workouts }

/// The sync switches and the time of the last successful read.
class HealthSettings {
  const HealthSettings({
    required this.on,
    required this.weights,
    required this.workouts,
    required this.weightsLastReadMs,
    required this.workoutsLastReadMs,
  });

  /// The master switch.
  final bool on;

  /// Read weigh-ins. On unless the user turned it off.
  final bool weights;

  /// Read workouts. On unless the user turned it off.
  final bool workouts;

  /// UTC milliseconds of the last successful read of each type, or null.
  final int? weightsLastReadMs;
  final int? workoutsLastReadMs;

  bool isOn(HealthType type) =>
      type == HealthType.weights ? weights : workouts;

  int? lastRead(HealthType type) =>
      type == HealthType.weights ? weightsLastReadMs : workoutsLastReadMs;
}

extension HealthSettingsData on AppDatabase {
  Future<void> _putSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<HealthSettings> getHealthSettings() async {
    final rows = {
      for (final r in await (select(
        settings,
      )..where((s) => s.key.isIn(healthSettingKeys))).get())
        r.key: r.value,
    };
    return HealthSettings(
      on: rows[healthSyncKey] == 'on',
      weights: rows[healthWeightsKey] != 'off',
      workouts: rows[healthWorkoutsKey] != 'off',
      weightsLastReadMs: int.tryParse(rows[healthWeightsLastReadKey] ?? ''),
      workoutsLastReadMs: int.tryParse(rows[healthWorkoutsLastReadKey] ?? ''),
    );
  }

  Stream<HealthSettings> watchHealthSettings() =>
      liveQuery(this, [settings], getHealthSettings);

  Future<void> setHealthOn(bool on) =>
      _putSetting(healthSyncKey, on ? 'on' : 'off');

  Future<void> setHealthWeights(bool on) =>
      _putSetting(healthWeightsKey, on ? 'on' : 'off');

  Future<void> setHealthWorkouts(bool on) =>
      _putSetting(healthWorkoutsKey, on ? 'on' : 'off');

  /// Null forgets the time, so the next read of that type goes back 30 days.
  Future<void> setHealthLastRead(HealthType type, int? utcMs) {
    final key = type == HealthType.weights
        ? healthWeightsLastReadKey
        : healthWorkoutsLastReadKey;
    return utcMs == null
        ? (delete(settings)..where((s) => s.key.equals(key))).go()
        : _putSetting(key, '$utcMs');
  }
}
