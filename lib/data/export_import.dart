// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show DriftSqlType, GeneratedColumn;

import '../app_info.dart';
import '../clock.dart';
import 'database.dart';

/// Why a file was refused, for a screen that words it its own way.
enum ImportProblem {
  /// Not a zip, no daybook.json in it, or JSON that is not a Daybook export.
  notExport,

  /// The JSON or a value in it is damaged or has the wrong type.
  damaged,

  /// A format version this app does not read.
  unsupportedFormat,

  /// Made by a newer version of the app.
  newerVersion,

  /// A table is missing.
  incomplete,

  /// A table or column this version does not have.
  unknownData,

  /// A value that would break the app (a goal, a weight out of range).
  badValues,

  /// A record that points to a record not in the file.
  brokenLinks,

  /// The file passed the checks but the write failed. Nothing changed.
  failed,
}

/// Thrown by [importArchive] and [checkExport] with a plain message that is
/// safe to show and a [reason]. Neither ever contains any of the user's data.
class ImportException implements Exception {
  ImportException(this.message, [this.reason = ImportProblem.damaged]);
  final String message;
  final ImportProblem reason;

  @override
  String toString() => message;
}

const _format = 'daybook-export';
const _formatVersion = 1;

const _readme =
    '''This file is an export of your $appName data.

daybook.json holds everything. It is the file $appName reads when you import.
The csv folder has the same data, one file per table, for spreadsheets.
$appName does not read the csv files.

Foods with kind "off" contain data from Open Food Facts (https://openfoodfacts.org),
available under the Open Database License (ODbL) v1.0.
''';

/// The name of an export file: `daybook-YYYY-MM-DD.zip`, the local date.
String exportFileName(Now now) => 'daybook-${now.localDate}.zip';

/// Everything the user has, as the bytes of one zip file.
Future<List<int>> exportArchive(
  AppDatabase db, {
  required DateTime now,
  required String appVersion,
}) async {
  final tables = <String, List<Map<String, Object?>>>{};
  final columns = <String, List<String>>{};
  // One transaction, so all tables come from the same moment.
  await db.transaction(() async {
    for (final t in db.allTables) {
      final name = t.actualTableName;
      columns[name] = [for (final c in t.$columns) c.name];
      final rows = await db
          .customSelect('SELECT * FROM "$name" ORDER BY rowid')
          .get();
      tables[name] = [
        for (final r in rows)
          {
            for (final e in r.data.entries)
              // JSON cannot hold infinity or NaN, and one bad value must not
              // block a backup. Writes should never store them.
              e.key: e.value is double && !(e.value as double).isFinite
                  ? null
                  : e.value,
          },
      ];
    }
  });

  final json = {
    'format': _format,
    'formatVersion': _formatVersion,
    'schemaVersion': db.schemaVersion,
    'exportedAt': now.toUtc().toIso8601String(),
    'app': '$appName $appVersion',
    'tables': tables,
  };

  final seconds = now.millisecondsSinceEpoch ~/ 1000;
  final archive = Archive();
  void add(String name, String text) {
    archive.add(
      ArchiveFile.bytes(name, utf8.encode(text))..lastModTime = seconds,
    );
  }

  add('daybook.json', jsonEncode(json));
  for (final name in tables.keys) {
    add('csv/$name.csv', toCsv(columns[name]!, tables[name]!));
  }
  add('README.txt', _readme);
  return ZipEncoder().encode(archive);
}

/// RFC 4180 CSV: CRLF line endings, a header row, null as an empty field.
String toCsv(List<String> columns, List<Map<String, Object?>> rows) {
  final out = StringBuffer();
  out.write('${columns.map(_csvField).join(',')}\r\n');
  for (final row in rows) {
    out.write('${columns.map((c) => _csvField(row[c])).join(',')}\r\n');
  }
  return out.toString();
}

String _csvField(Object? value) {
  final s = value?.toString() ?? '';
  if (!s.contains(RegExp('[",\r\n]'))) return s;
  return '"${s.replaceAll('"', '""')}"';
}

