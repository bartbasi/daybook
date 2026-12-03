// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// Not a strict budget: it times the check and the import of a heavy backup and
// prints the numbers. CI runs benchmark tests alone (see dart_test.yaml).
@Tags(['benchmark'])
library;

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/export_import.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// Three years, 4 meals a day with 4 entries each (16 a day), 80 nutrient rows
// on every entry, and a weigh-in a day.
const _days = 3 * 365;
const _mealsPerDay = 4;
const _entriesPerMeal = 4;
const _nutrientsPerEntry = 80;

List<int> _backup(AppDatabase db) {
  final b = StringBuffer(
    '{"format":"daybook-export","formatVersion":1,'
    '"schemaVersion":${db.schemaVersion},"tables":{',
  );
  var first = true;
  for (final t in db.allTables) {
    final name = t.actualTableName;
    if (!first) b.write(',');
    first = false;
    b.write('"$name":[');
    switch (name) {
      case 'meal_slots':
        b.write('{"id":1,"name":"Meals","position":0}');
      case 'weight_entries':
        for (var d = 0; d < _days; d++) {
          if (d > 0) b.write(',');
          b.write(
            '{"id":${d + 1},"local_date":"d$d","measured_at_ms":${d * 1000},'
            '"tz_offset_minutes":0,"weight_kg":${70 + d / 100},'
            '"created_at_ms":1,"updated_at_ms":1}',
          );
        }
      case 'meals':
        for (var m = 0; m < _days * _mealsPerDay; m++) {
          if (m > 0) b.write(',');
          b.write(
            '{"id":${m + 1},"local_date":"d${m ~/ _mealsPerDay}","slot_id":1,'
            '"logged_at_ms":$m,"tz_offset_minutes":0,"source_text":"two eggs"}',
          );
        }
      case 'meal_entries':
        for (var e = 0; e < _days * _mealsPerDay * _entriesPerMeal; e++) {
          if (e > 0) b.write(',');
          b.write(
            '{"id":${e + 1},"meal_id":${e ~/ _entriesPerMeal + 1},'
            '"position":${e % _entriesPerMeal},"food_ref":"usda:1",'
            '"food_name":"Egg","quantity":2.0,"unit_label":"each",'
            '"base_quantity":100.5,"base_unit":"g"}',
          );
        }
      case 'meal_entry_nutrients':
        const entries = _days * _mealsPerDay * _entriesPerMeal;
        for (var e = 1; e <= entries; e++) {
          for (var n = 0; n < _nutrientsPerEntry; n++) {
            if (e > 1 || n > 0) b.write(',');
            b.write(
              '{"entry_id":$e,"nutrient_id":${1000 + n},"amount":${e / 7 + n}}',
            );
          }
        }
    }
    b.write(']');
  }
  b.write('}}');
  final a = Archive()
    ..add(ArchiveFile.bytes('daybook.json', utf8.encode(b.toString())));
  return ZipEncoder().encode(a);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
    'check and import of a three year backup',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final bytes = _backup(db);
      final rows = _days * _mealsPerDay * _entriesPerMeal * _nutrientsPerEntry;

      final t1 = Stopwatch()..start();
      final check = await checkExport(bytes);
      t1.stop();
      final t2 = Stopwatch()..start();
      await importArchive(db, bytes);
      t2.stop();

      // ignore: avoid_print
      print(
        'export benchmark: zip ${(bytes.length / 1048576).toStringAsFixed(1)} MB, '
        '$rows nutrient rows, checkExport ${t1.elapsedMilliseconds} ms, '
        'importArchive ${t2.elapsedMilliseconds} ms',
      );
      expect(check.counts.meals, _days * _mealsPerDay);
      expect((await currentDataCounts(db)).meals, _days * _mealsPerDay);
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
