// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show DriftSqlType, Variable;
import 'package:drift/native.dart';

import '../app_info.dart';
import '../clock.dart';
import 'database.dart';
import 'settings_data.dart'
    show clearedOnImportSettingKeys, deviceOnlySettingKeys;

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

  /// The zip or the data in it is bigger than this app will open.
  tooLarge,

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

/// The most this app opens: the zip itself, and daybook.json once inflated.
/// Three years of heavy logging is about 100 MB.
const _maxBytes = 256 * 1024 * 1024;

/// Autoincrement ids must stay exact in JSON readers that use doubles.
const _maxId = 9007199254740992; // 2^53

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

/// Rows per read of the user's tables. The reads wait between chunks, so the
/// screen is not blocked while a big diary is read.
const _exportChunkRows = 5000;

/// Everything the user has, as the bytes of one zip file.
///
/// The tables are read in chunks through the app's own database connection,
/// all in one transaction so they come from the same moment, and each chunk is
/// handed to a worker isolate that encodes the JSON, the CSV files and the zip.
/// The finished bytes come back by move, not by copy. The main isolate only
/// ever holds one chunk.
Future<List<int>> exportArchive(
  AppDatabase db, {
  required DateTime now,
  required String appVersion,
}) async {
  final fromWorker = ReceivePort();
  SendPort? toWorker;
  final ready = Completer<void>();
  final finished = Completer<TransferableTypedData?>();
  fromWorker.listen((Object? m) {
    if (m is SendPort) {
      toWorker = m;
      ready.complete();
    } else if (m is TransferableTypedData) {
      finished.complete(m);
    } else {
      // The worker said it failed, ended, or crashed. No message carries data.
      if (!ready.isCompleted) ready.complete();
      if (!finished.isCompleted) finished.complete(null);
    }
  });
  final Isolate worker;
  try {
    worker = await Isolate.spawn<SendPort>(
      _exportWorker,
      fromWorker.sendPort,
      onExit: fromWorker.sendPort,
      onError: fromWorker.sendPort,
    );
  } catch (_) {
    fromWorker.close();
    rethrow;
  }
  try {
    await ready.future;
    final out = toWorker;
    if (out == null) throw StateError('The export worker did not start.');
    out.send([
      'start',
      db.schemaVersion,
      now.toUtc().toIso8601String(),
      '$appName $appVersion',
      now.millisecondsSinceEpoch ~/ 1000,
    ]);
    // One transaction, so all tables come from the same moment.
    await db.transaction(() async {
      for (final t in db.allTables) {
        final name = t.actualTableName;
        out.send(['table', name, [for (final c in t.$columns) c.name]]);
        // From the smallest 64-bit integer: a key can be negative.
        var after = -0x8000000000000000;
        while (true) {
          // A worker that already ended without the zip (failed or died) has
          // nothing to do with the rest: stop reading.
          if (finished.isCompleted) {
            throw StateError('The export worker failed.');
          }
          final rows = await db
              .customSelect(
                'SELECT rowid AS "$_rowidColumn", * FROM "$name" '
                'WHERE rowid > ? ORDER BY rowid LIMIT $_exportChunkRows',
                variables: [Variable.withInt(after)],
              )
              .get();
          if (rows.isEmpty) break;
          after = rows.last.data[_rowidColumn]! as int;
          out.send(['rows', [for (final r in rows) r.data]]);
        }
      }
    });
    out.send(['finish']);
    final moved = await finished.future;
    if (moved == null) throw StateError('The export worker failed.');
    return moved.materialize().asUint8List();
  } finally {
    worker.kill(priority: Isolate.immediate);
    fromWorker.close();
  }
}

/// The column the chunked read adds to know where it got to. The worker drops
/// it, so a row is exactly what `SELECT *` gives.
const _rowidColumn = '_daybook_rowid';

