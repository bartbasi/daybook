// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// Not a strict budget: it times the check, the import and the export of a heavy
// backup and prints the numbers. CI runs benchmark tests alone (see dart_test.yaml).
@Tags(['benchmark'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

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

/// Runs [work] while a timer on this isolate ticks every 10 ms, and returns the
/// longest gap between ticks in milliseconds. A blocked isolate shows as a big
/// gap.
Future<int> _longestGap(Future<void> Function() work) async {
  final clock = Stopwatch()..start();
  var last = 0;
  var longest = 0;
  final timer = Timer.periodic(const Duration(milliseconds: 10), (_) {
    final now = clock.elapsedMilliseconds;
    if (now - last > longest) longest = now - last;
    last = now;
  });
  try {
    await work();
  } finally {
    timer.cancel();
  }
  // The gap from the last tick to the end counts too.
  final end = clock.elapsedMilliseconds - last;
  return end > longest ? end : longest;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late List<int> bytes;
  setUpAll(() {
    final db = AppDatabase(NativeDatabase.memory());
    bytes = _backup(db);
    db.close();
  });

  // Phones have far less memory than this machine: print what the process
  // peaked at (all isolates together).
  void printMemory(String when) {
    // ignore: avoid_print
    print(
      'export benchmark: $when rss ${ProcessInfo.currentRss ~/ 1048576} MB, '
      'peak ${ProcessInfo.maxRss ~/ 1048576} MB',
    );
  }

  // The longest the screen may freeze. Android shows "not responding" after
  // about 5 s; this machine is slow and shared, so 500 ms is generous.
  const maxGapMs = 500;

  test('check and import of a three year backup', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final rows = _days * _mealsPerDay * _entriesPerMeal * _nutrientsPerEntry;
    printMemory('before');

    final t1 = Stopwatch()..start();
    final check = await checkExport(bytes);
    t1.stop();
    printMemory('after check');
    final t2 = Stopwatch()..start();
    await importArchive(db, bytes);
    t2.stop();
    printMemory('after import');

    // ignore: avoid_print
    print(
      'export benchmark: zip ${(bytes.length / 1048576).toStringAsFixed(1)} MB, '
      '$rows nutrient rows, checkExport ${t1.elapsedMilliseconds} ms, '
      'importArchive ${t2.elapsedMilliseconds} ms',
    );
    expect(check.counts.meals, _days * _mealsPerDay);
    expect((await currentDataCounts(db)).meals, _days * _mealsPerDay);
  }, timeout: const Timeout(Duration(minutes: 15)));

  test('checkExport does not block the main isolate', () async {
    late ExportCheck check;
    final gap = await _longestGap(() async => check = await checkExport(bytes));
    // ignore: avoid_print
    print('export benchmark: checkExport longest main isolate gap $gap ms');
    expect(check.counts.meals, _days * _mealsPerDay);
    expect(gap, lessThan(maxGapMs));
  }, timeout: const Timeout(Duration(minutes: 15)));

  test('importArchive does not block the main isolate', () async {
    // The way the app opens its database: SQLite on its own isolate.
    final dir = Directory.systemTemp.createTempSync('daybook_bench');
    final db = AppDatabase(
      NativeDatabase.createInBackground(File('${dir.path}/bench.db')),
    );
    addTearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });
    await db.customSelect('SELECT 1').get(); // open it before timing
    final gap = await _longestGap(() => importArchive(db, bytes));
    // ignore: avoid_print
    print('export benchmark: importArchive longest main isolate gap $gap ms');
    expect((await currentDataCounts(db)).meals, _days * _mealsPerDay);
    expect(gap, lessThan(maxGapMs));
  }, timeout: const Timeout(Duration(minutes: 15)));

  test('exportArchive does not block the main isolate', () async {
    // The way the app opens its database: SQLite on its own isolate.
    final dir = Directory.systemTemp.createTempSync('daybook_bench');
    final db = AppDatabase(
      NativeDatabase.createInBackground(File('${dir.path}/bench.db')),
    );
    addTearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });
    await importArchive(db, bytes);
    // One small export first, not timed, so the test run's own first-use
    // compiling of the export code is not counted as a frozen screen. A
    // phone runs code that is compiled ahead of time.
    final small = AppDatabase(NativeDatabase.memory());
    await exportArchive(
      small,
      now: DateTime.utc(2026, 11, 12, 8),
      appVersion: '1.0.0',
    );
    await small.close();
    printMemory('before export');
    final clock = Stopwatch()..start();
    late List<int> zip;
    final gap = await _longestGap(
      () async => zip = await exportArchive(
        db,
        now: DateTime.utc(2026, 11, 12, 8),
        appVersion: '1.0.0',
      ),
    );
    clock.stop();
    printMemory('after export');
    // ignore: avoid_print
    print(
      'export benchmark: exportArchive ${clock.elapsedMilliseconds} ms, zip '
      '${(zip.length / 1048576).toStringAsFixed(1)} MB, longest main isolate '
      'gap $gap ms',
    );
    expect(gap, lessThan(maxGapMs));
    // What was exported is a backup that holds the same data.
    final check = await checkExport(zip);
    expect(check.counts.meals, _days * _mealsPerDay);
  }, timeout: const Timeout(Duration(minutes: 15)));
}
