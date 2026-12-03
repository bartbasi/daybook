// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/clock.dart';
import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/health_data.dart';
import 'package:daybook/data/met_table.dart';
import 'package:daybook/data/weight_data.dart';
import 'package:daybook/platform/health_sync.dart';
import 'package:daybook/util/units.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';

// The wrapper around the health plugin (task 7.1), driven over a mocked
// channel: only reads are ever asked for, nothing is called until the user
// turns sync on, and nothing from a record can reach an error.

/// A Health whose permission request says Health Connect is not there.
class _NoHealthConnect extends Health {
  @override
  Future<bool> requestAuthorization(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async => throw UnsupportedError('Google Health Connect is not available');
}

/// A Health that says every permission is there and returns what the test
/// built for the type asked for.
class _Fixed extends Health {
  _Fixed(this.make);

  final List<HealthDataPoint> Function(HealthDataType) make;

  @override
  Future<bool?> hasPermissions(
    List<HealthDataType> types, {
    List<HealthDataAccess>? permissions,
  }) async => true;

  @override
  Future<List<HealthDataPoint>> getHealthDataFromTypes({
    required List<HealthDataType> types,
    Map<HealthDataType, HealthDataUnit>? preferredUnits,
    required DateTime startTime,
    required DateTime endTime,
    List<RecordingMethod> recordingMethodsToFilter = const [],
  }) async => make(types.single);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const health = MethodChannel('flutter_health');
  const device = MethodChannel('dev.fluttercommunity.plus/device_info');
  final calls = <MethodCall>[];
  var deviceCalls = 0;
  Object? Function(MethodCall) onHealth = (_) => null;

  setUp(() {
    calls.clear();
    deviceCalls = 0;
    onHealth = (_) => null;
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(health, (call) async {
      calls.add(call);
      final r = onHealth(call);
      return r;
    });
    m.setMockMethodCallHandler(device, (call) async {
      deviceCalls++;
      return <String, dynamic>{
        'name': 'n',
        'systemName': 'iOS',
        'systemVersion': '18',
        'model': 'iPhone',
        'modelName': 'iPhone',
        'localizedModel': 'iPhone',
        'identifierForVendor': 'vendor-id',
        'freeDiskSize': 1,
        'totalDiskSize': 2,
        'isPhysicalDevice': true,
        'physicalRamSize': 1,
        'availableRamSize': 1,
        'isiOSAppOnMac': false,
        'isiOSAppOnVision': false,
        'utsname': <String, dynamic>{
          'sysname': 'a',
          'nodename': 'b',
          'release': 'c',
          'version': 'd',
          'machine': 'e',
        },
      };
    });
  });
  tearDown(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(health, null);
    m.setMockMethodCallHandler(device, null);
  });

  List<String> names() => [for (final c in calls) c.method];

  const android = TargetPlatform.android;
  const ios = TargetPlatform.iOS;

  test('the source names the store', () {
    expect(PluginHealthSync(platform: android).source, 'health_connect');
    expect(PluginHealthSync(platform: ios).source, 'apple_health');
  });

  group('asking for access', () {
    test('Android asks once, for read access to the four types and steps',
        () async {
      onHealth = (c) => c.method == 'requestAuthorization' ? true : null;
      final r = await PluginHealthSync(platform: android).requestAccess();
      expect(r, HealthAccess.granted);
      expect(names(), ['requestAuthorization']);
      final args = calls.single.arguments as Map;
      expect(args['types'], [
        'WEIGHT',
        'WORKOUT',
        'DISTANCE_DELTA',
        'TOTAL_CALORIES_BURNED',
        // The plugin counts the steps of each session while reading it, so
        // without this one a read of workouts comes back empty.
        'STEPS',
      ]);
      // Every permission asked for is a read (HealthDataAccess.READ).
      expect(args['permissions'], everyElement(HealthDataAccess.READ.index));
      expect((args['permissions'] as List).length, 5);
    });

    test('iPhone asks for read access to weight, workouts, distance and '
        'active energy', () async {
      onHealth = (c) => c.method == 'requestAuthorization' ? true : null;
      await PluginHealthSync(platform: ios).requestAccess();
      final args = calls.single.arguments as Map;
      expect(args['types'], [
        'WEIGHT',
        'WORKOUT',
        'DISTANCE_WALKING_RUNNING',
        'DISTANCE_CYCLING',
        'DISTANCE_SWIMMING',
        'ACTIVE_ENERGY_BURNED',
      ]);
      expect(args['permissions'], everyElement(HealthDataAccess.READ.index));
    });

    test('a refusal is reported as refused', () async {
      onHealth = (c) => c.method == 'requestAuthorization' ? false : null;
      expect(
        await PluginHealthSync(platform: android).requestAccess(),
        HealthAccess.refused,
      );
    });

    test('an error from the phone counts as refused, not a crash', () async {
      onHealth = (c) =>
          throw PlatformException(code: 'x', message: 'weight 81.3');
      expect(
        await PluginHealthSync(platform: android).requestAccess(),
        HealthAccess.refused,
      );
    });

    test('no Health Connect on the phone is reported as unavailable',
        () async {
      expect(
        await PluginHealthSync(
          health: _NoHealthConnect(),
          platform: android,
        ).requestAccess(),
        HealthAccess.unavailable,
      );
    });
  });

