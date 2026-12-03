// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:daybook/clock.dart';
import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/export_import.dart';
import 'package:daybook/data/health_data.dart';
import 'package:daybook/data/met_table.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/data/weight_data.dart';
import 'package:daybook/platform/health_sync.dart';
import 'package:daybook/util/units.dart';
import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 7.1: the logic that reads weigh-ins and workouts from the health store
// into Daybook's own tables, tested with a fake store (no plugin).

const _cst = -360;
const _min = 60000;
const _day = 86400000;

/// A store the test controls. It records every call.
class FakeHealth extends HealthSync {
  FakeHealth({this.source = 'health_connect'});

  @override
  final String source;

  HealthAccess access = HealthAccess.granted;
  List<HealthWeight> weights = [];
  List<HealthWorkout> workouts = [];
  Object? readError;
  Object? weightsError;
  Object? workoutsError;
  Future<void>? gate;

  /// Runs inside each read, after the gate (a test uses it to leave the app).
  void Function()? during;
  final calls = <String>[];
  final windows = <(int, int)>[];

  @override
  Future<HealthAccess> requestAccess() async {
    calls.add('access');
    return access;
  }

  @override
  Future<List<HealthWeight>> readWeights(int fromUtcMs, int toUtcMs) async {
    calls.add('weights');
    windows.add((fromUtcMs, toUtcMs));
    await gate;
    during?.call();
    if (weightsError != null) throw weightsError!;
    if (readError != null) throw readError!;
    return weights;
  }