/// The worker's side: turns what [exportArchive] sends into the zip, one chunk
/// at a time, so it never holds a table as objects.
void _exportWorker(SendPort out) {
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  _ExportEncoder? encoder;
  inbox.listen((Object? m) {
    try {
      final msg = m! as List;
      switch (msg[0]) {
        case 'start':
          encoder = _ExportEncoder(
            schemaVersion: msg[1] as int,
            exportedAt: msg[2] as String,
            app: msg[3] as String,
            seconds: msg[4] as int,
          );
        case 'table':
          encoder!.startTable(msg[1] as String, (msg[2] as List).cast());
        case 'rows':
          encoder!.addRows((msg[1] as List).cast());
        case 'finish':
          out.send(TransferableTypedData.fromList([encoder!.finish()]));
          inbox.close();
      }
    } catch (_) {
      // Nothing from the data goes in the message.
      out.send('failed');
      inbox.close();
    }
  });
}

/// Builds daybook.json and the CSV files table by table. The JSON is the same
/// text `jsonEncode` gives for the whole document, put together row by row.
class _ExportEncoder {
  _ExportEncoder({
    required int schemaVersion,
    required String exportedAt,
    required String app,
    required this.seconds,
  }) {
    final head = jsonEncode({
      'format': _format,
      'formatVersion': _formatVersion,
      'schemaVersion': schemaVersion,
      'exportedAt': exportedAt,
      'app': app,
    });
    // The document so far, without its closing brace.
    _json.write('${head.substring(0, head.length - 1)},"tables":{');
  }

  final int seconds;
  final _json = StringBuffer();
  final _csv = <String, StringBuffer>{};
  var _columns = <String>[];
  StringBuffer? _csvNow;
  var _firstTable = true;
  var _firstRow = true;

  void startTable(String name, List<String> columns) {
    _columns = columns;
    if (!_firstTable) _json.write('],');
    _firstTable = false;
    _firstRow = true;
    _json.write('${jsonEncode(name)}:[');
    _csvNow = _csv[name] = StringBuffer(_csvLine(columns, null));
  }

  void addRows(List<Map<String, Object?>> rows) {
    for (final raw in rows) {
      final row = {
        for (final e in raw.entries)
          if (e.key != _rowidColumn)
            // JSON cannot hold infinity or NaN, and one bad value must not
            // block a backup. Writes should never store them.
            e.key: e.value is double && !(e.value as double).isFinite
                ? null
                : e.value,
      };
      if (!_firstRow) _json.write(',');
      _firstRow = false;
      _json.write(jsonEncode(row));
      _csvNow!.write(_csvLine(_columns, row));
    }
  }

  Uint8List finish() {
    _json.write(_firstTable ? '}}' : ']}}');
    final archive = Archive();
    void add(String name, String text) {
      archive.add(
        ArchiveFile.bytes(name, utf8.encode(text))..lastModTime = seconds,
      );
    }

    add('daybook.json', _json.toString());
    for (final e in _csv.entries) {
      add('csv/${e.key}.csv', e.value.toString());
    }
    add('README.txt', _readme);
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}

/// RFC 4180 CSV: CRLF line endings, a header row, null as an empty field.
String toCsv(List<String> columns, List<Map<String, Object?>> rows) {
  final out = StringBuffer(_csvLine(columns, null));
  for (final row in rows) {
    out.write(_csvLine(columns, row));
  }
  return out.toString();
}

/// One CSV line with its CRLF: the header when [row] is null.
String _csvLine(List<String> columns, Map<String, Object?>? row) =>
    '${columns.map((c) => _csvField(row == null ? c : row[c])).join(',')}\r\n';

String _csvField(Object? value) {
  final s = value?.toString() ?? '';
  if (!s.contains(RegExp('[",\r\n]'))) return s;
  return '"${s.replaceAll('"', '""')}"';
}

/// What the checks need to know about a column. Plain values, so it can be
/// sent to another isolate (a GeneratedColumn cannot).
typedef _Col = ({
  DriftSqlType type,
  bool nullable,
  bool required,
  bool autoIncrement,
});

/// Every table and its columns, from the database's own schema.
typedef _Schema = ({int version, Map<String, Map<String, _Col>> tables});

/// The rows of a checked file, per table, plus when it was made.
typedef _Checked = ({
  Map<String, List<Map<String, Object?>>> tables,
  DateTime? exportedAt,
});

_Schema _schemaOf(AppDatabase db) => (
  version: db.schemaVersion,
  tables: {
    for (final t in db.allTables)
      t.actualTableName: {
        for (final c in t.$columns)
          c.name: (
            type: c.type as DriftSqlType,
            nullable: c.$nullable,
            required: c.requiredDuringInsert,
            autoIncrement: c.hasAutoIncrement,
          ),
      },
  },
);

/// Any failure but a refusal becomes [ImportProblem.failed], so callers only
/// ever see an [ImportException]. The cause is not passed on: constraint
/// errors can quote values.
Future<T> _refusing<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on ImportException {
    rethrow;
  } catch (_) {
    throw ImportException(
      'The file could not be imported. Your data was not changed.',
      ImportProblem.failed,
    );
  }
}

