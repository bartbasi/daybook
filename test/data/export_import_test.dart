// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/export_import.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/util/units.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 11, 8, 12, 30, 15);

// One or two rows for every table, with awkward values. Written as SQL so the
// test does not depend on the generated classes.
const _awkward = 'Café 日本 🍙, "quoted"\r\nsecond line\nthird';
final _fixture = <(String, List<Object?>)>[
  (
    'INSERT INTO foods VALUES (?,?,?,?,?,?,?,?,?,?,?)',
    [
      1,
      'custom',
      _awkward,
      null,
      null,
      81.82708,
      'g',
      null,
      0,
      1786000000123,
      1786000000124,
    ],
  ),
  (
    'INSERT INTO foods VALUES (?,?,?,?,?,?,?,?,?,?,?)',
    [
      2,
      'off',
      '',
      'Brand, Inc.',
      '0123456789012',
      0.1,
      'ml',
      '{"a":1,"b":"x,y"}',
      1,
      0,
      4102444800000,
    ],
  ),
  ('INSERT INTO food_nutrients VALUES (?,?,?)', [1, 1008, 81.82708]),
  ('INSERT INTO food_nutrients VALUES (?,?,?)', [2, 1003, 0.1]),
  ('INSERT INTO food_portions VALUES (?,?,?,?)', [1, 1, 'slice, "thin"', 30.5]),
  (
    'INSERT INTO recipe_ingredients VALUES (?,?,?,?,?,?,?,?,?)',
    [1, 1, 0, 'usda:1', 'Egg é', 2.0, 'each', 100.1, 'g'],
  ),
  ('INSERT INTO meal_slots VALUES (?,?,?,?)', [5, 'Late 夜', 4, 1]),
  ('INSERT INTO meal_slot_rules VALUES (?,?)', [300, 5]),
  ('INSERT INTO saved_meals VALUES (?,?,?)', [1, 'Usual 🍳', 1786000000000]),
  (
    'INSERT INTO meals VALUES (?,?,?,?,?,?,?)',
    [1, '2026-11-08', 1, 1786000000123, -360, 'two eggs, "toast"\r\n', 1],
  ),
  (
    'INSERT INTO meals VALUES (?,?,?,?,?,?,?)',
    [2, '2026-11-09', 5, 1786000000999, 540, null, null],
  ),
  (
    'INSERT INTO meal_entries VALUES (?,?,?,?,?,?,?,?,?)',
    [1, 1, 0, 'usda:1', 'Egg', 2, 'each', 100.1, 'g'],
  ),
  ('INSERT INTO meal_entry_nutrients VALUES (?,?,?)', [1, 1008, 0.1]),
  (
    'INSERT INTO saved_meal_items VALUES (?,?,?,?,?,?,?,?,?)',
    [1, 1, 0, 'local:1', 'Café', 1, 'cup', 240.0, 'ml'],
  ),
  ('INSERT INTO saved_meal_item_nutrients VALUES (?,?,?)', [1, 1008, 2.5]),
  ('INSERT INTO aliases VALUES (?,?,?)', [1, 'usual breakfast', 1]),
  (
    'INSERT INTO learned_matches VALUES (?,?,?,?,?,?,?)',
    ['toast', 'usda:2', 'Bread', null, null, 3, 1786000000000],
  ),
  (
    'INSERT INTO learned_matches VALUES (?,?,?,?,?,?,?)',
    ['pb, "j"', 'local:1', 'Café', 'tbsp', 0.5, 1, 1786000000001],
  ),
  (
    'INSERT INTO weight_entries VALUES (?,?,?,?,?,?,?,?,?,?)',
    [
      1,
      '2026-11-08',
      1786000000123,
      -360,
      81.82708,
      'manual',
      null,
      1,
      2,
      null,
    ],
  ),
  (
    'INSERT INTO weight_entries VALUES (?,?,?,?,?,?,?,?,?,?)',
    [
      2,
      '2026-11-09',
      1786000000456,
      -360,
      0.1,
      'health_connect',
      'abc-123',
      1,
      2,
      1786000009999,
    ],
  ),
  (
    'INSERT INTO weight_entries VALUES (?,?,?,?,?,?,?,?,?,?)',
    [3, '2026-11-10', 1786000000789, -360, 82.46309, 'manual', null, 1, 2, null],
  ),
  (
    'INSERT INTO exercises VALUES (?,?,?,?,?,?,?)',
    [1, 'Bench 日本', 'strength', 'chest', '', 'barbell', 0],
  ),
  ('INSERT INTO routines VALUES (?,?,?,?,?)', [1, 'Push', 0, 0, 1786000000000]),
  (
    'INSERT INTO routine_exercises VALUES (?,?,?,?,?,?,?)',
    [1, 1, 0, 'local:1', 'Bench', 3, 90],
  ),
  (
    'INSERT INTO workouts VALUES (?,?,?,?,?,?,?,?,?)',
    [
      1,
      '2026-11-08',
      1786000000000,
      null,
      -360,
      1,
      250.5,
      null,
      'felt "good", strong\n',
    ],
  ),
  (
    'INSERT INTO workouts VALUES (?,?,?,?,?,?,?,?,?)',
    [2, '2026-11-07', 1785900000000, 1785903600000, 0, null, null, 300.5, null],
  ),
  (
    'INSERT INTO workout_sets VALUES (?,?,?,?,?,?,?,?)',
    [1, 1, 0, 'local:1', 'Bench', 60.25, 8, 1786000000500],
  ),
  (
    'INSERT INTO workout_sets VALUES (?,?,?,?,?,?,?,?)',
    [2, 1, 1, 'local:1', 'Bench', null, null, null],
  ),
  (
    'INSERT INTO cardio_sessions VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    [
      1,
      '2026-11-08',
      1786000000000,
      -360,
      '01015',
      'Running',
      9.8,
      1800,
      5000.5,
      150,
      400.0,
      null,
      'manual',
      null,
      1786000009999,
    ],
  ),
  (
    'INSERT INTO cardio_sessions VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    [
      2,
      '2026-11-07',
      1785900000000,
      0,
      null,
      'Walk',
      null,
      600,
      null,
      null,
      null,
      null,
      'health_connect',
      'hc-1',
      null,
    ],
  ),
  ('INSERT INTO profile VALUES (?,?,?,?)', [1, 'male', '1980-01-31', 180.5]),
  (
    'INSERT INTO goals VALUES (?,?,?,?,?,?,?,?,?,?,?)',
    [
      1,
      '2026-01-01',
      'calculated',
      2138,
      1.375,
      -0.5,
      100,
      'grams',
      150.0,
      200.0,
      null,
    ],
  ),
  (
    'INSERT INTO goals VALUES (?,?,?,?,?,?,?,?,?,?,?)',
    [2, '2026-06-01', 'fixed', 1800, 1.2, 0.0, 50, 'percent', 30, 40, 30],
  ),
  ('INSERT INTO goal_nutrients VALUES (?,?,?)', [1, 1079, 30.0]),
  ('INSERT INTO goal_nutrients VALUES (?,?,?)', [2, 1087, 1000.5]),
  ('INSERT INTO settings VALUES (?,?)', ['note', 'a,b "c"\r\nd']),
  ('INSERT INTO settings VALUES (?,?)', ['rest_alert', 'on']),
];