  group('reading', () {
    test('weigh-ins come back in kilograms exactly as the phone gave them',
        () async {
      const kg = 81.123456789012;
      final t = DateTime.utc(2026, 11, 12, 13, 5).millisecondsSinceEpoch;
      onHealth = (c) {
        if (c.method == 'hasPermissions') return null;
        if (c.method == 'getData') {
          return [
            {
              'uuid': 'rec-1',
              'value': kg,
              'date_from': t,
              'date_to': t,
              'source_id': 'com.scale',
              'source_name': 'Scale',
            },
          ];
        }
        return null;
      };
      final out = await PluginHealthSync(
        platform: ios,
      ).readWeights(t - 1000, t + 1000);
      expect(out, hasLength(1));
      expect(out.single.id, 'rec-1');
      expect(out.single.kg, kg);
      expect(out.single.atUtcMs, t);
      final get = calls.firstWhere((c) => c.method == 'getData');
      final args = get.arguments as Map;
      expect(args['dataTypeKey'], 'WEIGHT');
      expect(args['dataUnitKey'], 'KILOGRAM');
      expect(args['startTime'], t - 1000);
      expect(args['endTime'], t + 1000);
    });

    test('workouts come back with type, times, distance and calories',
        () async {
      final s = DateTime.utc(2026, 11, 12, 13).millisecondsSinceEpoch;
      onHealth = (c) {
        if (c.method == 'getData') {
          return [
            {
              'uuid': 'ses-1',
              'workoutActivityType': 'RUNNING',
              'totalDistance': 5012,
              'totalDistanceUnit': 'METER',
              'totalEnergyBurned': 410,
              'totalEnergyBurnedUnit': 'KILOCALORIE',
              'date_from': s,
              'date_to': s + 1800000,
              'source_id': 'x',
              'source_name': 'Watch',
            },
            {
              'uuid': 'ses-2',
              'workoutActivityType': 'YOGA',
              'date_from': s,
              'date_to': s + 600000,
              'source_id': 'x',
              'source_name': 'Watch',
            },
          ];
        }
        return null;
      };
      final out = await PluginHealthSync(
        platform: ios,
      ).readWorkouts(s - 1000, s + 3600000);
      expect(out, hasLength(2));
      final a = out.firstWhere((w) => w.id == 'ses-1');
      expect(a.type, 'RUNNING');
      expect(a.startUtcMs, s);
      expect(a.endUtcMs, s + 1800000);
      expect(a.distanceMeters, 5012);
      expect(a.kcal, 410);
      final b = out.firstWhere((w) => w.id == 'ses-2');
      expect(b.type, 'YOGA');
      expect(b.distanceMeters, isNull);
      expect(b.kcal, isNull);
      final args =
          calls.firstWhere((c) => c.method == 'getData').arguments as Map;
      expect(args['dataTypeKey'], 'WORKOUT');
    });

    test('a permission taken away is reported as denied', () async {
      onHealth = (c) => c.method == 'hasPermissions' ? false : null;
      await expectLater(
        PluginHealthSync(platform: android).readWeights(0, 1),
        throwsA(
          isA<HealthStoreException>().having(
            (e) => e.failure,
            'failure',
            HealthFailure.denied,
          ),
        ),
      );
      expect(names().contains('getData'), isFalse);
    });

    test('an error carries nothing from the phone', () async {
      onHealth = (c) {
        if (c.method == 'getData') {
          throw PlatformException(
            code: 'e',
            message: 'weight 81.123 record secret-uuid-77',
            details: {'id': 'secret-uuid-77'},
          );
        }
        return null;
      };
      Object? caught;
      try {
        await PluginHealthSync(platform: ios).readWeights(0, 1);
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<HealthStoreException>());
      final text = '$caught';
      expect(text, 'HealthStoreException(failed)');
      expect(text, isNot(contains('81.123')));
      expect(text, isNot(contains('secret')));
    });

    test('a record of the wrong kind is left out, the right ones stay',
        () async {
      final t = DateTime.utc(2026, 11, 12, 13);
      HealthDataPoint point(String id, HealthDataType type, HealthValue v) =>
          HealthDataPoint(
            uuid: id,
            value: v,
            type: type,
            unit: HealthDataUnit.NO_UNIT,
            dateFrom: t,
            dateTo: t,
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: 'd',
            sourceId: 's',
            sourceName: 'n',
          );
      final numeric = NumericHealthValue(numericValue: 80);
      final workout = WorkoutHealthValue(
        workoutActivityType: HealthWorkoutActivityType.YOGA,
      );
      final health = _Fixed((type) => [
        point('numeric', type, numeric),
        point('workout', type, workout),
      ]);
      final sync = PluginHealthSync(health: health, platform: android);
      expect([for (final w in await sync.readWeights(0, 1)) w.id], ['numeric']);
      expect([for (final w in await sync.readWorkouts(0, 1)) w.id], ['workout']);
    });

    test('Android checks all four workout permissions, weigh-ins only weight',
        () async {
      onHealth = (c) => c.method == 'hasPermissions' ? true : null;
      await PluginHealthSync(platform: android).readWorkouts(0, 1);
      final workoutCheck =
          calls.firstWhere((c) => c.method == 'hasPermissions').arguments
              as Map;
      expect(workoutCheck['types'], [
        'WORKOUT',
        'DISTANCE_DELTA',
        'TOTAL_CALORIES_BURNED',
        'STEPS',
      ]);
      calls.clear();
      await PluginHealthSync(platform: android).readWeights(0, 1);
      final weightCheck =
          calls.firstWhere((c) => c.method == 'hasPermissions').arguments
              as Map;
      expect(weightCheck['types'], ['WEIGHT']);
    });

    test('Android with one workout permission missing is denied for workouts, '
        'but weigh-ins still read', () async {
      var weightOnly = true;
      onHealth = (c) {
        if (c.method != 'hasPermissions') return null;
        final types = (c.arguments as Map)['types'] as List;
        return weightOnly && types.length == 1;
      };
      await expectLater(
        PluginHealthSync(platform: android).readWorkouts(0, 1),
        throwsA(
          isA<HealthStoreException>().having(
            (e) => e.failure,
            'failure',
            HealthFailure.denied,
          ),
        ),
      );
      await PluginHealthSync(platform: android).readWeights(0, 1);
      expect(names().where((n) => n == 'getData'), hasLength(1));
    });
  });