/// The file's bytes, in a form that moves to another isolate without a second
/// copy.
TransferableTypedData _moveable(List<int> bytes) =>
    TransferableTypedData.fromList([
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
    ]);

/// Unzips, decodes and checks a file on another isolate, so a big backup never
/// blocks the screen. The rows come back by move, not by copy.
Future<_Checked> _validateOffMain(_Schema schema, List<int> bytes, int max) {
  final moved = _moveable(bytes);
  return Isolate.run(
    () => _validate(schema, moved.materialize().asUint8List(), max),
  );
}

/// Replaces all user data with the contents of an export file. The file is
/// fully checked first (off the main isolate), and the write is one
/// transaction, so on any failure the database is left exactly as it was.
/// Throws only [ImportException].
///
/// The settings in [deviceOnlySettingKeys] describe this phone, so they are
/// never taken from the file and this phone keeps its own values.
Future<void> importArchive(
  AppDatabase db,
  List<int> bytes, {
  int maxBytes = _maxBytes,
}) => _refusing(() async {
  final checked = await _validateOffMain(_schemaOf(db), bytes, maxBytes);
  await _write(db, checked.tables);
});

/// Rows per batch. The write waits between batches, so the screen is not
/// blocked while a big backup is turned into statements.
const _batchRows = 5000;