/// Replaces all user data with the contents of an export file. The file is
/// fully checked first, and the write is one transaction, so on any failure
/// the database is left exactly as it was.
///
/// Two things are not carried over. The setting `rest_alert` is left out, so
/// it is off afterwards (this phone may never have allowed notifications). And
/// if the file has more than one workout without an end time, only the latest
/// stays running and the others are ended at their last logged set (or their
/// start), because the app runs one workout at a time.
Future<void> importArchive(AppDatabase db, List<int> bytes) async {
  final tables = _validate(db, bytes).tables;
  tables['settings']!.removeWhere((r) => r['key'] == 'rest_alert');
  _endExtraRunningWorkouts(tables);

  try {
    await db.transaction(() async {
      await db.customStatement('PRAGMA defer_foreign_keys = ON');
      for (final name in tables.keys) {
        await db.customStatement('DELETE FROM "$name"');
      }
      for (final entry in tables.entries) {
        for (final row in entry.value) {
          await _insert(db, entry.key, row);
        }
      }
      final broken = await db.customSelect('PRAGMA foreign_key_check').get();
      if (broken.isNotEmpty) {
        throw ImportException(
          'The file has records that point to missing records.',
          ImportProblem.brokenLinks,
        );
      }
    });
    // The writes above bypass drift's own tracking, so tell open streams.
    db.markTablesUpdated(db.allTables);
  } on ImportException {
    rethrow;
  } catch (_) {
    // Constraint errors can quote values, so the cause is not passed on.
    throw ImportException(
      'The file could not be imported. Your data was not changed.',
      ImportProblem.failed,
    );
  }
}

/// How many of each thing a Daybook export file holds, or Daybook holds now.
/// Weigh-ins and cardio sessions the user deleted are not counted.
class DataCounts {
  const DataCounts({
    required this.meals,
    required this.weighIns,
    required this.workouts,
    required this.cardioSessions,
  });

  final int meals;
  final int weighIns;

  /// Strength workouts only. Cardio sessions are counted apart.
  final int workouts;
  final int cardioSessions;
}

/// What an export file says about itself.
class ExportCheck {
  const ExportCheck(this.exportedAt, this.counts);

  /// When it was made (UTC), or null if the file does not say.
  final DateTime? exportedAt;
  final DataCounts counts;
}

/// Reads an export file without writing anything. It runs every check that
/// [importArchive] runs before it writes, so a file this accepts imports, and
/// a file it refuses throws an [ImportException] with a reason.
ExportCheck checkExport(AppDatabase db, List<int> bytes) {
  final checked = _validate(db, bytes);
  final t = checked.tables;
  int live(String table) =>
      t[table]!.where((r) => r['deleted_at_ms'] == null).length;
  return ExportCheck(
    checked.exportedAt,
    DataCounts(
      meals: t['meals']!.length,
      weighIns: live('weight_entries'),
      workouts: t['workouts']!.length,
      cardioSessions: live('cardio_sessions'),
    ),
  );
}

/// The same counts for what is in the database now.
Future<DataCounts> currentDataCounts(AppDatabase db) async {
  Future<int> count(String table, [String where = '1']) async =>
      (await db
              .customSelect('SELECT count(*) AS n FROM "$table" WHERE $where')
              .getSingle())
          .read<int>('n');
  return DataCounts(
    meals: await count('meals'),
    weighIns: await count('weight_entries', 'deleted_at_ms IS NULL'),
    workouts: await count('workouts'),
    cardioSessions: await count('cardio_sessions', 'deleted_at_ms IS NULL'),
  );
}

void _endExtraRunningWorkouts(Map<String, List<Map<String, Object?>>> t) {
  final running = [
    for (final w in t['workouts']!)
      if (w['ended_at_ms'] == null) w,
  ];
  if (running.length < 2) return;
  // The latest start stays running, the later row in the file on a tie.
  var keep = running.first;
  for (final w in running) {
    if ((w['started_at_ms'] as num) >= (keep['started_at_ms'] as num)) keep = w;
  }
  for (final w in running) {
    if (identical(w, keep)) continue;
    var end = (w['started_at_ms'] as num).toInt();
    for (final s in t['workout_sets']!) {
      final done = s['completed_at_ms'];
      if (s['workout_id'] == w['id'] && done is int && done > end) end = done;
    }
    w['ended_at_ms'] = end;
  }
}

Future<void> _insert(AppDatabase db, String table, Map<String, Object?> row) {
  if (row.isEmpty) {
    return db.customStatement('INSERT INTO "$table" DEFAULT VALUES');
  }
  final names = row.keys.map((k) => '"$k"').join(',');
  final marks = List.filled(row.length, '?').join(',');
  return db.customStatement(
    'INSERT INTO "$table" ($names) VALUES ($marks)',
    row.values.toList(),
  );
}