AppDatabase _newDb() => AppDatabase(NativeDatabase.memory());

Future<void> _fill(AppDatabase db) async {
  for (final (sql, args) in _fixture) {
    await db.customStatement(sql, args);
  }
}

/// Every table's rows as stored, as one JSON string so types are compared too.
Future<String> _snapshot(AppDatabase db) async {
  final out = <String, Object?>{};
  for (final t in db.allTables) {
    final name = t.actualTableName;
    final rows = await db
        .customSelect('SELECT * FROM "$name" ORDER BY rowid')
        .get();
    out[name] = [for (final r in rows) r.data];
  }
  return jsonEncode(out);
}

List<int> _zip(Map<String, String> files) {
  final a = Archive();
  files.forEach((n, t) => a.add(ArchiveFile.bytes(n, utf8.encode(t))));
  return ZipEncoder().encode(a);
}

/// Names of every table in the schema, set in setUp.
List<String> _tableNames = [];

/// A valid export document. [tables] overrides the rows of some tables, the
/// rest are present and empty, as in a real export.
Map<String, Object?> _doc({
  Object? format = 'daybook-export',
  Object? formatVersion = 1,
  Object? schemaVersion = 1,
  Object? tables = const <String, Object?>{},
  bool fillMissing = true,
}) => {
  'format': format,
  'formatVersion': formatVersion,
  'schemaVersion': schemaVersion,
  'tables': tables is Map<String, Object?> && fillMissing
      ? {
          for (final n in _tableNames) n: <Object?>[],
          // A file with no slot to log into is refused, so there is one.
          'meal_slots': [
            {'id': 1, 'name': 'Breakfast', 'position': 0},
          ],
          ...tables,
        }
      : tables,
};

List<int> _docZip(Map<String, Object?> doc) =>
    _zip({'daybook.json': jsonEncode(doc)});

String _text(Archive a, String name) => utf8.decode(a.findFile(name)!.content);

Map<String, Object?> _food(int id, {String name = 'n', String? barcode}) => {
  'id': id,
  'kind': 'off',
  'name': name,
  'barcode': barcode,
  'base_amount': 100,
  'base_unit': 'g',
  'created_at_ms': 1,
  'updated_at_ms': 1,
};

