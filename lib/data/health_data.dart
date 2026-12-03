// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:drift/drift.dart';

import '../clock.dart';
import '../platform/health_sync.dart';
import '../util/units.dart';
import 'cardio_data.dart';
import 'database.dart';
import 'goal_data.dart';
import 'met_table.dart';
import 'settings_data.dart';

// Optional health sync (task 7.1). When the user turns it on, Daybook READS
// weigh-ins and workouts from Health Connect or Apple Health into its own
// tables. It never writes to the health store and sends nothing anywhere.
//
// Off is off: with the master switch off, nothing in this file calls the
// store (not at start, not on resume, not to check anything).
//
// No text from a record (a weight, an id, a type) goes into a result, an
// exception message or a log.

/// How far back the first read of a type goes.
const healthFirstReadDays = 30;

/// A read starts this long before that type's last successful read. Health
/// apps and watches often write a record some days after it happened (a watch
/// that syncs rarely, a scale app that uploads later), so a record dated before
/// the last read may not have existed yet at that read. Reading a record twice
/// costs nothing: (source, source id) is unique and the second copy is ignored.
const healthOverlap = Duration(days: 7);

/// The app comes to the front often. A type is skipped if it was read less than
/// this long ago. Nothing is lost: the next read starts at the last read minus
/// [healthOverlap].
const healthMinGap = Duration(minutes: 15);

// Platform calories and distances that cannot be right are not trusted. Android
// adds up every app's calorie records inside a session's time window, so a
// number can be doubled or worse.
const _maxMetForCalories = 25.0;
const _maxKcalPerMinuteWithoutWeight = 40.0;
const _maxMphRunning = 40.0;
// A car trip logged as a walk must not get the fastest walking band.
const _maxMphWalking = 12.0;
const _maxMphBicycling = 80.0;

/// What a read, or one type in a read, did.
enum HealthResult {
  /// Read, and that type's last read time moved on.
  done,

  /// Sync (or that type's switch) is off, so the store was not asked anything.
  off,

  /// Read too recently; skipped.
  tooSoon,

  /// Another read is running. (A type switched on during a read is read when
  /// that read ends.)
  busy,

  /// The user refused permission, or took it away.
  denied,

  /// No Health Connect on this phone, or it needs an update.
  unavailable,

  /// Something went wrong, or the app left the front during the read. The last
  /// read time is unchanged.
  failed,

  /// This read was not about that type.
  notAsked,
}

/// What a read did for one type. Carries a count only.
class HealthTypeResult {
  const HealthTypeResult(this.result, [this.added = 0]);

  final HealthResult result;

  /// Rows added. Zero unless [result] is [HealthResult.done].
  final int added;

  @override
  String toString() => 'HealthTypeResult(${result.name}, $added)';
}

/// What a read did: [result] for the read as a whole, and one result for each
/// type, which is what a screen shows. Carries counts only.
class HealthReadResult {
  const HealthReadResult(
    this.result, {
    this.weights = const HealthTypeResult(HealthResult.notAsked),
    this.workouts = const HealthTypeResult(HealthResult.notAsked),
  });

  /// The same answer for both types (off, busy, denied, unavailable, failed).
  HealthReadResult.all(HealthResult r)
    : result = r,
      weights = HealthTypeResult(r),
      workouts = HealthTypeResult(r);

  final HealthResult result;
  final HealthTypeResult weights;
  final HealthTypeResult workouts;

  int get weightsAdded => weights.added;
  int get workoutsAdded => workouts.added;

  @override
  String toString() =>
      'HealthReadResult(${result.name}, $weights, $workouts)';
}

/// Turns sync on and off and does the reading. One per app.
///
/// Reads happen when sync is turned on (last 30 days of both types), at app
/// start and when the app comes back to the front ([readIfDue]), and when a
/// type's switch is turned on ([setReadWeights], [setReadWorkouts]: 30 days of
/// that type). Never two at once. Each type is read, stored and timed on its
/// own, so one that is denied or fails does not hold the other back.
class HealthSyncer {
  HealthSyncer({
    required this.db,
    required this.store,
    required this.clock,
    this.loadTable,
    this.inFront = _always,
  });

