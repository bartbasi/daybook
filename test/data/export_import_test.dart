// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/export_import.dart';
import 'package:daybook/data/settings_data.dart';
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
    'INSERT INTO exercises VALUES (?,?,?,?,?,?,?)',
    [1, 'Bench 日本', null, 'chest', '', null, 0],
  ),
  ('INSERT INTO routines VALUES (?,?,?,?,?)', [1, 'Push', 0, 0, 1786000000000]),
  (
    'INSERT INTO routine_exercises VALUES (?,?,?,?,?,?,?)',
    [1, 1, 0, 'local:1', 'Bench', 3, null],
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
      ? {for (final n in _tableNames) n: <Object?>[], ...tables}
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
        t.actualTableName == 'weight_entries' ? 1 : 0,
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
    final cases = <String, List<int> Function()>{
      'not a zip': () => utf8.encode('this is just text, not a zip file'),
      'empty bytes': () => <int>[],
      'zip without daybook.json': () => _zip({'other.json': '{}'}),
      'bad JSON': () => _zip({'daybook.json': '{"format": '}),
      'JSON that is not an object': () => _zip({'daybook.json': '[1,2]'}),
      'wrong format string': () => _docZip(_doc(format: 'something-else')),
      'formatVersion 2': () => _docZip(_doc(formatVersion: 2)),
      'newer schemaVersion': () => _docZip(_doc(schemaVersion: 2)),
      'schemaVersion not a number': () => _docZip(_doc(schemaVersion: 'one')),
      'tables is not an object': () => _docZip(_doc(tables: [])),
      'unknown table': () => _docZip(_doc(tables: {'secrets': []})),
      'unknown column': () => _docZip(
        _doc(
          tables: {
            'settings': [
              {'key': 'a', 'value': 'b', 'extra': 1},
            ],
          },
        ),
      ),
      'table is not a list': () => _docZip(_doc(tables: {'settings': {}})),
      'row is not an object': () => _docZip(
        _doc(
          tables: {
            'settings': [5],
          },
        ),
      ),
      'list value': () => _docZip(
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
      'object value': () => _docZip(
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
      'boolean value': () => _docZip(
        _doc(
          tables: {
            'settings': [
              {'key': 'a', 'value': true},
            ],
          },
        ),
      ),
      'missing required column': () => _docZip(
        _doc(
          tables: {
            'settings': [
              {'key': 'a'},
            ],
          },
        ),
      ),
      'foreign key to a missing row': () => _docZip(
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
      'string in a REAL column': () => _docZip(
        _doc(
          tables: {
            'weight_entries': [_weight(weightKg: 'eighty')],
          },
        ),
      ),
      'string in an INTEGER column': () => _docZip(
        _doc(
          tables: {
            'weight_entries': [_weight(measuredAtMs: '5')],
          },
        ),
      ),
      'fraction in an INTEGER column': () => _docZip(
        _doc(
          tables: {
            'weight_entries': [_weight(measuredAtMs: 5.5)],
          },
        ),
      ),
      'fraction in a boolean column': () => _docZip(
        _doc(
          tables: {
            'foods': [_food(1)..['archived'] = 0.5],
          },
        ),
      ),
      'number in a TEXT column': () => _docZip(
        _doc(
          tables: {
            'weight_entries': [_weight(localDate: 20260101)],
          },
        ),
      ),
      'null in a required column': () => _docZip(
        _doc(
          tables: {
            'weight_entries': [_weight(weightKg: null)],
          },
        ),
      ),
      'no tables at all': () => _docZip(_doc(tables: {}, fillMissing: false)),
      'one table missing': () => _docZip(
        _doc(
          tables: {for (final n in _tableNames.skip(1)) n: <Object?>[]},
          fillMissing: false,
        ),
      ),
      'duplicate unique value': () => _docZip(
        _doc(
          tables: {
            'foods': [_food(1, barcode: '123'), _food(2, barcode: '123')],
          },
        ),
      ),
      'duplicate primary key': () => _docZip(
        _doc(
          tables: {
            'settings': [
              {'key': 'a', 'value': '1'},
              {'key': 'a', 'value': '2'},
            ],
          },
        ),
      ),
    };

    for (final c in cases.entries) {
      test(c.key, () async {
        await _fill(db);
        final before = await _snapshot(db);
        await expectLater(
          importArchive(db, c.value()),
          throwsA(isA<ImportException>()),
        );
        expect(await _snapshot(db), before);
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
      final check = checkExport(other, bytes);
      expect(check.exportedAt, _now);
      // The fixture has 2 meals, 2 weigh-ins (1 deleted), 2 workouts and 2
      // cardio sessions (1 deleted: session 1).
      expect(check.counts.meals, 2);
      expect(check.counts.weighIns, 1);
      expect(check.counts.workouts, 2);
      expect(check.counts.cardioSessions, 1);
      expect(await _snapshot(other), before);
    });

    test('current counts match the file counts for the same data', () async {
      await _fill(db);
      final now = await currentDataCounts(db);
      final file = checkExport(
        db,
        await exportArchive(db, now: _now, appVersion: '1'),
      ).counts;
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
          expect(() => checkExport(db, bytes), throwsA(reason));
          await expectLater(importArchive(db, bytes), throwsA(reason));
          expect(await _snapshot(db), before);
        },
      );
    }

    test('refusal messages never hold file contents', () {
      final bytes = _docZip(
        _doc(
          tables: {
            'goals': [goalRow(calories: 0)..['macro_mode'] = 'SECRET-MODE'],
          },
        ),
      );
      expect(
        () => checkExport(db, bytes),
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
        expect(
          () => checkExport(db, bytes),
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
                'weight_entries': [
                  _weight(weightKg: 22.7),
                  _weight(weightKg: 453.6)..['measured_at_ms'] = 6,
                  _weight(weightKg: 3)
                    ..['measured_at_ms'] = 7
                    ..['deleted_at_ms'] = 8,
                ],
              },
            ),
          ),
        );
        expect((await currentDataCounts(db)).weighIns, 2);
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

  group('device settings and workouts', () {
    test(
      'rest_alert is off after an import, other settings are kept',
      () async {
        await _fill(db);
        final bytes = await exportArchive(db, now: _now, appVersion: '1');
        final other = _newDb();
        addTearDown(other.close);
        await other.setRestAlert(true);
        await importArchive(other, bytes);
        expect(await other.getRestAlert(), isFalse);
        final keys = {
          for (final r in await other.select(other.settings).get())
            r.key: r.value,
        };
        expect(keys, {'units': 'imperial', 'note': 'a,b "c"\r\nd'});
      },
    );

    test('only the latest running workout stays running', () async {
      await importArchive(
        db,
        _docZip(
          _doc(
            tables: {
              'workouts': [
                workoutRow(1, 100, null),
                workoutRow(2, 300, null),
                workoutRow(3, 200, null),
                workoutRow(4, 50, 60),
              ],
              'workout_sets': [setRow(1, 150), setRow(1, 120), setRow(3, null)],
            },
          ),
        ),
      );
      final rows = {
        for (final r in await db.select(db.workouts).get()) r.id: r.endedAtMs,
      };
      // 1 ends at its last logged set, 3 had none so ends at its start.
      expect(rows, {1: 150, 2: null, 3: 200, 4: 60});
    });

    test('one running workout from long ago is kept as it is', () async {
      await importArchive(
        db,
        _docZip(
          _doc(
            tables: {
              'workouts': [workoutRow(1, 100, null)],
            },
          ),
        ),
      );
      expect((await db.select(db.workouts).getSingle()).endedAtMs, isNull);
    });
  });
}