  group('only reads, ever', () {
    test('a full turn on and read calls nothing that writes or deletes',
        () async {
      onHealth = (c) => c.method == 'requestAuthorization' ? true : null;
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = Now.fromLocal('2026-11-12', 12 * 60, -360);
      final syncer = HealthSyncer(
        db: db,
        store: PluginHealthSync(platform: ios),
        clock: () => now,
      );
      final r = await syncer.turnOn();
      expect(r.result, HealthResult.done);
      expect(names().toSet().difference({
        'requestAuthorization',
        'hasPermissions',
        'getData',
      }), isEmpty);
      expect(names().where((n) => n.startsWith('write')), isEmpty);
      expect(names().where((n) => n.contains('delete')), isEmpty);
      // The plugin reads the device id on its first query. It stays local.
      expect(deviceCalls, greaterThan(0));
    });
  });

  group('off by default: no call on any health channel', () {
    test('app start, resume and a cardio save call nothing', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final table = await MetTable.load();
      final now = Now.fromLocal('2026-11-12', 12 * 60, -360);
      final syncer = HealthSyncer(
        db: db,
        store: PluginHealthSync(platform: android),
        clock: () => now,
      );
      // "App start" and "resume" are both readIfDue.
      await syncer.readIfDue();
      await syncer.readIfDue();
      await db.saveWeight(80, UnitSystem.metric, now);
      await db.saveCardio(
        table,
        const CardioInput(activityCode: '12145', durationSeconds: 1800),
        now,
      );
      await syncer.readIfDue();
      expect(calls, isEmpty);
      expect(deviceCalls, 0);
    });
  });
}