/// Returns the rows to import for every table in the database (empty if the
/// file has none). Table and column names are checked against the schema, so
/// they are safe to quote into SQL.
({Map<String, List<Map<String, Object?>>> tables, DateTime? exportedAt})
_validate(AppDatabase db, List<int> bytes) {
  Never bad(ImportProblem p, String why) => throw ImportException(why, p);

  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    bad(ImportProblem.notExport, 'This is not a $appName export file.');
  }
  final file = archive.findFile('daybook.json');
  if (file == null) {
    bad(ImportProblem.notExport, 'This is not a $appName export file.');
  }

  final Object? doc;
  try {
    doc = jsonDecode(utf8.decode(file.content));
  } catch (_) {
    bad(ImportProblem.damaged, 'The export file is damaged.');
  }
  if (doc is! Map || doc['format'] != _format) {
    bad(ImportProblem.notExport, 'This is not a $appName export file.');
  }
  if (doc['formatVersion'] != _formatVersion) {
    bad(
      ImportProblem.unsupportedFormat,
      'This export file has a format this version of $appName cannot read.',
    );
  }
  final schema = doc['schemaVersion'];
  if (schema is! int || schema < 1) {
    bad(ImportProblem.damaged, 'The export file is damaged.');
  }
  // When the schema goes to v2, older files must be migrated (import into a
  // database at the file's version, then upgrade it), not inserted as they are.
  if (schema > db.schemaVersion) {
    bad(
      ImportProblem.newerVersion,
      'This file was made by a newer version of $appName. Update the app and try again.',
    );
  }
  final given = doc['tables'];
  if (given is! Map) bad(ImportProblem.damaged, 'The export file is damaged.');

  final known = {
    for (final t in db.allTables)
      t.actualTableName: {for (final c in t.$columns) c.name: c},
  };
  final result = {
    for (final name in known.keys) name: <Map<String, Object?>>[],
  };
  if (known.keys.any((name) => !given.containsKey(name))) {
    bad(ImportProblem.incomplete, 'The export file is incomplete.');
  }
  for (final entry in given.entries) {
    final columns = known[entry.key];
    if (columns == null) {
      bad(
        ImportProblem.unknownData,
        'The export file has data $appName does not know.',
      );
    }
    final rows = entry.value;
    if (rows is! List) {
      bad(ImportProblem.damaged, 'The export file is damaged.');
    }
    for (final row in rows) {
      if (row is! Map) {
        bad(ImportProblem.damaged, 'The export file is damaged.');
      }
      for (final cell in row.entries) {
        final column = columns[cell.key];
        if (column == null) {
          bad(
            ImportProblem.unknownData,
            'The export file has data $appName does not know.',
          );
        }
        if (!_fits(column, cell.value)) {
          bad(ImportProblem.damaged, 'The export file is damaged.');
        }
      }
      result[entry.key]!.add(Map<String, Object?>.from(row));
    }
  }
  _checkRows(result, bad);
  final at = doc['exportedAt'];
  return (
    tables: result,
    exportedAt: at is String ? DateTime.tryParse(at)?.toUtc() : null,
  );
}

/// Rows that would load but break a screen or a total, and links to rows that
/// are not in the file. Checked before anything is written.
void _checkRows(
  Map<String, List<Map<String, Object?>>> t,
  Never Function(ImportProblem, String) bad,
) {
  Never values() => bad(
    ImportProblem.badValues,
    'The export file has values $appName cannot use.',
  );
  for (final g in t['goals']!) {
    final calories = g['calories'];
    if (calories is num && calories <= 0) values();
    for (final k in ['protein_target', 'carbs_target', 'fat_target']) {
      final v = g[k];
      if (v is num && v < 0) values();
    }
  }
  // The same range as typing a weight (50 to 1,000 lb, 22.7 to 453.6 kg),
  // with room for rounding. A deleted weigh-in is never shown.
  for (final w in t['weight_entries']!) {
    final kg = w['weight_kg'];
    if (w['deleted_at_ms'] == null && kg is num && (kg < 22.6 || kg > 453.7)) {
      values();
    }
  }
  void links(String child, String column, String parent) {
    final ids = {for (final p in t[parent]!) p['id']};
    for (final c in t[child]!) {
      if (!ids.contains(c[column])) {
        bad(
          ImportProblem.brokenLinks,
          'The file has records that point to missing records.',
        );
      }
    }
  }

  links('meals', 'slot_id', 'meal_slots');
  links('workout_sets', 'workout_id', 'workouts');
}

/// Whether [v] is a legal value for [column]. SQLite would accept anything,
/// but typed reads later would crash or truncate.
bool _fits(GeneratedColumn column, Object? v) {
  if (v == null) return column.$nullable;
  switch (column.type) {
    case DriftSqlType.int:
    case DriftSqlType.bool:
      return v is int;
    case DriftSqlType.double:
      // Infinity can be written as 1e999 and would break the maths later.
      return v is num && v.isFinite;
    case DriftSqlType.string:
      return v is String;
    default:
      return false;
  }
}