  @override
  Future<List<HealthWorkout>> readWorkouts(int fromUtcMs, int toUtcMs) async {
    calls.add('workouts');
    windows.add((fromUtcMs, toUtcMs));
    await gate;
    during?.call();
    if (workoutsError != null) throw workoutsError!;
    if (readError != null) throw readError!;
    return workouts;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MetTable table;
  late AppDatabase db;
  late FakeHealth store;
  late Now now;
  late HealthSyncer syncer;
  var front = true;

  setUpAll(() async => table = await MetTable.load());
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = FakeHealth();
    front = true;
    now = Now.fromLocal('2026-11-12', 12 * 60, _cst);
    syncer = HealthSyncer(
      db: db,
      store: store,
      clock: () => now,
      loadTable: () async => table,
      inFront: () => front,
    );
  });
  tearDown(() => db.close());

  int at(String date, int h, int m, [int offset = _cst]) =>
      Now.fromLocal(date, h * 60 + m, offset).utcMs;

  HealthWeight weigh(String id, double kg, int utcMs) =>
      HealthWeight(id: id, atUtcMs: utcMs, kg: kg);

  HealthWorkout work(
    String id, {
    String type = 'RUNNING',
    int? start,
    int minutes = 30,
    double? meters,
    double? kcal,
  }) {
    final s = start ?? at('2026-11-12', 8, 0);
    return HealthWorkout(
      id: id,
      startUtcMs: s,
      endUtcMs: s + minutes * _min,
      type: type,
      distanceMeters: meters,
      kcal: kcal,
    );
  }

  Future<List<WeightEntry>> allWeights() => db.select(db.weightEntries).get();
  Future<List<CardioSession>> allCardio() => db.select(db.cardioSessions).get();

  Future<void> clearLastReads() async {
    await db.setHealthLastRead(HealthType.weights, null);
    await db.setHealthLastRead(HealthType.workouts, null);
  }

  Future<void> turnOn() async {
    final r = await syncer.turnOn();
    expect(r.result, HealthResult.done);
  }

  group('off by default', () {
    test('with sync off nothing is asked of the store, at start or on resume',
        () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      expect((await syncer.readIfDue()).result, HealthResult.off);
      now = Now.fromLocal('2026-11-13', 9 * 60, _cst);
      expect((await syncer.readIfDue()).result, HealthResult.off);
      expect(store.calls, isEmpty);
      expect(await allWeights(), isEmpty);
      final s = await db.getHealthSettings();
      expect(s.on, isFalse);
      expect(s.weightsLastReadMs, isNull);
      expect(s.workoutsLastReadMs, isNull);
    });

    test('turning off stops all reading', () async {
      await turnOn();
      await syncer.turnOff();
      store.calls.clear();
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      expect((await syncer.readIfDue()).result, HealthResult.off);
      expect(store.calls, isEmpty);
      expect((await db.getHealthSettings()).on, isFalse);
    });
  });

  group('turning on', () {
    test('asks once, then reads the last 30 days', () async {
      await turnOn();
      expect(store.calls, ['access', 'weights', 'workouts']);
      for (final w in store.windows) {
        expect(w.$1, now.utcMs - 30 * _day);
        expect(w.$2, now.utcMs);
      }
      final s = await db.getHealthSettings();
      expect(s.on, isTrue);
      expect(s.weights, isTrue);
      expect(s.workouts, isTrue);
      expect(s.weightsLastReadMs, now.utcMs);
      expect(s.workoutsLastReadMs, now.utcMs);
    });

    test('a refused permission leaves sync off and reads nothing', () async {
      store.access = HealthAccess.refused;
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.denied);
      expect(store.calls, ['access']);
      expect((await db.getHealthSettings()).on, isFalse);
      expect((await db.getHealthSettings()).weightsLastReadMs, isNull);
    });

    test('a phone with no Health Connect leaves sync off', () async {
      store.access = HealthAccess.unavailable;
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.unavailable);
      expect((await db.getHealthSettings()).on, isFalse);
    });

    test('if the first read fails sync stays on and nothing is marked read',
        () async {
      store.readError = StateError('x');
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.failed);
      final s = await db.getHealthSettings();
      expect(s.on, isTrue);
      expect(s.weightsLastReadMs, isNull);
      expect(s.workoutsLastReadMs, isNull);
    });
  });

  group('the two switches', () {
    test('weigh-ins alone', () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      store.workouts = [work('s1')];
      await turnOn();
      store.calls.clear();
      await db.setHealthWorkouts(false);
      await clearLastReads();
      await syncer.readIfDue();
      expect(store.calls, ['weights']);
    });

    test('workouts alone', () async {
      await turnOn();
      store.calls.clear();
      await db.setHealthWeights(false);
      await clearLastReads();
      await syncer.readIfDue();
      expect(store.calls, ['workouts']);
    });

    test('with both off a read asks for nothing but still counts as a read',
        () async {
      await turnOn();
      await db.setHealthWeights(false);
      await db.setHealthWorkouts(false);
      await clearLastReads();
      store.calls.clear();
      expect((await syncer.readIfDue()).result, HealthResult.done);
      expect(store.calls, isEmpty);
    });

    test('a switch turned on later reads 30 days of that type only', () async {
      await turnOn();
      await db.setHealthWeights(false);
      store.calls.clear();
      store.windows.clear();
      now = Now.fromLocal('2026-11-20', 12 * 60, _cst);
      final r = await syncer.setReadWeights(true);
      expect(r.result, HealthResult.done);
      expect(store.calls, ['weights']);
      expect(store.windows.single.$1, now.utcMs - 30 * _day);
      expect((await db.getHealthSettings()).weights, isTrue);
    });

    test('a switch turned off just stops that type', () async {
      await turnOn();
      store.calls.clear();
      await syncer.setReadWorkouts(false);
      expect(store.calls, isEmpty);
      expect((await db.getHealthSettings()).workouts, isFalse);
    });
  });

  group('when it reads', () {
    test('later reads start at the last read minus seven days', () async {
      await turnOn();
      final first = now.utcMs;
      store.windows.clear();
      now = Now(utcMs: first + 10 * _min, offsetMinutes: _cst);
      expect((await syncer.readIfDue()).result, HealthResult.tooSoon);
      expect(store.windows, isEmpty);

      now = Now.fromLocal('2026-11-13', 9 * 60, _cst);
      expect((await syncer.readIfDue()).result, HealthResult.done);
      expect(store.windows.first.$1, first - 7 * _day);
      expect(store.windows.first.$2, now.utcMs);
      expect((await db.getHealthSettings()).weightsLastReadMs, now.utcMs);
      expect((await db.getHealthSettings()).workoutsLastReadMs, now.utcMs);
    });

    test('within 15 minutes of the last read it does not read again',
        () async {
      await turnOn();
      store.calls.clear();
      now = Now(utcMs: now.utcMs + 14 * _min, offsetMinutes: _cst);
      expect((await syncer.readIfDue()).result, HealthResult.tooSoon);
      now = Now(utcMs: now.utcMs + 2 * _min, offsetMinutes: _cst);
      expect((await syncer.readIfDue()).result, HealthResult.done);
    });

    test('at exactly 15 minutes it reads', () async {
      await turnOn();
      now = Now(utcMs: now.utcMs + 15 * _min - 1, offsetMinutes: _cst);
      expect((await syncer.readIfDue()).result, HealthResult.tooSoon);
      now = Now(utcMs: now.utcMs + 1, offsetMinutes: _cst);
      expect((await syncer.readIfDue()).result, HealthResult.done);
    });

    test('a failed read leaves the last read time and writes nothing',
        () async {
      await turnOn();
      final before = (await db.getHealthSettings()).weightsLastReadMs;
      store.weights = [weigh('w9', 80, at('2026-11-13', 7, 0))];
      store.readError = Exception('boom');
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final r = await syncer.readIfDue();
      expect(r.result, HealthResult.failed);
      expect((await db.getHealthSettings()).weightsLastReadMs, before);
      expect(await allWeights(), isEmpty);
    });

    test('a refused read (permission taken away) is reported as refused',
        () async {
      await turnOn();
      store.readError = const HealthStoreException(HealthFailure.denied);
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      expect((await syncer.readIfDue()).result, HealthResult.denied);
    });

    test('two reads cannot run at once', () async {
      await turnOn();
      final gate = Completer<void>();
      store.gate = gate.future;
      store.calls.clear();
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final first = syncer.readIfDue();
      await Future<void>.delayed(Duration.zero);
      final second = await syncer.readIfDue();
      expect(second.result, HealthResult.busy);
      gate.complete();
      expect((await first).result, HealthResult.done);
      expect(store.calls, ['weights', 'workouts']);
    });

    test('turning sync off while a read runs drops what it found', () async {
      await turnOn();
      final gate = Completer<void>();
      store.gate = gate.future;
      store.weights = [weigh('w1', 80, at('2026-11-13', 7, 0))];
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final read = syncer.readIfDue();
      await Future<void>.delayed(Duration.zero);
      await db.setHealthOn(false);
      gate.complete();
      expect((await read).result, HealthResult.off);
      expect(await allWeights(), isEmpty);
    });
  });

  group('one type turned off during a read', () {
    test('turning Read workouts off while workouts are read stores nothing '
        'for workouts and does not move its last read time', () async {
      await turnOn();
      final before = (await db.getHealthSettings()).workoutsLastReadMs;
      final gate = Completer<void>();
      store.gate = gate.future;
      store.workouts = [work('w1', start: at('2026-11-13', 7, 0))];
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final read = syncer.readIfDue();
      await Future<void>.delayed(Duration.zero);
      await syncer.setReadWorkouts(false);
      gate.complete();
      final r = await read;
      expect(r.workouts.result, HealthResult.off);
      expect(await allCardio(), isEmpty);
      expect((await db.getHealthSettings()).workoutsLastReadMs, before);
    });
  });

  group('weigh-ins turned off during a read', () {
    test('turning Read weigh-ins off while weigh-ins are read stores no '
        'weigh-ins, and workouts are still read and stored', () async {
      await turnOn();
      final before = (await db.getHealthSettings()).weightsLastReadMs;
      final gate = Completer<void>();
      store.gate = gate.future;
      store.weights = [weigh('w1', 80, at('2026-11-13', 7, 0))];
      store.workouts = [work('k1', start: at('2026-11-13', 8, 0))];
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final read = syncer.readIfDue();
      await Future<void>.delayed(Duration.zero);
      await syncer.setReadWeights(false);
      gate.complete();
      final r = await read;
      expect(r.weights.result, HealthResult.off);
      expect(await allWeights(), isEmpty);
      expect((await db.getHealthSettings()).weightsLastReadMs, before);
      // The other type went on: it was asked for, stored and timed.
      expect(r.workouts.result, HealthResult.done);
      expect(await allCardio(), hasLength(1));
      expect((await db.getHealthSettings()).workoutsLastReadMs, now.utcMs);
    });
  });

  group('weigh-ins', () {
    test('stored in kilograms exactly as given, with source and id', () async {
      const kg = 81.123456789012;
      store.weights = [weigh('abc-1', kg, at('2026-11-12', 7, 5))];
      await turnOn();
      final row = (await allWeights()).single;
      expect(row.weightKg, kg);
      expect(row.source, 'health_connect');
      expect(row.sourceId, 'abc-1');
      expect(row.measuredAtMs, at('2026-11-12', 7, 5));
      expect(row.tzOffsetMinutes, _cst);
      expect(row.localDate, '2026-11-12');
      expect(row.deletedAtMs, isNull);
    });

    test('Apple Health rows say apple_health', () async {
      store = FakeHealth(source: 'apple_health');
      syncer = HealthSyncer(
        db: db,
        store: store,
        clock: () => now,
        loadTable: () async => table,
      );
      store.weights = [weigh('uuid-1', 70, at('2026-11-12', 7, 0))];
      store.workouts = [work('uuid-2', type: 'YOGA')];
      await turnOn();
      expect((await allWeights()).single.source, 'apple_health');
      expect((await allCardio()).single.source, 'apple_health');
    });

    test('the local date is worked out in the phone offset, at midnight',
        () async {
      // 05:59:59 UTC is 23:59:59 the day before in UTC-6; 06:00:00 is midnight.
      final midnight = DateTime.utc(2026, 11, 12, 6).millisecondsSinceEpoch;
      store.weights = [
        weigh('a', 80, midnight - 1000),
        weigh('b', 81, midnight),
      ];
      await turnOn();
      final rows = {for (final r in await allWeights()) r.sourceId!: r};
      expect(rows['a']!.localDate, '2026-11-11');
      expect(rows['b']!.localDate, '2026-11-12');
    });

    test('a different offset gives a different date for the same instant',
        () async {
      final utc = DateTime.utc(2026, 11, 12, 20).millisecondsSinceEpoch;
      store.weights = [weigh('a', 80, utc)];
      now = Now(utcMs: DateTime.utc(2026, 11, 13).millisecondsSinceEpoch, offsetMinutes: 600);
      await turnOn();
      final row = (await allWeights()).single;
      expect(row.localDate, '2026-11-13'); // 20:00 UTC is 06:00 next day at +10
      expect(row.tzOffsetMinutes, 600);
    });

    test('a weight out of range is skipped, the edges are kept', () async {
      store.weights = [
        weigh('low', 22.6, at('2026-11-12', 7, 0)),
        weigh('edge-low', 22.7, at('2026-11-12', 7, 1)),
        weigh('edge-high', 453.6, at('2026-11-12', 7, 2)),
        weigh('high', 453.7, at('2026-11-12', 7, 3)),
        // The same limits as a typed weight: 50 and 1,000 lb are inside.
        weigh('lb50', lbToKg(50), at('2026-11-12', 7, 8)),
        weigh('lb1000', lbToKg(1000), at('2026-11-12', 7, 9)),
        weigh('lb49', lbToKg(49), at('2026-11-12', 7, 10)),
        weigh('lb1001', lbToKg(1001), at('2026-11-12', 7, 11)),
        weigh('nan', double.nan, at('2026-11-12', 7, 4)),
        weigh('inf', double.infinity, at('2026-11-12', 7, 5)),
        weigh('zero', 0, at('2026-11-12', 7, 6)),
        weigh('', 80, at('2026-11-12', 7, 7)),
      ];
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.done);
      expect(r.weightsAdded, 4);
      expect({for (final w in await allWeights()) w.sourceId}, {
        'edge-low',
        'edge-high',
        'lb50',
        'lb1000',
      });
    });
  });

  group('no duplicates, edits and deletes', () {
    setUp(() {
      store.weights = [weigh('w1', 80.5, at('2026-11-12', 7, 0))];
      store.workouts = [work('s1', meters: 5000)];
    });

    test('reading twice gives one row each', () async {
      await turnOn();
      now = Now.fromLocal('2026-11-12', 14 * 60, _cst);
      final r = await syncer.readIfDue();
      expect(r.result, HealthResult.done);
      expect(r.weightsAdded, 0);
      expect(r.workoutsAdded, 0);
      expect(await allWeights(), hasLength(1));
      expect(await allCardio(), hasLength(1));
    });

    test('a row the user edited is not overwritten', () async {
      await turnOn();
      final w = (await allWeights()).single;
      final edited = await db.editWeight(w.id, 79.0, UnitSystem.metric, now);
      final c = (await allCardio()).single;
      final editedCardio = await db.editCardio(
        c.id,
        table,
        CardioInput(
          activityCode: c.activityCode,
          durationSeconds: 45 * 60,
          distanceMeters: 7000,
          kcalOverride: 600,
        ),
      );
      now = Now.fromLocal('2026-11-12', 14 * 60, _cst);
      await syncer.readIfDue();
      final w2 = (await allWeights()).single;
      expect(w2.weightKg, edited.weightKg);
      expect(w2.updatedAtMs, edited.updatedAtMs);
      final c2 = (await allCardio()).single;
      expect(c2.durationSeconds, editedCardio.durationSeconds);
      expect(c2.kcalOverride, 600);
      expect(c2.distanceMeters, 7000);
    });

    test('a row the user deleted never comes back', () async {
      await turnOn();
      await db.deleteWeight((await allWeights()).single.id, now);
      await db.deleteCardio((await allCardio()).single.id, now);
      now = Now.fromLocal('2026-11-12', 14 * 60, _cst);
      await syncer.readIfDue();
      final w = await allWeights();
      expect(w, hasLength(1));
      expect(w.single.deletedAtMs, isNotNull);
      expect(await db.latestWeight(), isNull);
      final c = await allCardio();
      expect(c, hasLength(1));
      expect(c.single.deletedAtMs, isNotNull);
      expect(await db.cardioForDay('2026-11-12'), isEmpty);
    });

    test('the same id from another store is a different row', () async {
      await turnOn();
      await db.into(db.weightEntries).insert(
        WeightEntriesCompanion.insert(
          localDate: '2026-11-12',
          measuredAtMs: 1,
          tzOffsetMinutes: 0,
          weightKg: 70,
          source: const Value('apple_health'),
          sourceId: const Value('w1'),
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
      );
      expect(await allWeights(), hasLength(2));
    });
  });

  group('workouts', () {
    Future<void> weighIn(double kg, String date) =>
        db.saveWeight(kg, UnitSystem.metric, Now.fromLocal(date, 7 * 60, _cst)).then((_) {});

    test('platform calories are the session\'s own number, kcal_override',
        () async {
      await weighIn(80, '2026-11-10');
      store.workouts = [
        work('s1', type: 'STRENGTH_TRAINING', kcal: 250),
        work('s2', type: 'RUNNING', meters: 5000, kcal: 400),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['s1']!.kcalOverride, 250);
      expect(rows['s1']!.kcalEstimated, isNull);
      expect(rows['s1']!.effectiveKcal, 250);
      expect(rows['s2']!.kcalOverride, 400);
      expect(rows['s2']!.kcalEstimated, isNull);
      expect(rows['s2']!.effectiveKcal, 400);
    });

    test('a mappable type with a distance takes the band for the pace',
        () async {
      await weighIn(80, '2026-11-10');
      // 5 miles in 30 minutes is 10 mph.
      store.workouts = [work('s1', meters: milesToMeters(5))];
      await turnOn();
      final row = (await allCardio()).single;
      final running = table.groups.firstWhere((g) => g.name == 'Running');
      final band = running.bands.firstWhere(
        (b) => (b.minMph ?? 0) <= 10 && 10 <= (b.maxMph ?? 0),
      );
      expect(row.activityCode, band.code);
      expect(row.activityName, 'Running');
      expect(row.met, band.met);
      expect(row.kcalEstimated, closeTo(band.met * 80 * 0.5, 1e-9));
      expect(row.kcalOverride, isNull);
      expect(row.distanceMeters, milesToMeters(5));
      expect(row.durationSeconds, 1800);
      expect(row.source, 'health_connect');
      expect(row.sourceId, 's1');
      expect(row.localDate, '2026-11-12');
    });

    test('a mappable type with no distance takes the general entry',
        () async {
      await weighIn(80, '2026-11-10');
      store.workouts = [
        work('r', type: 'RUNNING'),
        work('w', type: 'WALKING', start: at('2026-11-12', 9, 0)),
        work('b', type: 'BIKING', start: at('2026-11-12', 10, 0)),
        work('t', type: 'WALKING_TREADMILL', start: at('2026-11-12', 11, 0)),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['r']!.activityCode, '12145');
      expect(rows['r']!.met, 10.5);
      expect(rows['r']!.kcalEstimated, closeTo(10.5 * 80 * 0.5, 1e-9));
      expect(rows['w']!.activityCode, '17190');
      expect(rows['w']!.activityName, 'Walking');
      expect(rows['b']!.activityCode, '01014');
      expect(rows['b']!.activityName, 'Bicycling');
      expect(rows['t']!.activityCode, '17190');
      expect(rows['r']!.distanceMeters, isNull);
    });

    test('the general entry is used even if the last Running session had '
        'another entry', () async {
      await weighIn(80, '2026-11-10');
      await db.saveCardio(
        table,
        CardioInput(
          activityCode: '12145',
          entryCode: table.groups.first.bands.last.code,
          durationSeconds: 600,
        ),
        Now.fromLocal('2026-11-11', 8 * 60, _cst),
      );
      store.workouts = [work('r')];
      await turnOn();
      final row = (await allCardio()).firstWhere((r) => r.sourceId == 'r');
      expect(row.activityCode, '12145');
    });

    test('an unmappable type has a plain name and no code, no MET, no '
        'calories', () async {
      await weighIn(80, '2026-11-10');
      store.workouts = [
        work('a', type: 'STRENGTH_TRAINING'),
        work('b', type: 'TRADITIONAL_STRENGTH_TRAINING', start: at('2026-11-12', 9, 0)),
        work('c', type: 'SWIMMING_POOL', start: at('2026-11-12', 10, 0)),
        work('d', type: 'OTHER', start: at('2026-11-12', 11, 0)),
        work('e', type: 'SOCIAL_DANCE', start: at('2026-11-12', 12, 0)),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['a']!.activityName, 'Strength training');
      expect(rows['b']!.activityName, 'Strength training');
      expect(rows['c']!.activityName, 'Swimming');
      expect(rows['d']!.activityName, 'Workout');
      expect(rows['e']!.activityName, 'Social dance');
      for (final r in rows.values) {
        expect(r.activityCode, isNull);
        expect(r.met, isNull);
        expect(r.kcalEstimated, isNull);
        expect(r.kcalOverride, isNull);
      }
    });

    test('with no weigh-in on or before the day the estimate is empty',
        () async {
      // A weigh-in after the session does not count.
      await weighIn(80, '2026-11-13');
      store.workouts = [work('r')];
      await turnOn();
      final row = (await allCardio()).single;
      expect(row.activityCode, '12145');
      expect(row.met, 10.5);
      expect(row.kcalEstimated, isNull);
    });

    test('the estimate uses a weigh-in read in the same run', () async {
      store.weights = [weigh('w1', 90, at('2026-11-12', 7, 0))];
      store.workouts = [work('r')];
      await turnOn();
      expect((await allCardio()).single.kcalEstimated,
          closeTo(10.5 * 90 * 0.5, 1e-9));
    });

    test('a session with a zero or negative length, or a negative or non-finite '
        'number, is skipped', () async {
      store.workouts = [
        work('neg-kcal', kcal: -1, start: at('2026-11-12', 6, 0)),
        work('neg-dist', meters: -5, start: at('2026-11-12', 6, 30)),
        work('nan-dist', meters: double.nan, start: at('2026-11-12', 6, 40)),
        work('inf-dist', meters: double.infinity, start: at('2026-11-12', 6, 42)),
        work('nan-kcal', kcal: double.nan, start: at('2026-11-12', 6, 44)),
        work('inf-kcal', kcal: double.infinity, start: at('2026-11-12', 6, 46)),
        work('negative-length', minutes: -5, start: at('2026-11-12', 6, 50)),
        work('ok', start: at('2026-11-12', 10, 0)),
      ];
      final r = await syncer.turnOn();
      expect(r.workoutsAdded, 1);
      expect((await allCardio()).single.sourceId, 'ok');
    });

    test('a session with no length or no id is skipped', () async {
      store.workouts = [
        work('zero', minutes: 0),
        work('', start: at('2026-11-12', 9, 0)),
        work('ok', start: at('2026-11-12', 10, 0)),
      ];
      final r = await syncer.turnOn();
      expect(r.workoutsAdded, 1);
      expect((await allCardio()).single.sourceId, 'ok');
    });

    test('a distance or calories of zero count as none', () async {
      store.workouts = [work('a', type: 'YOGA', meters: 0, kcal: 0)];
      await turnOn();
      final row = (await allCardio()).single;
      expect(row.distanceMeters, isNull);
      expect(row.kcalOverride, isNull);
    });

    test('the local date follows the start time in the phone offset',
        () async {
      final start = DateTime.utc(2026, 11, 12, 5, 30).millisecondsSinceEpoch;
      store.workouts = [work('late', start: start)];
      await turnOn();
      final row = (await allCardio()).single;
      expect(row.localDate, '2026-11-11');
      expect(row.startedAtMs, start);
      expect(row.tzOffsetMinutes, _cst);
    });

    test('the imported row can be opened and edited with the existing path',
        () async {
      store.workouts = [work('y', type: 'YOGA', kcal: 120)];
      await turnOn();
      final row = (await allCardio()).single;
      final edited = await db.editCardio(
        row.id,
        table,
        const CardioInput(durationSeconds: 3600, kcalOverride: 130),
      );
      expect(edited.activityName, 'Yoga');
      expect(edited.source, 'health_connect');
      expect(edited.sourceId, 'y');
      expect(edited.kcalOverride, 130);
    });
  });

  group('errors carry nothing from the store', () {
    test('a failure message with a weight in it never reaches the result',
        () async {
      await turnOn();
      store.readError = StateError('weight 81.123 id secret-uuid-77');
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final r = await syncer.readIfDue();
      expect(r.result, HealthResult.failed);
      final text = '${r.result} ${r.weightsAdded} ${r.workoutsAdded} $r';
      expect(text, isNot(contains('81.123')));
      expect(text, isNot(contains('secret')));
    });

    test('the store exception names only the kind', () {
      const e = HealthStoreException(HealthFailure.failed);
      expect(e.toString(), 'HealthStoreException(failed)');
    });
  });

  group('each type on its own', () {
    const denied = HealthStoreException(HealthFailure.denied);

    test('weigh-ins allowed, workouts denied: weigh-ins arrive and are timed',
        () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      store.workouts = [work('s1')];
      store.workoutsError = denied;
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.done);
      expect(r.weights.result, HealthResult.done);
      expect(r.weights.added, 1);
      expect(r.workouts.result, HealthResult.denied);
      expect(r.workouts.added, 0);
      expect(await allWeights(), hasLength(1));
      expect(await allCardio(), isEmpty);
      final s = await db.getHealthSettings();
      expect(s.on, isTrue);
      expect(s.weightsLastReadMs, now.utcMs);
      expect(s.workoutsLastReadMs, isNull);
    });

    test('workouts allowed, weigh-ins denied: workouts arrive and are timed',
        () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      store.workouts = [work('s1')];
      store.weightsError = denied;
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.done);
      expect(r.weights.result, HealthResult.denied);
      expect(r.workouts.result, HealthResult.done);
      expect(r.workouts.added, 1);
      expect(await allWeights(), isEmpty);
      expect(await allCardio(), hasLength(1));
      final s = await db.getHealthSettings();
      expect(s.weightsLastReadMs, isNull);
      expect(s.workoutsLastReadMs, now.utcMs);
    });

    test('a type that was denied is asked again, from 30 days back, later',
        () async {
      store.workoutsError = denied;
      await syncer.turnOn();
      final first = now.utcMs;
      store.workoutsError = null;
      store.workouts = [work('s1')];
      store.windows.clear();
      now = Now.fromLocal('2026-11-13', 9 * 60, _cst);
      final r = await syncer.readIfDue();
      expect(r.workouts.result, HealthResult.done);
      expect(r.workouts.added, 1);
      // Weigh-ins had a last read, workouts had none.
      expect(store.windows[0].$1, first - 7 * _day);
      expect(store.windows[1].$1, now.utcMs - 30 * _day);
    });

    test('a permission taken away between two reads stops only that type',
        () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      await turnOn();
      final first = now.utcMs;
      store.weights = [weigh('w2', 81, at('2026-11-13', 7, 0))];
      store.workoutsError = denied;
      now = Now.fromLocal('2026-11-13', 9 * 60, _cst);
      final r = await syncer.readIfDue();
      expect(r.weights.result, HealthResult.done);
      expect(r.workouts.result, HealthResult.denied);
      expect(await allWeights(), hasLength(2));
      final s = await db.getHealthSettings();
      expect(s.weightsLastReadMs, now.utcMs);
      expect(s.workoutsLastReadMs, first);
    });

    test('one type failing does not stop the other', () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      store.weightsError = StateError('x');
      store.workouts = [work('s1')];
      final r = await syncer.turnOn();
      expect(r.weights.result, HealthResult.failed);
      expect(r.workouts.result, HealthResult.done);
      expect(await allCardio(), hasLength(1));
    });

    test('both denied or failed gives that answer for the read as a whole',
        () async {
      store.readError = denied;
      var r = await syncer.turnOn();
      expect(r.result, HealthResult.denied);
      expect(r.weights.result, HealthResult.denied);
      expect(r.workouts.result, HealthResult.denied);
      store.readError = StateError('x');
      now = Now.fromLocal('2026-11-13', 9 * 60, _cst);
      r = await syncer.readIfDue();
      expect(r.result, HealthResult.failed);
    });

    test('a store with no Health Connect says unavailable for the type',
        () async {
      store.workoutsError = const HealthStoreException(HealthFailure.unavailable);
      final r = await syncer.turnOn();
      expect(r.workouts.result, HealthResult.unavailable);
      expect(r.weights.result, HealthResult.done);
    });

    test('a type that is switched off says off, and sync off says off for both',
        () async {
      await turnOn();
      await db.setHealthWorkouts(false);
      now = Now.fromLocal('2026-11-13', 9 * 60, _cst);
      var r = await syncer.readIfDue();
      expect(r.weights.result, HealthResult.done);
      expect(r.workouts.result, HealthResult.off);
      await syncer.turnOff();
      r = await syncer.readIfDue();
      expect(r.result, HealthResult.off);
      expect(r.weights.result, HealthResult.off);
      expect(r.workouts.result, HealthResult.off);
    });

    test('each type has its own 15 minute gap', () async {
      store.workoutsError = denied;
      await syncer.turnOn();
      store.workoutsError = null;
      store.calls.clear();
      // 10 minutes on: weigh-ins are too soon, workouts never had a read.
      now = Now(utcMs: now.utcMs + 10 * _min, offsetMinutes: _cst);
      final r = await syncer.readIfDue();
      expect(r.weights.result, HealthResult.tooSoon);
      expect(r.workouts.result, HealthResult.done);
      expect(store.calls, ['workouts']);
    });
  });

  group('one type\'s switch', () {
    test('turning it on reads 30 days of that type and times only that type',
        () async {
      await turnOn();
      final first = now.utcMs;
      await db.setHealthWeights(false);
      store.calls.clear();
      store.windows.clear();
      now = Now.fromLocal('2026-11-20', 12 * 60, _cst);
      final r = await syncer.setReadWeights(true);
      expect(r.weights.result, HealthResult.done);
      expect(r.workouts.result, HealthResult.notAsked);
      expect(store.calls, ['weights']);
      expect(store.windows.single.$1, now.utcMs - 30 * _day);
      final s = await db.getHealthSettings();
      expect(s.weightsLastReadMs, now.utcMs);
      expect(s.workoutsLastReadMs, first);
    });

    test('a switch turned on while a read runs is read when that read ends',
        () async {
      await turnOn();
      await db.setHealthWorkouts(false);
      final gate = Completer<void>();
      store.gate = gate.future;
      store.calls.clear();
      store.windows.clear();
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final running = syncer.readIfDue();
      await Future<void>.delayed(Duration.zero);
      final r = await syncer.setReadWorkouts(true);
      expect(r.result, HealthResult.busy);
      expect((await db.getHealthSettings()).workouts, isTrue);
      expect(store.calls, ['weights']);
      gate.complete();
      await running;
      expect(store.calls, ['weights', 'workouts']);
      expect(store.windows.last.$1, now.utcMs - 30 * _day);
      expect((await db.getHealthSettings()).workoutsLastReadMs, now.utcMs);
    });

    test('a second backfill while one runs is refused as busy', () async {
      await turnOn();
      final gate = Completer<void>();
      store.gate = gate.future;
      store.calls.clear();
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final first = syncer.setReadWeights(true);
      await Future<void>.delayed(Duration.zero);
      final second = await syncer.setReadWeights(true);
      expect(second.result, HealthResult.busy);
      expect(store.calls, ['weights']);
      gate.complete();
      expect((await first).result, HealthResult.done);
    });
  });

  group('the app must stay in front for a read', () {
    test('a read that goes to the background loses nothing and is not timed',
        () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      await turnOn();
      final last = (await db.getHealthSettings()).weightsLastReadMs!;
      store.weights = [weigh('w2', 81, at('2026-11-13', 7, 0))];
      store.windows.clear();
      store.during = () => front = false;
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      var r = await syncer.readIfDue();
      expect(r.weights.result, HealthResult.failed);
      expect(r.result, HealthResult.failed);
      expect(await allWeights(), hasLength(1));
      expect((await db.getHealthSettings()).weightsLastReadMs, last);
      expect((await db.getHealthSettings()).workoutsLastReadMs, last);

      // Back in front: the next read covers the same window and stores it.
      front = true;
      store.during = null;
      store.windows.clear();
      now = Now.fromLocal('2026-11-14', 9 * 60 + 30, _cst);
      r = await syncer.readIfDue();
      expect(r.weights.result, HealthResult.done);
      expect(store.windows.first.$1, last - 7 * _day);
      expect(await allWeights(), hasLength(2));
    });

    test('in the background nothing is asked of the store', () async {
      await turnOn();
      store.calls.clear();
      front = false;
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final r = await syncer.readIfDue();
      expect(r.result, HealthResult.failed);
      expect(store.calls, isEmpty);
    });
  });

  group('the clock', () {
    test('a last read in the future counts as no last read', () async {
      await turnOn();
      final future = now.utcMs + 3 * _day;
      await db.setHealthLastRead(HealthType.weights, future);
      await db.setHealthLastRead(HealthType.workouts, future);
      store.windows.clear();
      final r = await syncer.readIfDue();
      // Not "too soon", and never a window that starts after it ends.
      expect(r.result, HealthResult.done);
      expect(store.windows, hasLength(2));
      for (final w in store.windows) {
        expect(w.$1, now.utcMs - 30 * _day);
        expect(w.$1, lessThan(w.$2));
      }
      expect((await db.getHealthSettings()).weightsLastReadMs, now.utcMs);
    });
  });

  group('writing', () {
    // A trigger makes the second row of a read fail, so the write stops part
    // way through.
    Future<void> failOn(String table, String sourceId) => db.customStatement(
      'CREATE TRIGGER stop BEFORE INSERT ON $table '
      "WHEN NEW.source_id = '$sourceId' "
      "BEGIN SELECT RAISE(ABORT, 'stop'); END",
    );

    test('weigh-in rows and the last read time go in together', () async {
      await failOn('weight_entries', 'bad');
      store.weights = [
        weigh('ok', 80, at('2026-11-12', 7, 0)),
        weigh('bad', 81, at('2026-11-12', 7, 1)),
      ];
      final r = await syncer.turnOn();
      expect(r.weights.result, HealthResult.failed);
      expect(await allWeights(), isEmpty);
      expect((await db.getHealthSettings()).weightsLastReadMs, isNull);
    });

    test('workout rows and the last read time go in together', () async {
      await failOn('cardio_sessions', 'bad');
      store.workouts = [
        work('ok', start: at('2026-11-12', 8, 0)),
        work('bad', start: at('2026-11-12', 9, 0)),
      ];
      final r = await syncer.turnOn();
      expect(r.workouts.result, HealthResult.failed);
      expect(await allCardio(), isEmpty);
      expect((await db.getHealthSettings()).workoutsLastReadMs, isNull);
      // The other type was not held back.
      expect(r.weights.result, HealthResult.done);
      expect((await db.getHealthSettings()).weightsLastReadMs, now.utcMs);
    });
  });

  group('platform numbers that cannot be right', () {
    Future<void> weighIn80() => db
        .saveWeight(80, UnitSystem.metric, Now.fromLocal('2026-11-10', 7 * 60, _cst))
        .then((_) {});

    Future<CardioSession> one(HealthWorkout k) async {
      store.workouts = [k];
      await turnOn();
      return (await allCardio()).single;
    }

    test('calories at 25 MET for the weigh-in weight are kept', () async {
      await weighIn80();
      // 30 minutes at 80 kg: 25 x 80 x 0.5 = 1000.
      final row = await one(work('s', type: 'YOGA', kcal: 1000));
      expect(row.kcalOverride, 1000);
    });

    test('calories above 25 MET are ignored, and a mapped type is estimated',
        () async {
      await weighIn80();
      final row = await one(work('s', type: 'RUNNING', kcal: 1000.5));
      expect(row.kcalOverride, isNull);
      expect(row.kcalEstimated, closeTo(10.5 * 80 * 0.5, 1e-9));
    });

    test('calories above 25 MET on an unmapped type leave it with none',
        () async {
      await weighIn80();
      final row = await one(work('s', type: 'YOGA', kcal: 1000.5));
      expect(row.kcalOverride, isNull);
      expect(row.kcalEstimated, isNull);
      expect(row.effectiveKcal, isNull);
    });

    test('the weigh-in used is the one on or before the day of the session',
        () async {
      // 100 kg from 2026-11-12 raises the limit to 1250. The session is that day.
      await db.saveWeight(
        100,
        UnitSystem.metric,
        Now.fromLocal('2026-11-12', 6 * 60, _cst),
      );
      final row = await one(work('s', type: 'YOGA', kcal: 1250));
      expect(row.kcalOverride, 1250);
    });

    test('with no weigh-in the limit is 40 kcal a minute', () async {
      final kept = await one(work('a', type: 'YOGA', kcal: 1200));
      expect(kept.kcalOverride, 1200);
    });

    test('with no weigh-in, more than 40 kcal a minute is ignored', () async {
      final row = await one(work('a', type: 'YOGA', kcal: 1201));
      expect(row.kcalOverride, isNull);
    });

    test('a running pace of 40 mph is kept, above it the distance is ignored',
        () async {
      // 30 minutes: 19.95 miles is 39.9 mph, 20.05 miles is 40.1 mph.
      store.workouts = [
        work('ok', meters: milesToMeters(19.95), start: at('2026-11-12', 8, 0)),
        work('fast', meters: milesToMeters(20.05), start: at('2026-11-12', 9, 0)),
        work(
          'walk',
          type: 'WALKING',
          meters: milesToMeters(20.05),
          start: at('2026-11-12', 10, 0),
        ),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['ok']!.distanceMeters, milesToMeters(19.95));
      expect(rows['fast']!.distanceMeters, isNull);
      expect(rows['walk']!.distanceMeters, isNull);
      // With the distance gone the session takes the general entry.
      expect(rows['fast']!.activityCode, '12145');
    });

    test('a walking pace of 12 mph is kept, above it the distance is ignored',
        () async {
      // 30 minutes: 5.95 miles is 11.9 mph, 6.05 miles is 12.1 mph. A run of
      // 6.05 miles keeps its distance.
      store.workouts = [
        work('ok', type: 'WALKING', meters: milesToMeters(5.95),
            start: at('2026-11-12', 8, 0)),
        work('car', type: 'WALKING', meters: milesToMeters(6.05),
            start: at('2026-11-12', 9, 0)),
        work('run', meters: milesToMeters(6.05), start: at('2026-11-12', 10, 0)),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['ok']!.distanceMeters, milesToMeters(5.95));
      expect(rows['car']!.distanceMeters, isNull);
      expect(rows['run']!.distanceMeters, milesToMeters(6.05));
    });

    test('a bicycling pace of 80 mph is kept, above it the distance is ignored',
        () async {
      store.workouts = [
        work(
          'ok',
          type: 'BIKING',
          meters: milesToMeters(39.9),
          start: at('2026-11-12', 8, 0),
        ),
        work(
          'fast',
          type: 'BIKING',
          meters: milesToMeters(40.1),
          start: at('2026-11-12', 9, 0),
        ),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['ok']!.distanceMeters, milesToMeters(39.9));
      expect(rows['fast']!.distanceMeters, isNull);
    });
  });

  group('session lengths', () {
    test('seconds that are not whole minutes are kept, milliseconds rounded '
        'to the nearest second', () async {
      final s = at('2026-11-12', 8, 0);
      store.workouts = [
        // 90.4 s -> 90 s.
        HealthWorkout(id: 'a', startUtcMs: s, endUtcMs: s + 90400, type: 'YOGA'),
        // 90.5 s -> 91 s (half rounds up).
        HealthWorkout(
          id: 'b',
          startUtcMs: s + _min * 5,
          endUtcMs: s + _min * 5 + 90500,
          type: 'YOGA',
        ),
        // 0.4 s -> 0 s: no length, skipped.
        HealthWorkout(
          id: 'c',
          startUtcMs: s + _min * 9,
          endUtcMs: s + _min * 9 + 400,
          type: 'YOGA',
        ),
      ];
      await turnOn();
      final rows = {for (final r in await allCardio()) r.sourceId!: r};
      expect(rows['a']!.durationSeconds, 90);
      expect(rows['b']!.durationSeconds, 91);
      expect(rows.containsKey('c'), isFalse);
    });
  });

  group('a backup never carries the health settings of this phone', () {
    Future<List<int>> backupWithSyncOn() async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await other.setHealthOn(true);
      await other.setHealthWeights(false);
      await other.setHealthLastRead(HealthType.weights, 5);
      await other.setHealthLastRead(HealthType.workouts, 6);
      return exportArchive(other, now: DateTime.utc(2026, 11, 12), appVersion: '1.0.0');
    }

    test('a file with sync on does not switch it on here', () async {
      final bytes = await backupWithSyncOn();
      await importArchive(db, bytes);
      final s = await db.getHealthSettings();
      expect(s.on, isFalse);
      expect(s.weights, isTrue);
    });

    test('the sync of this phone stays on and its switches stay as they were',
        () async {
      final bytes = await backupWithSyncOn();
      await db.setHealthOn(true);
      await db.setHealthWorkouts(false);
      await importArchive(db, bytes);
      final s = await db.getHealthSettings();
      expect(s.on, isTrue);
      expect(s.weights, isTrue);
      expect(s.workouts, isFalse);
    });

    test('an import clears the last read times and keeps the switches, so '
        'the next read goes back 30 days', () async {
      final bytes = await backupWithSyncOn();
      await turnOn();
      final yesterday = now.utcMs - _day;
      await db.setHealthLastRead(HealthType.weights, yesterday);
      await db.setHealthLastRead(HealthType.workouts, yesterday);
      await importArchive(db, bytes);
      final s = await db.getHealthSettings();
      expect(s.on, isTrue);
      // Neither this phone's times nor the file's (5 and 6) are there.
      expect(s.weightsLastReadMs, isNull);
      expect(s.workoutsLastReadMs, isNull);
      store.windows.clear();
      now = Now(utcMs: now.utcMs + 20 * _min, offsetMinutes: _cst);
      expect((await syncer.readIfDue()).result, HealthResult.done);
      expect(store.windows, hasLength(2));
      for (final w in store.windows) {
        expect(w.$1, now.utcMs - 30 * _day);
      }
    });

    test('an import does not wait for a read that is running; that read '
        'stores nothing and sets no time when it ends, a read asked for '
        'meanwhile is refused, and the next read goes back 30 days', () async {
      final bytes = await backupWithSyncOn();
      await turnOn();
      final gate = Completer<void>();
      store.gate = gate.future;
      store.weights = [weigh('w9', 80, at('2026-11-14', 7, 0))];
      now = Now.fromLocal('2026-11-14', 9 * 60, _cst);
      final running = syncer.readIfDue();
      await Future<void>.delayed(Duration.zero);
      HealthResult? asked;
      // The read is still held at the store, and the import goes ahead.
      await syncer.holdingReads(() async {
        asked = (await syncer.readIfDue()).result;
        await importArchive(db, bytes);
      });
      expect(asked, HealthResult.busy);
      // Released after the import: it writes nothing.
      gate.complete();
      expect((await running).weights.result, HealthResult.busy);
      final s = await db.getHealthSettings();
      expect(s.weightsLastReadMs, isNull);
      expect(s.workoutsLastReadMs, isNull);
      final rows = await db
          .customSelect(
            'SELECT COUNT(*) AS n FROM weight_entries WHERE source_id = ?',
            variables: [Variable<String>('w9')],
          )
          .getSingle();
      expect(rows.read<int>('n'), 0);
      // Reads work again, and go back 30 days.
      store.gate = null;
      store.windows.clear();
      now = Now.fromLocal('2026-11-14', 10 * 60, _cst);
      expect((await syncer.readIfDue()).result, HealthResult.done);
      expect(store.windows, hasLength(2));
      for (final w in store.windows) {
        expect(w.$1, now.utcMs - 30 * _day);
      }
    });

    test('rows the file holds as deleted stay deleted when the month is read '
        'again', () async {
      store.weights = [weigh('w1', 80, at('2026-11-12', 7, 0))];
      await turnOn();
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await other.setHealthOn(true);
      await other.customStatement(
        'INSERT INTO weight_entries (local_date, measured_at_ms, '
        'tz_offset_minutes, weight_kg, source, source_id, created_at_ms, '
        'updated_at_ms, deleted_at_ms) VALUES '
        "('2026-11-12', ${at('2026-11-12', 7, 0)}, $_cst, 80, "
        "'health_connect', 'w1', 1, 1, 2)",
      );
      final bytes = await exportArchive(
        other,
        now: DateTime.utc(2026, 11, 12),
        appVersion: '1.0.0',
      );
      await importArchive(db, bytes);
      now = Now(utcMs: now.utcMs + 20 * _min, offsetMinutes: _cst);
      await syncer.readIfDue();
      final rows = await allWeights();
      expect(rows, hasLength(1));
      expect(rows.single.deletedAtMs, isNotNull);
    });
  });
}
