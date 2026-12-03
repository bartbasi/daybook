// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// The answer to "may Daybook read your health data?".
enum HealthAccess {
  granted,

  /// The user said no, or the phone failed to ask. On Android the answer is
  /// "granted" when ANY permission was given, so a type that was not allowed
  /// shows up later as [HealthFailure.denied] on its own read.
  refused,

  /// There is no Health Connect on this phone.
  unavailable,
}

enum HealthFailure {
  /// There is no Health Connect on this phone.
  unavailable,

  /// The permission was taken away since it was given.
  denied,

  /// Anything else.
  failed,
}

/// A read from the health store failed. It names only the kind: nothing from
/// the store, and no text from the plugin, is kept (it could hold a weight).
class HealthStoreException implements Exception {
  const HealthStoreException(this.failure);

  final HealthFailure failure;

  @override
  String toString() => 'HealthStoreException(${failure.name})';
}

/// One weigh-in as the store has it.
class HealthWeight {
  const HealthWeight({
    required this.id,
    required this.atUtcMs,
    required this.kg,
  });

  /// The record's own id in the store.
  final String id;
  final int atUtcMs;
  final double kg;
}

/// One exercise session as the store has it.
class HealthWorkout {
  const HealthWorkout({
    required this.id,
    required this.startUtcMs,
    required this.endUtcMs,
    required this.type,
    this.distanceMeters,
    this.kcal,
  });

  final String id;
  final int startUtcMs;
  final int endUtcMs;

  /// The store's type name, as the plugin spells it ('RUNNING', 'YOGA').
  final String type;
  final double? distanceMeters;
  final double? kcal;
}

/// The phone's health store (Health Connect or Apple Health), read only.
/// Nothing in Daybook ever writes to it, and nothing here sends anything
/// anywhere: it talks to the phone's own store. A test passes a fake.
///
/// No method may be called while sync is off. The code that decides that is
/// [HealthSyncer] in lib/data/health_data.dart.
abstract class HealthSync {
  const HealthSync();

  /// 'health_connect' or 'apple_health': the `source` stored with each row.
  String get source;

  /// Shows the phone's permission screen for read access to weight, exercise
  /// sessions, distance and calories. Never asks for write access.
  Future<HealthAccess> requestAccess();

  /// Weigh-ins from [fromUtcMs] to [toUtcMs]. Throws [HealthStoreException].
  Future<List<HealthWeight>> readWeights(int fromUtcMs, int toUtcMs);

  /// Exercise sessions from [fromUtcMs] to [toUtcMs]. Throws
  /// [HealthStoreException].
  Future<List<HealthWorkout>> readWorkouts(int fromUtcMs, int toUtcMs);
}

/// The real thing, with the health plugin. The plugin object is made only when
/// first used, and nothing here runs until sync is on. Errors are turned into
/// [HealthStoreException]; nothing is logged.
class PluginHealthSync extends HealthSync {
  PluginHealthSync({Health? health, TargetPlatform? platform})
    : _given = health,
      // ignore: prefer_initializing_formals
      _platform = platform;

  final Health? _given;
  final TargetPlatform? _platform;
  late final Health _health = _given ?? Health();

  bool get _ios => (_platform ?? defaultTargetPlatform) == TargetPlatform.iOS;

  @override
  String get source => _ios ? 'apple_health' : 'health_connect';

  static const _weightTypes = [HealthDataType.WEIGHT];

  // Android: the plugin counts the steps of every session it reads, so it
  // needs the steps permission as well, or the read of workouts is empty.
  static const _workoutTypesAndroid = [
    HealthDataType.WORKOUT,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.STEPS,
  ];
  static const _workoutTypesIos = [
    HealthDataType.WORKOUT,
    HealthDataType.DISTANCE_WALKING_RUNNING,
    HealthDataType.DISTANCE_CYCLING,
    HealthDataType.DISTANCE_SWIMMING,
    HealthDataType.ACTIVE_ENERGY_BURNED,
  ];

  List<HealthDataType> get _workoutTypes =>
      _ios ? _workoutTypesIos : _workoutTypesAndroid;

  List<HealthDataType> get _allTypes => [..._weightTypes, ..._workoutTypes];

  static List<HealthDataAccess> _read(int n) =>
      List.filled(n, HealthDataAccess.READ);

  @override
  Future<HealthAccess> requestAccess() async {
    final types = _allTypes;
    try {
      final ok = await _health.requestAuthorization(
        types,
        permissions: _read(types.length),
      );
      return ok ? HealthAccess.granted : HealthAccess.refused;
    } on UnsupportedError {
      return HealthAccess.unavailable;
    } catch (_) {
      return HealthAccess.refused;
    }
  }

  // Android answers true or false. Apple Health never says whether a read was
  // allowed (null), and then the read just finds nothing.
  Future<void> _checkRead(List<HealthDataType> types) async {
    final ok = await _health.hasPermissions(types, permissions: _read(types.length));
    if (ok == false) throw const HealthStoreException(HealthFailure.denied);
  }

  Future<List<HealthDataPoint>> _points(
    List<HealthDataType> permit,
    HealthDataType type,
    int fromUtcMs,
    int toUtcMs,
  ) async {
    try {
      await _checkRead(permit);
      return await _health.getHealthDataFromTypes(
        types: [type],
        startTime: DateTime.fromMillisecondsSinceEpoch(fromUtcMs),
        endTime: DateTime.fromMillisecondsSinceEpoch(toUtcMs),
      );
    } on HealthStoreException {
      rethrow;
    } on UnsupportedError {
      throw const HealthStoreException(HealthFailure.unavailable);
    } catch (_) {
      throw const HealthStoreException(HealthFailure.failed);
    }
  }

  @override
  Future<List<HealthWeight>> readWeights(int fromUtcMs, int toUtcMs) async {
    // Daybook never writes to the health store, so none of these records can
    // be one of Daybook's own entries coming back.
    final points = await _points(
      _weightTypes,
      HealthDataType.WEIGHT,
      fromUtcMs,
      toUtcMs,
    );
    return [
      for (final p in points)
        if (p.value is NumericHealthValue)
          HealthWeight(
            id: p.uuid,
            atUtcMs: p.dateFrom.millisecondsSinceEpoch,
            kg: (p.value as NumericHealthValue).numericValue.toDouble(),
          ),
    ];
  }

  @override
  Future<List<HealthWorkout>> readWorkouts(int fromUtcMs, int toUtcMs) async {
    final points = await _points(
      _workoutTypes,
      HealthDataType.WORKOUT,
      fromUtcMs,
      toUtcMs,
    );
    return [
      for (final p in points)
        if (p.value is WorkoutHealthValue)
          HealthWorkout(
            id: p.uuid,
            startUtcMs: p.dateFrom.millisecondsSinceEpoch,
            endUtcMs: p.dateTo.millisecondsSinceEpoch,
            type: (p.value as WorkoutHealthValue).workoutActivityType.name,
            // The plugin hands these over as whole meters and kilocalories.
            distanceMeters: (p.value as WorkoutHealthValue).totalDistance
                ?.toDouble(),
            kcal: (p.value as WorkoutHealthValue).totalEnergyBurned?.toDouble(),
          ),
    ];
  }
}