  final AppDatabase db;
  final HealthSync store;
  final Clock clock;

  /// The Compendium table, loaded only when a session needs it. Left out, the
  /// bundled one.
  final Future<MetTable> Function()? loadTable;

  /// Whether the app is in front. A read counts only if it was in front before
  /// and after it: on Android a read that the phone cut off in the background
  /// comes back as an empty list, which must not move a last read time.
  final bool Function() inFront;

  static bool _always() => true;

  var _running = false;

  // True while [holdingReads] runs its work: no read starts meanwhile.
  var _held = false;

  // Raised when [holdingReads] begins. A read that began before that never
  // writes: what it read belongs to the data that is being replaced.
  var _epoch = 0;

  // The epoch when the running read (all its types, and the refills queued
  // behind it) began.
  var _readEpoch = 0;

  // Types switched on while a read was running. They are read, 30 days each,
  // when that read ends.
  final _queued = <HealthType>{};

  /// Asks the phone for permission, and if it is given turns sync on and reads
  /// the last 30 days of both types. If it is refused sync stays off and the
  /// result says so. If a type cannot be read (the user allowed only some of
  /// it) or the read fails, sync stays on and that type's result says why; its
  /// last read time stays empty, so the next start tries again.
  Future<HealthReadResult> turnOn() => _exclusive(() async {
    final access = await store.requestAccess();
    if (access == HealthAccess.refused) {
      return HealthReadResult.all(HealthResult.denied);
    }
    if (access == HealthAccess.unavailable) {
      return HealthReadResult.all(HealthResult.unavailable);
    }
    await db.setHealthOn(true);
    for (final t in HealthType.values) {
      await db.setHealthLastRead(t, null);
    }
    return _read(HealthType.values, force: true, thirtyDays: true);
  });

  Future<void> turnOff() => db.setHealthOn(false);

  /// Switches weigh-in reading. Turning it on reads 30 days of weigh-ins now,
  /// so the days it was off are filled in. Busy if a read is running: the 30
  /// days are then read as soon as that read ends.
  Future<HealthReadResult> setReadWeights(bool on) =>
      _setRead(HealthType.weights, on);

  Future<HealthReadResult> setReadWorkouts(bool on) =>
      _setRead(HealthType.workouts, on);

  Future<HealthReadResult> _setRead(HealthType type, bool on) async {
    if (type == HealthType.weights) {
      await db.setHealthWeights(on);
    } else {
      await db.setHealthWorkouts(on);
    }
    if (!on) return const HealthReadResult(HealthResult.done);
    if (_held) return HealthReadResult.all(HealthResult.busy);
    if (_running) {
      _queued.add(type);
      return HealthReadResult.all(HealthResult.busy);
    }
    return _exclusive(
      () => _read([type], force: true, thirtyDays: true),
    );
  }

  /// At app start and on resume: reads what is due, if sync is on.
  Future<HealthReadResult> readIfDue() {
    if (_running || _held) {
      return Future.value(HealthReadResult.all(HealthResult.busy));
    }
    return _exclusive(() => _read(HealthType.values, force: false));
  }

  Future<HealthReadResult> _exclusive(
    Future<HealthReadResult> Function() body,
  ) async {
    if (_running || _held) return HealthReadResult.all(HealthResult.busy);
    _running = true;
    _readEpoch = _epoch;
    try {
      final result = await body();
      while (_queued.isNotEmpty) {
        final types = HealthType.values.where(_queued.contains).toList();
        _queued.clear();
        await _read(types, force: true, thirtyDays: true);
      }
      return result;
    } catch (_) {
      return HealthReadResult.all(HealthResult.failed);
    } finally {
      _running = false;
    }
  }

