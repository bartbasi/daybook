// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:drift/drift.dart';

import '../clock.dart';
import '../platform/health_sync.dart';
import '../util/units.dart';
import 'cardio_data.dart';
import 'database.dart';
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

/// How far back the first read goes.
const healthFirstReadDays = 30;

/// A read starts this long before the last successful read. Health apps and
/// watches often write a record some hours after it happened (a watch that
/// syncs overnight, a scale app that uploads later), so a record dated before
/// the last read may not have existed yet at that read. Two days covers that.
/// Reading a record twice costs nothing: (source, source id) is unique and the
/// second copy is ignored.
const healthOverlap = Duration(days: 2);

/// The app comes to the front often. A read is skipped if the last one was
/// less than this long ago. Nothing is lost: the next read starts at the last
/// read minus [healthOverlap].
const healthMinGap = Duration(minutes: 15);

enum HealthResult {
  /// Read, and the last read time moved on.
  done,

  /// Sync is off, so the store was not asked anything.
  off,

  /// Read too recently; skipped.
  tooSoon,

  /// Another read is running.
  busy,

  /// The user refused permission, or took it away.
  refused,

  /// No Health Connect on this phone.
  unavailable,

  /// Something went wrong. The last read time is unchanged.
  failed,
}

/// What a read did. Carries counts only.
class HealthReadResult {
  const HealthReadResult(
    this.result, {
    this.weightsAdded = 0,
    this.workoutsAdded = 0,
  });

  final HealthResult result;
  final int weightsAdded;
  final int workoutsAdded;

  @override
  String toString() =>
      'HealthReadResult(${result.name}, $weightsAdded, $workoutsAdded)';
}

/// Turns sync on and off and does the reading. One per app.
///
/// Reads happen when sync is turned on (last 30 days), at app start and when
/// the app comes back to the front ([readIfDue]), and when a type's switch is
/// turned on ([setReadWeights], [setReadWorkouts]). Never two at once.
class HealthSyncer {
  HealthSyncer({
    required this.db,
    required this.store,
    required this.clock,
    this.loadTable,
  });

  final AppDatabase db;
  final HealthSync store;
  final Clock clock;

  /// The Compendium table, loaded only when a session needs it. Left out, the
  /// bundled one.
  final Future<MetTable> Function()? loadTable;

  var _running = false;

  /// Asks the phone for permission, and if it is given turns sync on (both
  /// types on) and reads the last 30 days. If it is refused sync stays off and
  /// the result says so. If the read fails sync stays on, with no last read
  /// time, so the next start tries again.
  Future<HealthReadResult> turnOn() async {
    if (_running) return const HealthReadResult(HealthResult.busy);
    _running = true;
    try {
      final access = await store.requestAccess();
      if (access == HealthAccess.refused) {
        return const HealthReadResult(HealthResult.refused);
      }
      if (access == HealthAccess.unavailable) {
        return const HealthReadResult(HealthResult.unavailable);
      }
      await db.setHealthOn(true);
      await db.setHealthLastRead(null);
      return await _read(force: true, weights: null, workouts: null);
    } catch (_) {
      return const HealthReadResult(HealthResult.failed);
    } finally {
      _running = false;
    }
  }

  Future<void> turnOff() => db.setHealthOn(false);

  /// Switches weigh-in reading. Turning it on reads 30 days of weigh-ins now,
  /// so the days it was off are filled in.
  Future<HealthReadResult> setReadWeights(bool on) async {
    await db.setHealthWeights(on);
    if (!on) return const HealthReadResult(HealthResult.done);
    return _backfill(weights: true, workouts: false);
  }

  Future<HealthReadResult> setReadWorkouts(bool on) async {
    await db.setHealthWorkouts(on);
    if (!on) return const HealthReadResult(HealthResult.done);
    return _backfill(weights: false, workouts: true);
  }

  Future<HealthReadResult> _backfill({
    required bool weights,
    required bool workouts,
  }) async {
    if (_running) return const HealthReadResult(HealthResult.busy);
    _running = true;
    try {
      return await _read(
        force: true,
        weights: weights,
        workouts: workouts,
        thirtyDays: true,
      );
    } catch (_) {
      return const HealthReadResult(HealthResult.failed);
    } finally {
      _running = false;
    }
  }

  /// At app start and on resume: reads if sync is on and the last read was
  /// long enough ago.
  Future<HealthReadResult> readIfDue() async {
    if (_running) return const HealthReadResult(HealthResult.busy);
    _running = true;
    try {
      return await _read(force: false, weights: null, workouts: null);
    } catch (_) {
      return const HealthReadResult(HealthResult.failed);
    } finally {
      _running = false;
    }
  }

  // [weights] and [workouts]: null means "as the switches say"; a value is
  // "only this type, whatever its switch says" for a backfill.
  Future<HealthReadResult> _read({
    required bool force,
    required bool? weights,
    required bool? workouts,
    bool thirtyDays = false,
  }) async {
    final s = await db.getHealthSettings();
    if (!s.on) return const HealthReadResult(HealthResult.off);
    final now = clock();
    final last = s.lastReadMs;
    if (!force &&
        last != null &&
        now.utcMs - last < healthMinGap.inMilliseconds) {
      return const HealthReadResult(HealthResult.tooSoon);
    }
    final first = now.utcMs - const Duration(days: healthFirstReadDays).inMilliseconds;
    final from = thirtyDays || last == null
        ? first
        : last - healthOverlap.inMilliseconds;
    final readWeights = weights ?? s.weights;
    final readWorkouts = workouts ?? s.workouts;

    final List<HealthWeight> w;
    final List<HealthWorkout> k;
    try {
      // Both are read before anything is written, so a failure writes nothing.
      // The store is only ever read. Daybook never writes to it, so a record
      // found here can never be one of Daybook's own entries coming back.
      w = readWeights ? await store.readWeights(from, now.utcMs) : const [];
      k = readWorkouts ? await store.readWorkouts(from, now.utcMs) : const [];
    } on HealthStoreException catch (e) {
      return HealthReadResult(switch (e.failure) {
        HealthFailure.denied => HealthResult.refused,
        HealthFailure.unavailable => HealthResult.unavailable,
        HealthFailure.failed => HealthResult.failed,
      });
    } catch (_) {
      return const HealthReadResult(HealthResult.failed);
    }

    // Turned off while the store was being read: drop what was found.
    if (!(await db.getHealthSettings()).on) {
      return const HealthReadResult(HealthResult.off);
    }
    final table = k.isEmpty ? null : await (loadTable ?? MetTable.load)();
    var addedW = 0;
    var addedK = 0;
    await db.transaction(() async {
      addedW = await _importWeights(w, now.offsetMinutes, now.utcMs);
      addedK = await _importWorkouts(k, table, now.offsetMinutes, now.utcMs);
      // The time the read began, so a record that arrived during it is
      // covered next time.
      await db.setHealthLastRead(now.utcMs);
    });
    return HealthReadResult(
      HealthResult.done,
      weightsAdded: addedW,
      workoutsAdded: addedK,
    );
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
      final distance = meters == null || meters == 0 ? null : meters;
      // The platform's total for the session, if it gave one.
      final own = kcal == null || kcal == 0 ? null : kcal;
      final at = Now(utcMs: k.startUtcMs, offsetMinutes: offsetMinutes);
      final group = table == null ? null : _groupOf(table, k.type);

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