Map<String, Object?> _weight({
  Object? localDate = '2026-01-01',
  Object? measuredAtMs = 5,
  Object? weightKg = 70.5,
}) => {
  'local_date': localDate,
  'measured_at_ms': measuredAtMs,
  'tz_offset_minutes': 0,
  'weight_kg': weightKg,
  'created_at_ms': 5,
  'updated_at_ms': 5,
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;

  setUp(() {
    db = _newDb();
    _tableNames = [for (final t in db.allTables) t.actualTableName];
  });
  tearDown(() => db.close());

  test('the fixture has rows in every table', () async {
    await _fill(db);
    for (final t in db.allTables) {
      final n = await db
          .customSelect('SELECT count(*) AS n FROM "${t.actualTableName}"')
          .getSingle();
      expect(
        n.read<int>('n'),
        greaterThan(0),
        reason: 'add a row for ${t.actualTableName} to the round trip fixture',
      );
    }
  });

  group('round trip', () {
    test('every table comes back identical', () async {
      await _fill(db);
      final bytes = await exportArchive(db, now: _now, appVersion: '1.2.3');
      // Everything but the device setting rest_alert, which import leaves out.
      await db.customStatement("DELETE FROM settings WHERE key = 'rest_alert'");
      final before = await _snapshot(db);

      final fresh = _newDb();
      addTearDown(fresh.close);
      await importArchive(fresh, bytes);

      expect(await _snapshot(fresh), before);
      // Spot check the awkward values survived with the right types.
      final food = await fresh
          .customSelect('SELECT * FROM foods WHERE id = 1')
          .getSingle();
      expect(food.data['name'], _awkward);
      expect(food.data['base_amount'], 81.82708);
      expect(food.data['updated_at_ms'], 1786000000124);
      expect(food.data['brand'], isNull);
      final w = await fresh
          .customSelect('SELECT weight_kg FROM weight_entries WHERE id = 3')
          .getSingle();
      expect(w.data['weight_kg'], 82.46309);
    });

    test(
      'the imported database still enforces foreign keys and cascades',
      () async {
        await _fill(db);
        final bytes = await exportArchive(db, now: _now, appVersion: '1');
        final fresh = _newDb();
        addTearDown(fresh.close);
        await importArchive(fresh, bytes);
        await fresh.customStatement('DELETE FROM foods WHERE id = 1');
        final left = await fresh
            .customSelect('SELECT count(*) AS n FROM food_nutrients')
            .getSingle();
        expect(left.read<int>('n'), 1);
        // New rows continue after the imported ids.
        await fresh.customStatement(
          "INSERT INTO saved_meals (name, created_at_ms) VALUES ('x', 1)",
        );
        final id = await fresh
            .customSelect('SELECT max(id) AS m FROM saved_meals')
            .getSingle();
        expect(id.read<int>('m'), 2);
      },
    );

    test('a database with only the defaults round trips', () async {
      final before = await _snapshot(db);
      final bytes = await exportArchive(db, now: _now, appVersion: '1');
      final fresh = _newDb();
      addTearDown(fresh.close);
      await importArchive(fresh, bytes);
      expect(await _snapshot(fresh), before);
    });
  });

  test('import replaces existing data, it does not merge', () async {
    await _fill(db);
    final bytes = await exportArchive(db, now: _now, appVersion: '1');

    final other = _newDb();
    addTearDown(other.close);
    await other.customStatement(
      "INSERT INTO foods VALUES (77,'custom','Only here',NULL,NULL,100,'g',NULL,0,1,1)",
    );
    await other.customStatement("INSERT INTO settings VALUES ('extra','yes')");
    await importArchive(other, bytes);

    await db.customStatement("DELETE FROM settings WHERE key = 'rest_alert'");
    expect(await _snapshot(other), await _snapshot(db));
    expect(
      await other.customSelect('SELECT * FROM foods WHERE id = 77').get(),
      isEmpty,
    );
  });

  test('columns missing from a row get the column default', () async {
    await _fill(db);
    await importArchive(
      db,
      _docZip(
        _doc(
          tables: {
            'weight_entries': [_weight()],
          },
        ),
      ),
    );
    for (final t in db.allTables) {
      final n = await db
          .customSelect('SELECT count(*) AS n FROM "${t.actualTableName}"')
          .getSingle();
      expect(
        n.read<int>('n'),
        // settings: this phone's own rest_alert from the fixture is kept.
        {'weight_entries': 1, 'meal_slots': 1, 'settings': 1}[t.actualTableName] ??
            0,
        reason: t.actualTableName,
      );
    }
    final w = await db.customSelect('SELECT * FROM weight_entries').getSingle();
    expect(w.data['source'], 'manual');
    expect(w.data['id'], isNotNull);
  });

  test('the v1 golden file still imports and reads back', () async {
    await _fill(db);
    final json = File('test/fixtures/daybook_export_v1.json')
        .readAsStringSync();
    await importArchive(db, _zip({'daybook.json': json}));

    final slots = await db.select(db.mealSlots).get();
    expect(slots.single.name, 'Breakfast');
    final units = await (db.select(
      db.settings,
    )..where((s) => s.key.equals('units'))).getSingle();
    expect(units.value, 'metric');
    final w = await db.select(db.weightEntries).getSingle();
    expect(w.weightKg, 81.5);
    expect(w.localDate, '2026-01-02');
    expect(w.tzOffsetMinutes, -360);
    expect(w.deletedAtMs, isNull);
    final food = await db.select(db.foods).getSingle();
    expect(food.name, 'Oats');
    expect(food.baseAmount, 100.0);
    final n = await db.select(db.foodNutrients).getSingle();
    expect((n.nutrientId, n.amount), (1008, 389.0));
    final meal = await db.select(db.meals).getSingle();
    expect(meal.localDate, '2026-01-02');
    expect(meal.sourceText, 'oats');
    expect(meal.savedMealId, isNull);
    final goal = await db.select(db.goals).getSingle();
    expect(goal.calorieMode, 'fixed');
    expect(goal.calories, 2000);
  });

  test('stream queries see the imported data', () async {
    final bytes = await exportArchive(db, now: _now, appVersion: '1');
    final other = _newDb();
    addTearDown(other.close);
    await other.customStatement("UPDATE meal_slots SET name = 'Old'");
    final seen = <List<String>>[];
    final sub = other
        .select(other.mealSlots)
        .watch()
        .listen((rows) => seen.add([for (final r in rows) r.name]));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await importArchive(other, bytes);
    await pumpEventQueue();
    expect(seen.last, ['Breakfast', 'Lunch', 'Dinner', 'Snack']);
  });

  test('non-finite numbers are exported as null, not as a failure', () async {
    await db.customStatement(
      'INSERT INTO profile (id, height_cm) VALUES (1, 1e999)',
    );
    final inf = await db
        .customSelect('SELECT height_cm FROM profile')
        .getSingle();
    expect(inf.data['height_cm'], double.infinity);
    final bytes = await exportArchive(db, now: _now, appVersion: '1');
    final json = jsonDecode(
      _text(ZipDecoder().decodeBytes(bytes), 'daybook.json'),
    ) as Map<String, dynamic>;
    final rows = (json['tables'] as Map)['profile'] as List;
    expect((rows.single as Map)['height_cm'], isNull);
  });

  group('rejects bad files and leaves the data unchanged', () {
    // Every case has the reason both checkExport and importArchive must give,
    // so a missing check cannot hide behind SQLite refusing the row.
    final cases = <String, (List<int> Function(), ImportProblem)>{
      'not a zip': (
        () => utf8.encode('this is just text, not a zip file'),
        ImportProblem.notExport,
      ),
      'empty bytes': (() => <int>[], ImportProblem.notExport),
      'zip without daybook.json': (
        () => _zip({'other.json': '{}'}),
        ImportProblem.notExport,
      ),
      'bad JSON': (
        () => _zip({'daybook.json': '{"format": '}),
        ImportProblem.damaged,
      ),
      'JSON that is not an object': (
        () => _zip({'daybook.json': '[1,2]'}),
        ImportProblem.notExport,
      ),
      'wrong format string': (
        () => _docZip(_doc(format: 'something-else')),
        ImportProblem.notExport,
      ),
      'formatVersion 2': (
        () => _docZip(_doc(formatVersion: 2)),
        ImportProblem.unsupportedFormat,
      ),
      'newer schemaVersion': (
        () => _docZip(_doc(schemaVersion: 2)),
        ImportProblem.newerVersion,
      ),
      'schemaVersion 0': (
        () => _docZip(_doc(schemaVersion: 0)),
        ImportProblem.unsupportedFormat,
      ),
      'schemaVersion not a number': (
        () => _docZip(_doc(schemaVersion: 'one')),
        ImportProblem.damaged,
      ),
      'tables is not an object': (
        () => _docZip(_doc(tables: [])),
        ImportProblem.damaged,
      ),
      'unknown table': (
        () => _docZip(_doc(tables: {'secrets': []})),
        ImportProblem.unknownData,
      ),
      'unknown column': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [
                {'key': 'a', 'value': 'b', 'extra': 1},
              ],
            },
          ),
        ),
        ImportProblem.unknownData,
      ),
      'table is not a list': (
        () => _docZip(_doc(tables: {'settings': {}})),
        ImportProblem.damaged,
      ),
      'row is not an object': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [5],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'list value': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [
                {
                  'key': 'a',
                  'value': [1],
                },
              ],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'object value': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [
                {
                  'key': 'a',
                  'value': {'x': 1},
                },
              ],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'boolean value': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [
                {'key': 'a', 'value': true},
              ],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'missing required column': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [
                {'key': 'a'},
              ],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'two workouts with no started_at_ms': (
        () => _docZip(
          _doc(
            tables: {
              'workouts': [
                {'id': 1, 'local_date': '2026-01-01', 'tz_offset_minutes': 0},
                {'id': 2, 'local_date': '2026-01-01', 'tz_offset_minutes': 0},
              ],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'foreign key to a missing row': (
        () => _docZip(
          _doc(
            tables: {
              'meal_entries': [
                {
                  'meal_id': 999,
                  'position': 0,
                  'food_ref': 'usda:1',
                  'food_name': 'x',
                  'quantity': 1,
                  'unit_label': 'g',
                  'base_quantity': 1,
                  'base_unit': 'g',
                },
              ],
            },
          ),
        ),
        ImportProblem.brokenLinks,
      ),
      'string in a REAL column': (
        () => _docZip(
          _doc(
            tables: {
              'weight_entries': [_weight(weightKg: 'eighty')],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'string in an INTEGER column': (
        () => _docZip(
          _doc(
            tables: {
              'weight_entries': [_weight(measuredAtMs: '5')],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'fraction in an INTEGER column': (
        () => _docZip(
          _doc(
            tables: {
              'weight_entries': [_weight(measuredAtMs: 5.5)],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'fraction in a boolean column': (
        () => _docZip(
          _doc(
            tables: {
              'foods': [_food(1)..['archived'] = 0.5],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'boolean column holding 2': (
        () => _docZip(
          _doc(
            tables: {
              'foods': [_food(1)..['archived'] = 2],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'number in a TEXT column': (
        () => _docZip(
          _doc(
            tables: {
              'weight_entries': [_weight(localDate: 20260101)],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'null in a required column': (
        () => _docZip(
          _doc(
            tables: {
              'weight_entries': [_weight(weightKg: null)],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
      'no tables at all': (
        () => _docZip(_doc(tables: {}, fillMissing: false)),
        ImportProblem.incomplete,
      ),
      'one table missing': (
        () => _docZip(
          _doc(
            tables: {for (final n in _tableNames.skip(1)) n: <Object?>[]},
            fillMissing: false,
          ),
        ),
        ImportProblem.incomplete,
      ),
      'duplicate unique value': (
        () => _docZip(
          _doc(
            tables: {
              'foods': [_food(1, barcode: '123'), _food(2, barcode: '123')],
            },
          ),
        ),
        ImportProblem.failed,
      ),
      'duplicate primary key': (
        () => _docZip(
          _doc(
            tables: {
              'settings': [
                {'key': 'a', 'value': '1'},
                {'key': 'a', 'value': '2'},
              ],
            },
          ),
        ),
        ImportProblem.failed,
      ),
    };

    for (final c in cases.entries) {
      test(c.key, () async {
        await _fill(db);
        final before = await _snapshot(db);
        final reason = isA<ImportException>().having(
          (e) => e.reason,
          'reason',
          c.value.$2,
        );
        // The check means "this file will import": same refusal, same reason.
        await expectLater(checkExport(c.value.$1()), throwsA(reason));
        expect(await _snapshot(db), before);
        await expectLater(importArchive(db, c.value.$1()), throwsA(reason));
        expect(await _snapshot(db), before);
        // And the database is still usable: a write and a transaction work.
        await db.transaction(() => db.setRestAlert(false));
        expect(await db.getRestAlert(), isFalse);
      });
    }

    test('error messages do not contain the data', () async {
      await expectLater(
        importArchive(
          db,
          _docZip(
            _doc(
              tables: {
                'foods': [
                  _food(1, name: 'SECRET-NAME', barcode: 'SECRET-CODE'),
                  _food(2, name: 'SECRET-NAME', barcode: 'SECRET-CODE'),
                ],
              },
            ),
          ),
        ),
        throwsA(
          isA<ImportException>().having(
            (e) => e.message,
            'message',
            isNot(contains('SECRET')),
          ),
        ),
      );
    });
  });

  group('export file', () {
    late Archive archive;
    late Map<String, dynamic> json;

    setUp(() async {
      await _fill(db);
      archive = ZipDecoder().decodeBytes(
        await exportArchive(db, now: _now, appVersion: '1.2.3'),
      );
      json = jsonDecode(_text(archive, 'daybook.json')) as Map<String, dynamic>;
    });

    test('daybook.json header', () {
      expect(json['format'], 'daybook-export');
      expect(json['formatVersion'], 1);
      expect(json['schemaVersion'], db.schemaVersion);
      expect(json['exportedAt'], '2026-11-08T12:30:15.000Z');
      expect(json['app'], 'Daybook 1.2.3');
      expect(
        (json['tables'] as Map).keys.toSet(),
        db.allTables.map((t) => t.actualTableName).toSet(),
      );
    });

    test('has one csv per table with a header matching the columns', () {
      for (final t in db.allTables) {
        final name = t.actualTableName;
        expect(archive.findFile('csv/$name.csv'), isNotNull, reason: name);
        final header = _text(archive, 'csv/$name.csv').split('\r\n').first;
        expect(header, t.$columns.map((c) => c.name).join(','));
      }
    });

    test('csv escapes commas, quotes and newlines', () {
      final foods = _text(archive, 'csv/foods.csv');
      expect(foods, contains('"Café 日本 🍙, ""quoted""\r\nsecond line\nthird"'));
      expect(foods, contains('"Brand, Inc."'));
      expect(foods.endsWith('\r\n'), isTrue);
    });

    test('toCsv writes RFC 4180', () {
      expect(
        toCsv(
          ['a', 'b'],
          [
            {'a': 'x,y', 'b': 'say "hi"'},
            {'a': 'one\ntwo', 'b': null},
            {'a': 1.5, 'b': ''},
            {'a': 'cr\rhere', 'b': 'plain'},
          ],
        ),
        'a,b\r\n'
        '"x,y","say ""hi"""\r\n'
        '"one\ntwo",\r\n'
        '1.5,\r\n'
        '"cr\rhere",plain\r\n',
      );
    });

    test('README.txt explains the files and the Open Food Facts license', () {
      final readme = _text(archive, 'README.txt');
      expect(readme, contains('daybook.json'));
      expect(readme, contains('https://openfoodfacts.org'));
      expect(readme, contains('Open Database License (ODbL) v1.0'));
      expect(readme.contains('—'), isFalse);
      expect(readme.contains('-' * 2), isFalse);
    });

    test('is deterministic for the same data and time', () async {
      final a = await exportArchive(db, now: _now, appVersion: '1.2.3');
      final b = await exportArchive(db, now: _now, appVersion: '1.2.3');
      expect(a, b);
    });
  });

  Map<String, Object?> mealRow(Object? slot) => {
    'local_date': '2026-01-01',
    'slot_id': slot,
    'logged_at_ms': 1,
    'tz_offset_minutes': 0,
  };
  Map<String, Object?> workoutRow(int id, int started, int? ended) => {
    'id': id,
    'local_date': '2026-01-01',
    'started_at_ms': started,
    'ended_at_ms': ended,
    'tz_offset_minutes': 0,
  };
  Map<String, Object?> setRow(int workout, int? done) => {
    'workout_id': workout,
    'position': 0,
    'exercise_ref': 'x',
    'exercise_name': 'x',
    'completed_at_ms': done,
  };
  Map<String, Object?> goalRow({Object? calories = 2000, Object? protein}) => {
    'id': 1,
    'effective_from': '2026-01-01',
    'calorie_mode': 'fixed',
    'calories': calories,
    'activity_factor': 1.2,
    'target_kg_per_week': 0,
    'macro_mode': 'grams',
    'protein_target': protein,
  };
  Map<String, Object?> cardioRow({int duration = 600}) => {
    'local_date': '2026-01-01',
    'started_at_ms': 5,
    'tz_offset_minutes': 0,
    'activity_name': 'Walk',
    'duration_seconds': duration,
  };
  Map<String, Object?> entryRow(
    int parentId, {
    required num quantity,
    String parentColumn = 'meal_id',
  }) => {
    parentColumn: parentId,
    'position': 0,
    'food_ref': 'usda:1',
    'food_name': 'x',
    'quantity': quantity,
    'unit_label': 'g',
    'base_quantity': 1,
    'base_unit': 'g',
  };
  Map<String, Object?> slotRow(int id) => {
    'id': id,
    'name': 'Slot $id',
    'position': id,
  };

  test('export file name is daybook-YYYY-MM-DD.zip from the local date', () {
    // 03:00 UTC on Nov 2 is 9:00 pm on Nov 1 at UTC-6.
    final at = Now(
      utcMs: DateTime.utc(2026, 11, 2, 3).millisecondsSinceEpoch,
      offsetMinutes: -360,
    );
    expect(exportFileName(at), 'daybook-2026-11-01.zip');
    final jan = Now(
      utcMs: DateTime.utc(2026, 1, 5, 12).millisecondsSinceEpoch,
      offsetMinutes: 0,
    );
    expect(exportFileName(jan), 'daybook-2026-01-05.zip');
  });

  group('checkExport', () {
    test('returns the date and the counts, and writes nothing', () async {
      await _fill(db);
      final bytes = await exportArchive(db, now: _now, appVersion: '1');
      final other = _newDb();
      addTearDown(other.close);
      await other.customStatement(
        "INSERT INTO foods VALUES (77,'custom','Only here',NULL,NULL,100,'g',NULL,0,1,1)",
      );
      final before = await _snapshot(other);
      final check = await checkExport(bytes);
      expect(check.exportedAt, _now);
      // The fixture has 2 meals, 3 weigh-ins (1 deleted), 2 workouts and 2
      // cardio sessions (1 deleted: session 1).
      expect(check.counts.meals, 2);
      expect(check.counts.weighIns, 2);
      expect(check.counts.workouts, 2);
      expect(check.counts.cardioSessions, 1);
      expect(await _snapshot(other), before);
    });

    test('current counts match the file counts for the same data', () async {
      await _fill(db);
      final now = await currentDataCounts(db);
      final file = (await checkExport(
        await exportArchive(db, now: _now, appVersion: '1'),
      )).counts;
      expect(
        (now.meals, now.weighIns, now.workouts, now.cardioSessions),
        (file.meals, file.weighIns, file.workouts, file.cardioSessions),
      );
      await db.customStatement('DELETE FROM meals');
      expect((await currentDataCounts(db)).meals, 0);
    });

    final reasons = <String, (List<int> Function(), ImportProblem)>{
      'not a zip': (() => utf8.encode('not a zip'), ImportProblem.notExport),
      'no daybook.json': (
        () => _zip({'a.json': '{}'}),
        ImportProblem.notExport,
      ),
      'damaged JSON': (
        () => _zip({'daybook.json': '{"format": '}),
        ImportProblem.damaged,
      ),
      'wrong format': (
        () => _docZip(_doc(format: 'x')),
        ImportProblem.notExport,
      ),
      'format version 2': (
        () => _docZip(_doc(formatVersion: 2)),
        ImportProblem.unsupportedFormat,
      ),
      'newer schema': (
        () => _docZip(_doc(schemaVersion: 2)),
        ImportProblem.newerVersion,
      ),
      'a table missing': (
        () => _docZip(
          _doc(
            tables: {for (final n in _tableNames.skip(1)) n: <Object?>[]},
            fillMissing: false,
          ),
        ),
        ImportProblem.incomplete,
      ),
      'unknown table': (
        () => _docZip(_doc(tables: {'secrets': []})),
        ImportProblem.unknownData,
      ),
      'a string where a number goes': (
        () => _docZip(
          _doc(
            tables: {
              'weight_entries': [_weight(weightKg: 'x')],
            },
          ),
        ),
        ImportProblem.damaged,
      ),
    };
    for (final c in reasons.entries) {
      test(
        'refuses ${c.key} with its reason, in check and in import',
        () async {
          await _fill(db);
          final before = await _snapshot(db);
          final bytes = c.value.$1();
          final reason = isA<ImportException>().having(
            (e) => e.reason,
            'reason',
            c.value.$2,
          );
          await expectLater(checkExport(bytes), throwsA(reason));
          await expectLater(importArchive(db, bytes), throwsA(reason));
          expect(await _snapshot(db), before);
        },
      );
    }

    test('refusal messages never hold file contents', () async {
      final bytes = _docZip(
        _doc(
          tables: {
            'goals': [goalRow(calories: 0)..['macro_mode'] = 'SECRET-MODE'],
          },
        ),
      );
      await expectLater(
        checkExport(bytes),
        throwsA(
          isA<ImportException>().having(
            (e) => e.message,
            'message',
            isNot(contains('SECRET')),
          ),
        ),
      );
    });
  });

  group('import refuses rows that would break the app', () {
    final bad =
        <String, (Map<String, List<Map<String, Object?>>>, ImportProblem)>{
          'calorie goal of zero': (
            {
              'goals': [goalRow(calories: 0)],
            },
            ImportProblem.badValues,
          ),
          'negative calorie goal': (
            {
              'goals': [goalRow(calories: -1500)],
            },
            ImportProblem.badValues,
          ),
          'negative protein': (
            {
              'goals': [goalRow(protein: -1)],
            },
            ImportProblem.badValues,
          ),
          'weigh-in of 10 kg': (
            {
              'weight_entries': [_weight(weightKg: 10)],
            },
            ImportProblem.badValues,
          ),
          'weigh-in of 500 kg': (
            {
              'weight_entries': [_weight(weightKg: 500)],
            },
            ImportProblem.badValues,
          ),
          'weigh-in just under the lower limit': (
            {
              'weight_entries': [_weight(weightKg: lbToKg(50.0) - 0.1)],
            },
            ImportProblem.badValues,
          ),
          'weigh-in just over the upper limit': (
            {
              'weight_entries': [_weight(weightKg: lbToKg(1000.0) + 0.2)],
            },
            ImportProblem.badValues,
          ),
          'no slot that is not archived': (
            {
              'meal_slots': [slotRow(1)..['archived'] = 1],
            },
            ImportProblem.badValues,
          ),
          'no slots at all': (
            {'meal_slots': <Map<String, Object?>>[]},
            ImportProblem.badValues,
          ),
          'rule at minute -1': (
            {
              'meal_slot_rules': [
                {'start_minute': -1, 'slot_id': 1},
              ],
            },
            ImportProblem.badValues,
          ),
          'rule at minute 1440': (
            {
              'meal_slot_rules': [
                {'start_minute': 1440, 'slot_id': 1},
              ],
            },
            ImportProblem.badValues,
          ),
          'id of 0': (
            {
              'foods': [_food(0)],
            },
            ImportProblem.badValues,
          ),
          'negative id': (
            {
              'workouts': [workoutRow(-3, 5, 9)],
            },
            ImportProblem.badValues,
          ),
          'id over 2^53': (
            {
              'workouts': [workoutRow(9007199254740993, 5, 9)],
            },
            ImportProblem.badValues,
          ),
          'two workouts with no end time': (
            {
              'workouts': [workoutRow(1, 100, null), workoutRow(2, 200, null)],
            },
            ImportProblem.badValues,
          ),
          'negative workout kcal_estimated': (
            {
              'workouts': [workoutRow(1, 5, 9)..['kcal_estimated'] = -1],
            },
            ImportProblem.badValues,
          ),
          'negative workout kcal_override': (
            {
              'workouts': [workoutRow(1, 5, 9)..['kcal_override'] = -1],
            },
            ImportProblem.badValues,
          ),
          'negative cardio kcal_estimated': (
            {
              'cardio_sessions': [cardioRow()..['kcal_estimated'] = -1],
            },
            ImportProblem.badValues,
          ),
          'negative cardio kcal_override': (
            {
              'cardio_sessions': [cardioRow()..['kcal_override'] = -1],
            },
            ImportProblem.badValues,
          ),
          'cardio duration of 0': (
            {
              'cardio_sessions': [cardioRow(duration: 0)],
            },
            ImportProblem.badValues,
          ),
          'cardio duration below 0': (
            {
              'cardio_sessions': [cardioRow(duration: -60)],
            },
            ImportProblem.badValues,
          ),
          'negative reps': (
            {
              'workouts': [workoutRow(1, 5, 9)],
              'workout_sets': [setRow(1, 6)..['reps'] = -1],
            },
            ImportProblem.badValues,
          ),
          'negative set weight': (
            {
              'workouts': [workoutRow(1, 5, 9)],
              'workout_sets': [setRow(1, 6)..['weight_kg'] = -0.5],
            },
            ImportProblem.badValues,
          ),
          'negative meal entry quantity': (
            {
              'meals': [mealRow(1)..['id'] = 1],
              'meal_entries': [entryRow(1, quantity: -1)],
            },
            ImportProblem.badValues,
          ),
          'negative saved meal item quantity': (
            {
              'saved_meals': [
                {'id': 1, 'name': 'x', 'created_at_ms': 1},
              ],
              'saved_meal_items': [entryRow(1, quantity: -1, parentColumn: 'saved_meal_id')],
            },
            ImportProblem.badValues,
          ),
          'meal in a slot that is not in the file': (
            {
              'meals': [mealRow(9)],
            },
            ImportProblem.brokenLinks,
          ),
          'set in a workout that is not in the file': (
            {
              'workout_sets': [setRow(9, null)],
            },
            ImportProblem.brokenLinks,
          ),
        };
    for (final c in bad.entries) {
      test(c.key, () async {
        await _fill(db);
        final before = await _snapshot(db);
        final bytes = _docZip(_doc(tables: c.value.$1));
        await expectLater(
          checkExport(bytes),
          throwsA(
            isA<ImportException>().having(
              (e) => e.reason,
              'reason',
              c.value.$2,
            ),
          ),
        );
        await expectLater(
          importArchive(db, bytes),
          throwsA(
            isA<ImportException>().having(
              (e) => e.reason,
              'reason',
              c.value.$2,
            ),
          ),
        );
        expect(await _snapshot(db), before);
      });
    }

    test('infinity in a number is refused', () async {
      await _fill(db);
      final before = await _snapshot(db);
      final json = jsonEncode(
        _doc(
          tables: {
            'goals': [goalRow(protein: 12345.5)],
          },
        ),
      ).replaceAll('12345.5', '1e999');
      await expectLater(
        importArchive(db, _zip({'daybook.json': json})),
        throwsA(isA<ImportException>()),
      );
      expect(await _snapshot(db), before);
    });

    test(
      'rows that are in range, and a deleted weigh-in out of range, import',
      () async {
        final slot = slotRow(1);
        await importArchive(
          db,
          _docZip(
            _doc(
              tables: {
                'meal_slots': [slot],
                'meals': [mealRow(1)],
                'workouts': [workoutRow(1, 5, 9)],
                'workout_sets': [setRow(1, 6)],
                'goals': [goalRow(protein: 0)],
                // The real stored limits: 50.0 lb and 1,000.0 lb in kilograms.
                'weight_entries': [
                  _weight(weightKg: lbToKg(50.0)),
                  _weight(weightKg: lbToKg(1000.0))..['measured_at_ms'] = 6,
                  _weight(weightKg: 22.7)..['measured_at_ms'] = 9,
                  _weight(weightKg: 453.6)..['measured_at_ms'] = 10,
                  _weight(weightKg: 3)
                    ..['measured_at_ms'] = 7
                    ..['deleted_at_ms'] = 8,
                ],
                // Zero is fine, and a deleted session is never checked.
                'cardio_sessions': [
                  cardioRow(duration: 1)..['kcal_estimated'] = 0,
                  cardioRow(duration: 0)
                    ..['started_at_ms'] = 6
                    ..['kcal_override'] = -5
                    ..['deleted_at_ms'] = 7,
                ],
                'meal_entries': [entryRow(1, quantity: 0)],
              },
            ),
          ),
        );
        expect((await currentDataCounts(db)).weighIns, 4);
      },
    );

    test('a failure part way leaves every table as it was', () async {
      await _fill(db);
      final before = await _snapshot(db);
      final bytes = _docZip(
        _doc(
          tables: {
            'foods': [_food(1), _food(2)],
            'weight_entries': [_weight()],
            // Passes every check, fails on the second insert.
            'settings': [
              {'key': 'a', 'value': '1'},
              {'key': 'a', 'value': '2'},
            ],
          },
        ),
      );
      await expectLater(
        importArchive(db, bytes),
        throwsA(
          isA<ImportException>().having(
            (e) => e.reason,
            'reason',
            ImportProblem.failed,
          ),
        ),
      );
      expect(await _snapshot(db), before);
    });
  });

  group('device-only settings', () {
    List<int> fileWith(Object? restAlert) => _docZip(
      _doc(
        tables: {
          'settings': [
            {'key': 'units', 'value': 'metric'},
            if (restAlert != null) {'key': 'rest_alert', 'value': restAlert},
          ],
        },
      ),
    );

    Future<Map<String, String>> settingsOf(AppDatabase d) async => {
      for (final r in await d.select(d.settings).get()) r.key: r.value,
    };

    test('this phone keeps rest_alert on when the file has it off', () async {
      await db.setRestAlert(true);
      await importArchive(db, fileWith('off'));
      expect(await db.getRestAlert(), isTrue);
      expect(await settingsOf(db), {'units': 'metric', 'rest_alert': 'on'});
    });

    test('this phone keeps rest_alert on when the file has none', () async {
      await db.setRestAlert(true);
      await importArchive(db, fileWith(null));
      expect(await db.getRestAlert(), isTrue);
    });

    test('a file with rest_alert on does not turn it on', () async {
      await importArchive(db, fileWith('on'));
      expect(await db.getRestAlert(), isFalse);
      expect((await settingsOf(db)).containsKey('rest_alert'), isFalse);
      await db.setRestAlert(false);
      await importArchive(db, fileWith('on'));
      expect(await settingsOf(db), {'units': 'metric', 'rest_alert': 'off'});
    });

    test('every device-only key is kept, others are replaced', () async {
      for (final k in deviceOnlySettingKeys) {
        await db.customStatement('INSERT OR REPLACE INTO settings VALUES (?,?)', [
          k,
          'phone-$k',
        ]);
      }
      await importArchive(
        db,
        _docZip(
          _doc(
            tables: {
              'settings': [
                for (final k in deviceOnlySettingKeys) {'key': k, 'value': 'file'},
                {'key': 'note', 'value': 'from file'},
              ],
            },
          ),
        ),
      );
      expect(await settingsOf(db), {
        // The health last-read times are kept out of the file but then cleared.
        for (final k in deviceOnlySettingKeys)
          if (!clearedOnImportSettingKeys.contains(k)) k: 'phone-$k',
        'note': 'from file',
      });
    });
  });

  group('running workouts', () {
    test('one running workout from long ago is kept as it is', () async {
      await importArchive(
        db,
        _docZip(
          _doc(
            tables: {
              'workouts': [workoutRow(1, 100, null), workoutRow(2, 50, 60)],
            },
          ),
        ),
      );
      final rows = {
        for (final r in await db.select(db.workouts).get()) r.id: r.endedAtMs,
      };
      expect(rows, {1: null, 2: 60});
    });
  });

  test('a row with a negative key is exported and survives a round trip',
      () async {
    await db.customStatement(
      "INSERT INTO profile (id, sex, height_cm) VALUES (-5, 'male', 170)",
    );
    final zip = await exportArchive(db, now: _now, appVersion: '1');
    final json = jsonDecode(_text(ZipDecoder().decodeBytes(zip), 'daybook.json'))
        as Map<String, dynamic>;
    final rows = (json['tables'] as Map)['profile'] as List;
    expect([for (final r in rows) (r as Map)['id']], [-5]);
    final other = _newDb();
    addTearDown(other.close);
    await importArchive(other, zip);
    final back = await other.customSelect('SELECT id FROM profile').get();
    expect([for (final r in back) r.read<int>('id')], [-5]);
  });

  test('a table longer than one read chunk is exported whole and in order',
      () async {
    await _fill(db);
    // More weigh-ins than the 5,000 rows one chunk reads, so the read is
    // repeated and the chunks are joined.
    await db.batch((b) {
      for (var i = 0; i < 5200; i++) {
        b.customStatement(
          'INSERT INTO weight_entries (local_date, measured_at_ms, '
          'tz_offset_minutes, weight_kg, created_at_ms, updated_at_ms) '
          "VALUES ('d$i', $i, 0, 70.5, 1, 1)",
        );
      }
    });
    final zip = await exportArchive(db, now: _now, appVersion: '1');
    final archive = ZipDecoder().decodeBytes(zip);
    final json = jsonDecode(_text(archive, 'daybook.json'))
        as Map<String, dynamic>;
    final rows = (json['tables'] as Map)['weight_entries'] as List;
    final stored = await db
        .customSelect('SELECT count(*) AS n FROM weight_entries')
        .getSingle();
    expect(rows, hasLength(stored.read<int>('n')));
    expect(rows.length, greaterThan(5200));
    final ids = [for (final r in rows) (r as Map)['id'] as int];
    expect(ids, [...ids]..sort());
    expect(ids.toSet(), hasLength(ids.length));
    final other = _newDb();
    addTearDown(other.close);
    await importArchive(other, zip);
    expect(
      (await other.customSelect('SELECT count(*) AS n FROM weight_entries')
              .getSingle())
          .read<int>('n'),
      rows.length,
    );
  });

  group('size caps', () {
    test('a zip over the cap is refused before it is opened', () async {
      final bytes = await exportArchive(db, now: _now, appVersion: '1');
      final tooLarge = isA<ImportException>().having(
        (e) => e.reason,
        'reason',
        ImportProblem.tooLarge,
      );
      await expectLater(
        importArchive(db, bytes, maxBytes: bytes.length - 1),
        throwsA(tooLarge),
      );
      await expectLater(
        checkExport(bytes, maxBytes: bytes.length - 1),
        throwsA(tooLarge),
      );
    });

    test('daybook.json over the cap is refused from its declared size', () async {
      // Compresses to almost nothing, so only the declared size can catch it.
      final bytes = _docZip({..._doc(), 'padding': 'a' * 200000});
      expect(bytes.length, lessThan(50000));
      await importArchive(db, bytes, maxBytes: 300000);
      await expectLater(
        importArchive(db, bytes, maxBytes: 50000),
        throwsA(
          isA<ImportException>().having(
            (e) => e.reason,
            'reason',
            ImportProblem.tooLarge,
          ),
        ),
      );
    });
  });
}