  /// Runs [work] with health reads held. It does not wait for a read that is
  /// running: that read writes nothing when it ends (it began before the hold)
  /// and reports busy. A read asked for meanwhile is refused as busy. An
  /// import wraps itself in this, so no read writes into the new data or sets
  /// a last read time the import just cleared, and a health store call that
  /// never returns cannot block it.
  Future<T> holdingReads<T>(Future<T> Function() work) async {
    if (_held) throw StateError('Health reads are already held.');
    _held = true;
    _epoch++;
    try {
      return await work();
    } finally {
      _held = false;
    }
  }

  /// Reads each of [types] that is switched on and due, one after the other,
  /// weigh-ins first (a session's calorie estimate uses the weigh-in).
  Future<HealthReadResult> _read(
    List<HealthType> types, {
    required bool force,
    bool thirtyDays = false,
  }) async {
    final s = await db.getHealthSettings();
    if (!s.on) return HealthReadResult.all(HealthResult.off);
    final now = clock();
    final parts = <HealthType, HealthTypeResult>{};
    for (final t in HealthType.values) {
      if (!types.contains(t)) {
        parts[t] = const HealthTypeResult(HealthResult.notAsked);
      } else if (!s.isOn(t)) {
        parts[t] = const HealthTypeResult(HealthResult.off);
      } else {
        parts[t] = await _readType(
          t,
          s.lastRead(t),
          now,
          force: force,
          thirtyDays: thirtyDays,
        );
        // Sync was turned off during the read: stop, ask for nothing more.
        // (Only that type's own switch: the next type is still read.)
        if (parts[t]!.result == HealthResult.off &&
            !(await db.getHealthSettings()).on) {
          return HealthReadResult.all(HealthResult.off);
        }
      }
    }
    final weights = parts[HealthType.weights]!;
    final workouts = parts[HealthType.workouts]!;
    return HealthReadResult(
      _overall([weights, workouts]),
      weights: weights,
      workouts: workouts,
    );
  }

  static HealthResult _overall(List<HealthTypeResult> parts) {
    final asked = [
      for (final p in parts)
        if (const {
          HealthResult.done,
          HealthResult.denied,
          HealthResult.unavailable,
          HealthResult.failed,
        }.contains(p.result))
          p.result,
    ];
    if (asked.isEmpty) {
      return parts.any((p) => p.result == HealthResult.tooSoon)
          ? HealthResult.tooSoon
          : HealthResult.done;
    }
    return asked.contains(HealthResult.done) ? HealthResult.done : asked.first;
  }

  Future<HealthTypeResult> _readType(
    HealthType type,
    int? lastRead,
    Now now, {
    required bool force,
    required bool thirtyDays,
  }) async {
    // A last read time after now means the clock was wrong and has been
    // corrected: it counts as no last read.
    final last = lastRead != null && lastRead <= now.utcMs ? lastRead : null;
    if (!force &&
        last != null &&
        now.utcMs - last < healthMinGap.inMilliseconds) {
      return const HealthTypeResult(HealthResult.tooSoon);
    }
    final first =
        now.utcMs - const Duration(days: healthFirstReadDays).inMilliseconds;
    final from = thirtyDays || last == null
        ? first
        : last - healthOverlap.inMilliseconds;

    final epoch = _readEpoch;

    // The app must stay in front for the whole read. The store is only ever
    // read. Daybook never writes to it, so a record found here can never be
    // one of Daybook's own entries coming back.
    if (!inFront()) return const HealthTypeResult(HealthResult.failed);
    final List<HealthWeight> w;
    final List<HealthWorkout> k;
    try {
      if (type == HealthType.weights) {
        w = await store.readWeights(from, now.utcMs);
        k = const [];
      } else {
        w = const [];
        k = await store.readWorkouts(from, now.utcMs);
      }
    } on HealthStoreException catch (e) {
      return HealthTypeResult(switch (e.failure) {
        HealthFailure.denied => HealthResult.denied,
        HealthFailure.unavailable => HealthResult.unavailable,
        HealthFailure.failed => HealthResult.failed,
      });
    } catch (_) {
      return const HealthTypeResult(HealthResult.failed);
    }
    if (!inFront()) return const HealthTypeResult(HealthResult.failed);
    // Sync or this type turned off while the store was being read: drop what
    // was found.
    final after = await db.getHealthSettings();
    if (!after.on || !after.isOn(type)) {
      return const HealthTypeResult(HealthResult.off);
    }

    // The rows and the last read time go in together, so a write that fails
    // part way leaves both as they were. The time is the one the read began,
    // so a record that arrived during it is covered next time.
    var added = 0;
    try {
      await db.transaction(() async {
        // A hold began during or after the read: write nothing.
        if (_held || _epoch != epoch) throw const _HeldDuringRead();
        if (type == HealthType.weights) {
          added = await _importWeights(w, now.offsetMinutes, now.utcMs);
        } else {
          final table = k.isEmpty
              ? null
              : await (loadTable ?? MetTable.load)();
          added = await _importWorkouts(
            k,
            table,
            now.offsetMinutes,
            now.utcMs,
          );
        }
        await db.setHealthLastRead(type, now.utcMs);
      });
    } on _HeldDuringRead {
      return const HealthTypeResult(HealthResult.busy);
    } catch (_) {
      return const HealthTypeResult(HealthResult.failed);
    }
    return HealthTypeResult(HealthResult.done, added);
  }