/// Writes checked rows in one transaction: all or nothing.
Future<void> _write(
  AppDatabase db,
  Map<String, List<Map<String, Object?>>> tables,
) async {
  tables['settings']!.removeWhere(
    (r) => deviceOnlySettingKeys.contains(r['key']),
  );
  await db.transaction(() async {
    await db.customStatement('PRAGMA defer_foreign_keys = ON');
    // This phone's own device-only settings go back in after the wipe.
    for (final s in await db.select(db.settings).get()) {
      if (deviceOnlySettingKeys.contains(s.key) &&
          !clearedOnImportSettingKeys.contains(s.key)) {
        tables['settings']!.add({'key': s.key, 'value': s.value});
      }
    }
    for (final name in tables.keys) {
      await db.customStatement('DELETE FROM "$name"');
    }
    // A batch reuses one prepared statement per table, far faster than one
    // awaited statement per row.
    final sql = <String, String>{};
    for (final entry in tables.entries) {
      final rows = entry.value;
      for (var i = 0; i < rows.length; i += _batchRows) {
        final chunk = rows.skip(i).take(_batchRows);
        await db.batch((b) {
          for (final row in chunk) {
            final names = row.keys.map((k) => '"$k"').join(',');
            final text = sql['${entry.key} $names'] ??=
                'INSERT INTO "${entry.key}" ($names) VALUES '
                '(${List.filled(row.length, '?').join(',')})';
            b.customStatement(text, row.values.toList());
          }
        });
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

/// Says whether a file will import, and what is in it. It runs the real check
/// and write into a throwaway in-memory database, on another isolate, so a file
/// this accepts imports and a file it refuses throws the same
/// [ImportException] [importArchive] would. The user's database is not
/// involved and the screen is not blocked.
Future<ExportCheck> checkExport(List<int> bytes, {int maxBytes = _maxBytes}) =>
    _refusing(() => _checkOffMain(_moveable(bytes), maxBytes));

/// Top level so the closure sent to the worker captures only the moved bytes
/// and the cap, not the caller's [List].
Future<ExportCheck> _checkOffMain(TransferableTypedData moved, int max) =>
    Isolate.run(() => _checkHere(moved.materialize().asUint8List(), max));

/// [checkExport] on whatever isolate it is called on.
Future<ExportCheck> _checkHere(List<int> bytes, int maxBytes) => _refusing(
  () async {
    final scratch = AppDatabase(NativeDatabase.memory());
    try {
      final checked = _validate(_schemaOf(scratch), bytes, maxBytes);
      await _write(scratch, checked.tables);
      return ExportCheck(checked.exportedAt, await currentDataCounts(scratch));
    } finally {
      // An error closing must not replace the real result.
      try {
        await scratch.close();
      } catch (_) {}
    }
  },
);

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

/// Returns the rows to import for every table in the database (empty if the
/// file has none). Table and column names are checked against the schema, so
/// they are safe to quote into SQL.
_Checked _validate(_Schema schema, List<int> bytes, int maxBytes) {
  Never bad(ImportProblem p, String why) => throw ImportException(why, p);

  if (bytes.length > maxBytes) {
    bad(
      ImportProblem.tooLarge,
      'This file is too large to be a $appName export.',
    );
  }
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

  // The size the zip itself declares, read before anything is inflated.
  if (file.size > maxBytes) {
    bad(
      ImportProblem.tooLarge,
      'This file is too large to be a $appName export.',
    );
  }

  final Object? doc;
  try {
    doc = json.fuse(utf8).decode(file.content);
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
  final fileSchema = doc['schemaVersion'];
  if (fileSchema is! int) {
    bad(ImportProblem.damaged, 'The export file is damaged.');
  }
  if (fileSchema > schema.version) {
    bad(
      ImportProblem.newerVersion,
      'This file was made by a newer version of $appName. Update the app and try again.',
    );
  }
  // Only the current schema is read. The task that changes the schema must add
  // the step that reads older backups (import into a database at the file's
  // version, then upgrade it); until then an older file is refused, not
  // inserted as it is.
  if (fileSchema != schema.version) {
    bad(
      ImportProblem.unsupportedFormat,
      'This export file has a format this version of $appName cannot read.',
    );
  }
  final given = doc['tables'];
  if (given is! Map) bad(ImportProblem.damaged, 'The export file is damaged.');

  final known = schema.tables;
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
    final required = [
      for (final c in columns.entries)
        if (c.value.required) c.key,
    ];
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
        final id = cell.value;
        if (column.autoIncrement && id is int && (id < 1 || id > _maxId)) {
          bad(
            ImportProblem.badValues,
            'The export file has values $appName cannot use.',
          );
        }
      }
      // A row with no value for a column that has no default would fail at
      // the write.
      for (final name in required) {
        if (!row.containsKey(name)) {
          bad(ImportProblem.damaged, 'The export file is damaged.');
        }
      }
      // jsonDecode made this map, so it is used as it is, not copied.
      result[entry.key]!.add(row as Map<String, Object?>);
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
  // The app needs a slot to log into.
  if (!t['meal_slots']!.any((s) => (s['archived'] ?? 0) == 0)) values();
  for (final r in t['meal_slot_rules']!) {
    final m = r['start_minute'];
    if (m is int && (m < 0 || m > 1439)) values();
  }
  // The app starts one workout at a time and never leaves two running.
  if (t['workouts']!.where((w) => w['ended_at_ms'] == null).length > 1) {
    values();
  }
  bool negative(Object? v) => v is num && v < 0;
  for (final table in ['workouts', 'cardio_sessions']) {
    for (final r in t[table]!) {
      // A deleted cardio session is never shown or counted.
      if (r['deleted_at_ms'] != null) continue;
      if (negative(r['kcal_estimated']) || negative(r['kcal_override'])) {
        values();
      }
      final d = r['duration_seconds'];
      if (table == 'cardio_sessions' && d is num && d <= 0) values();
    }
  }
  for (final r in t['workout_sets']!) {
    if (negative(r['reps']) || negative(r['weight_kg'])) values();
  }
  for (final table in ['meal_entries', 'saved_meal_items']) {
    for (final r in t[table]!) {
      if (negative(r['quantity'])) values();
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
bool _fits(_Col column, Object? v) {
  if (v == null) return column.nullable;
  switch (column.type) {
    case DriftSqlType.int:
      return v is int;
    case DriftSqlType.bool:
      return v == 0 || v == 1;
    case DriftSqlType.double:
      // Infinity can be written as 1e999 and would break the maths later.
      return v is num && v.isFinite;
    case DriftSqlType.string:
      return v is String;
    default:
      return false;
  }
}