  Future<int> _countWeights() async {
    final n = countAll();
    final row =
        await (db.selectOnly(db.weightEntries)
              ..addColumns([n])
              ..where(db.weightEntries.source.equals(store.source)))
            .getSingle();
    return row.read(n)!;
  }

  Future<int> _countCardio() async {
    final n = countAll();
    final row =
        await (db.selectOnly(db.cardioSessions)
              ..addColumns([n])
              ..where(db.cardioSessions.source.equals(store.source)))
            .getSingle();
    return row.read(n)!;
  }

  Future<int> _importWeights(
    List<HealthWeight> items,
    int offsetMinutes,
    int nowMs,
  ) async {
    if (items.isEmpty) return 0;
    final before = await _countWeights();
    for (final w in items) {
      // The same limits as a typed weigh-in (the value rounded to a tenth,
      // checked in the unit it is in), so a backup of these rows can always be
      // imported. The stored number is not rounded.
      if (w.id.isEmpty ||
          !w.kg.isFinite ||
          !weightInRange(roundToTenth(w.kg), UnitSystem.metric)) {
        continue;
      }
      final at = Now(utcMs: w.atUtcMs, offsetMinutes: offsetMinutes);
      await db
          .into(db.weightEntries)
          .insert(
            WeightEntriesCompanion.insert(
              localDate: at.localDate,
              measuredAtMs: w.atUtcMs,
              tzOffsetMinutes: offsetMinutes,
              weightKg: w.kg,
              source: Value(store.source),
              sourceId: Value(w.id),
              createdAtMs: nowMs,
              updatedAtMs: nowMs,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    return await _countWeights() - before;
  }

  Future<int> _importWorkouts(
    List<HealthWorkout> items,
    MetTable? table,
    int offsetMinutes,
    int nowMs,
  ) async {
    if (items.isEmpty) return 0;
    final before = await _countCardio();
    for (final k in items) {
      final seconds = ((k.endUtcMs - k.startUtcMs) / 1000).round();
      final meters = k.distanceMeters;
      final kcal = k.kcal;
      // Skipped, as a typed session would be refused: no length, or a number
      // that is negative or not a number.
      if (k.id.isEmpty ||
          seconds <= 0 ||
          (meters != null && !(meters.isFinite && meters >= 0)) ||
          (kcal != null && !(kcal.isFinite && kcal >= 0))) {
        continue;
      }
      // The session length is whole seconds: milliseconds are rounded to the
      // nearest second (500 ms up), so a session of 90.4 s is stored as 90 s.
      var distance = meters == null || meters == 0 ? null : meters;
      // The platform's total for the session, if it gave one.
      var own = kcal == null || kcal == 0 ? null : kcal;
      final at = Now(utcMs: k.startUtcMs, offsetMinutes: offsetMinutes);
      final group = table == null ? null : _groupOf(table, k.type);

      // A distance that means a speed nobody can reach is not trusted.
      if (group != null && distance != null) {
        final limit = switch (group.name) {
          'Bicycling' => _maxMphBicycling,
          'Walking' => _maxMphWalking,
          _ => _maxMphRunning,
        };
        if (metersToMiles(distance) / (seconds / 3600) > limit) {
          distance = null;
        }
      }
      // Calories above 25 MET for the user's weight (or above 40 kcal a minute
      // when there is no weigh-in) are not trusted either: the session then
      // has none, and gets the estimate if its type maps.
      if (own != null) {
        final weight = await db.weightOnOrBefore(at.localDate);
        final limit = weight == null
            ? _maxKcalPerMinuteWithoutWeight * seconds / 60
            : _maxMetForCalories * weight.weightKg * seconds / 3600;
        if (own > limit) own = null;
      }

      String name;
      String? code;
      double? met;
      double? estimate;
      if (group != null) {
        // Running, Walking, Bicycling: the band for the pace when there is a
        // distance, else the group's general entry.
        final p = await db.cardioPreview(
          table!,
          activityCode: group.general.code,
          entryCode: distance == null ? group.general.code : null,
          durationSeconds: seconds,
          distanceMeters: distance,
          localDate: at.localDate,
        );
        name = group.name;
        code = p.entry.code;
        met = p.entry.met;
        // The device's own number wins; the guess is made only without it.
        estimate = own == null ? p.kcal : null;
      } else {
        name = _plainName(k.type);
      }
      await db
          .into(db.cardioSessions)
          .insert(
            CardioSessionsCompanion.insert(
              localDate: at.localDate,
              startedAtMs: k.startUtcMs,
              tzOffsetMinutes: offsetMinutes,
              activityCode: Value(code),
              activityName: name,
              met: Value(met),
              durationSeconds: seconds,
              distanceMeters: Value(distance),
              // The platform's total is kept as the session's own number,
              // not as an estimate: it was measured by the device, and the
              // estimate is what Daybook works out again when the session is
              // edited. The screen shows it as the number that counts.
              kcalOverride: Value(own),
              kcalEstimated: Value(estimate),
              source: Value(store.source),
              sourceId: Value(k.id),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    return await _countCardio() - before;
  }
}

/// The type names (as the health plugin spells them) of the three groups.
const _groupTypes = {
  'RUNNING': 'Running',
  'RUNNING_TREADMILL': 'Running',
  'WALKING': 'Walking',
  'WALKING_TREADMILL': 'Walking',
  'BIKING': 'Bicycling',
  'BIKING_STATIONARY': 'Bicycling',
};

MetGroup? _groupOf(MetTable table, String type) {
  final name = _groupTypes[type];
  if (name == null) return null;
  for (final g in table.groups) {
    if (g.name == name) return g;
  }
  return null;
}

/// Names that are not just the type name in words.
const _names = {
  'STRENGTH_TRAINING': 'Strength training',
  'TRADITIONAL_STRENGTH_TRAINING': 'Strength training',
  'FUNCTIONAL_STRENGTH_TRAINING': 'Strength training',
  'SWIMMING_POOL': 'Swimming',
  'SWIMMING_OPEN_WATER': 'Swimming',
  'ROWING_MACHINE': 'Rowing',
  'STAIR_CLIMBING_MACHINE': 'Stair climbing',
  'STAIRS': 'Stair climbing',
  'HIGH_INTENSITY_INTERVAL_TRAINING': 'High intensity interval training',
  'OTHER': 'Workout',
};

/// "SOCIAL_DANCE" becomes "Social dance". Naming only.
String _plainName(String type) {
  final fixed = _names[type];
  if (fixed != null) return fixed;
  if (type.isEmpty) return 'Workout';
  final words = type.toLowerCase().replaceAll('_', ' ');
  return words[0].toUpperCase() + words.substring(1);
}

/// Thrown inside a write that must not happen: rolls the transaction back.
class _HeldDuringRead implements Exception {
  const _HeldDuringRead();
}
