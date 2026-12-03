// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:daybook/app_scope.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/export_import.dart';
import 'package:daybook/data/food_data.dart';
import 'package:daybook/data/nutrients.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/data/weight_data.dart';
import 'package:daybook/data/workout_data.dart';
import 'package:daybook/platform/backup_files.dart';
import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/met_table.dart';
import 'package:daybook/screens/home/home_screen.dart';
import 'package:daybook/screens/more/more_screen.dart';
import 'package:daybook/screens/more/settings_screen.dart';
import 'package:daybook/screens/food/notice_state.dart';
import 'package:daybook/screens/summary/summary_tab.dart';
import 'package:daybook/screens/workouts/workouts_tab.dart';
import 'package:daybook/screens/food/food_entry_screen.dart';
import 'package:daybook/strings.dart';
import 'package:daybook/util/units.dart';
import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'settings_harness.dart';

// Tasks 8.2 and 7.2: the Settings screen. Units, the backup section (export
// through a fake save dialog, import through a fake picker with the real
// check and the real import), and what an import must close or drop.

MealLineInput _line(String name, double kcal) => MealLineInput(
  foodRef: 'usda:1',
  foodName: name,
  quantity: 1,
  unitLabel: '',
  baseQuantity: 100,
  baseUnit: 'g',
  nutrients: {Nutrients.energy: kcal, Nutrients.protein: 5},
);

/// The rows of every table, for comparing two databases. The settings that
/// describe a phone are left out: an import keeps the phone's own.
Future<Map<String, List<Map<String, Object?>>>> _dump(AppDatabase d) async {
  final out = <String, List<Map<String, Object?>>>{};
  for (final t in d.allTables) {
    final name = t.actualTableName;
    var rows = [
      for (final r in await d
          .customSelect('SELECT * FROM "$name" ORDER BY rowid')
          .get())
        r.data,
    ];
    if (name == 'settings') {
      rows = [
        for (final r in rows)
          if (!deviceOnlySettingKeys.contains(r['key'])) r,
      ];
    }
    out[name] = rows;
  }
  return out;
}

/// Meals, weigh-ins and a workout: the "backup" side.
Future<void> _seedBackup(AppDatabase d) async {
  await d.saveMeal(
    now: at('2026-11-01', 8, 0),
    localDate: '2026-11-01',
    slotId: 1,
    lines: [_line('Oats, cooked', 150)],
  );
  await d.saveMeal(
    now: at('2026-11-01', 12, 0),
    localDate: '2026-11-01',
    slotId: 2,
    lines: [_line('Rice, cooked', 200)],
  );
  await d.saveMeal(
    now: at('2026-11-02', 12, 0),
    localDate: '2026-11-02',
    slotId: 2,
    lines: [_line('Soup, lentil', 180)],
  );
  await d.saveWeight(172.4, UnitSystem.imperial, at('2026-11-01', 7, 0));
  await d.saveWeight(171.8, UnitSystem.imperial, at('2026-11-02', 7, 0));
  final w = await d.startEmptyWorkout(at('2026-11-01', 17, 0));
  await d.finishWorkout(w.workout!.id, at('2026-11-01', 18, 0));
  await d.createRoutine('Push A', [
    const RoutineExerciseInput(
      exerciseRef: 'wger:192',
      exerciseName: 'Bench press',
      targetSets: 3,
    ),
  ], at('2026-11-01', 9, 0));
  await d.setUnits(UnitSystem.metric);
}

/// What is "in Daybook now" before an import.
Future<void> _seedNow(AppDatabase d) async {
  await d.saveMeal(
    now: at('2026-11-12', 8, 0),
    localDate: '2026-11-12',
    slotId: 1,
    lines: [_line('Old toast', 100)],
  );
  await d.saveWeight(200, UnitSystem.imperial, at('2026-11-12', 7, 0));
}

Future<Uint8List> _backupBytes() async {
  final d = AppDatabase(NativeDatabase.memory());
  try {
    await _seedBackup(d);
    return Uint8List.fromList(
      await exportArchive(
        d,
        now: DateTime.utc(2026, 11, 1, 20),
        appVersion: '1.0.0',
      ),
    );
  } finally {
    await d.close();
  }
}

Uint8List _mutated(List<int> zip, void Function(Map<String, dynamic>) edit) {
  final a = ZipDecoder().decodeBytes(zip);
  final f = a.findFile('daybook.json')!;
  final doc = jsonDecode(utf8.decode(f.content)) as Map<String, dynamic>;
  edit(doc);
  return _zipOf(jsonEncode(doc));
}

Uint8List _zipOf(String json) {
  final out = Archive()
    ..add(ArchiveFile.bytes('daybook.json', utf8.encode(json)));
  return Uint8List.fromList(ZipEncoder().encode(out));
}

/// Fails the counts of what is stored while [on] (the reads of
/// [currentDataCounts], and nothing else).
class _FailCounts extends QueryInterceptor {
  var on = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (on && statement.contains('count(*) AS n')) {
      throw StateError('read failed');
    }
    return super.runSelect(executor, statement, args);
  }
}

const _run = CardioInput(activityCode: '12145', durationSeconds: 1800);

/// The Summary tab's state, which holds its notice.
NoticeState<SummaryTab> _summary(WidgetTester t) => t
    .state<NoticeState<SummaryTab>>(find.byType(SummaryTab, skipOffstage: false));

void main() {
  final h = SettingsHarness()..register();

  final importButton = find.widgetWithText(OutlinedButton, 'Import');
  final exportButton = find.widgetWithText(OutlinedButton, 'Export');

  /// Picks [bytes] and waits for the check to end (the confirmation or a
  /// message).
  Future<void> pickAndCheck(
    WidgetTester tester,
    Uint8List bytes, {
    String name = 'daybook-2026-11-01.zip',
    required Finder until,
  }) async {
    h.files.nextPick = Picked(name, bytes);
    await h.tapOn(tester, importButton);
    await waitFor(tester, until, rounds: 400);
  }

  h.appTest('Settings shows the sections of the frames', (tester) async {
    await h.openApp(tester);
    await h.openSettings(tester);
    for (final t in [
      'Units',
      'lb and in',
      'kg and cm',
      S.settingsUnitsNote,
      'Meal slots',
      'Export all data',
      'Import a backup',
      'Sync with Health Connect',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    // Nothing from the screen's first look touched the health store.
    expect(h.store.calls, isEmpty);
  });

  // Units

  h.appTest('the units switch changes every screen and no stored value', (
    tester,
  ) async {
    await h.real(tester, () async {
      await h.db.saveWeight(180, UnitSystem.imperial, at('2026-11-12', 7, 0));
      await h.db.into(h.db.cardioSessions).insert(
        CardioSessionsCompanion.insert(
          localDate: '2026-11-12',
          startedAtMs: at('2026-11-12', 6, 0).utcMs,
          tzOffsetMinutes: -360,
          activityName: 'Running',
          durationSeconds: 1800,
          distanceMeters: const Value(5000),
        ),
      );
    });
    final before = await h.real(tester, () => _dump(h.db));
    await h.openApp(tester);
    // Home first: pounds and miles.
    expect(find.textContaining('180'), findsWidgets);
    expect(find.textContaining('3.11 mi'), findsWidgets);
    await h.openSettings(tester);
    await h.tapOn(tester, find.text('kg and cm'));
    expect(await h.real(tester, () => h.db.getUnits()), UnitSystem.metric);
    // Back to Home, then the Weight tab.
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Today'));
    await settle(tester);
    expect(find.textContaining('81.6'), findsWidgets);
    expect(find.textContaining('5 km'), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'mi').hasMatch(w.data ?? ''),
      ),
      findsNothing,
    );
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    expect(find.textContaining('81.6 kg'), findsWidgets);
    expect(find.textContaining(' lb'), findsNothing);

    // Only the units row changed: every stored value is byte for byte equal.
    final after = await h.real(tester, () => _dump(h.db));
    for (final name in before.keys) {
      if (name == 'settings') continue;
      expect(after[name], equals(before[name]), reason: name);
    }
    final units = {
      for (final r in after['settings']!) r['key']: r['value'],
    };
    expect(units['units'], 'metric');
    expect(
      after['settings']!.where((r) => r['key'] != 'units').toList(),
      equals(before['settings']!.where((r) => r['key'] != 'units').toList()),
    );
  });

  // Export

  h.appTest('Export writes the zip under the dated name and says Saved', (
    tester,
  ) async {
    await h.real(tester, () => _seedNow(h.db));
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, exportButton);
    await waitFor(tester, find.text(S.exportSavedPlain));
    expect(h.files.saved, hasLength(1));
    expect(h.files.saved.single.$1, 'daybook-2026-11-12.zip');
    expect(find.text('Saved.'), findsOneWidget);
    // The bytes are the zip that exportArchive makes: they check as a backup
    // with this data in it.
    final check = await h.real(
      tester,
      () => checkExport(h.files.saved.single.$2),
    );
    expect(check.counts.meals, 1);
    expect(check.counts.weighIns, 1);
  });

  h.appTest('Export names the file when the phone gives a plain file name', (
    tester,
  ) async {
    h.files.nextSave = const SaveResult(SaveOutcome.saved, 'a.zip');
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, exportButton);
    await waitFor(tester, find.text('Saved as a.zip.'));
    expect(find.text('Saved as a.zip.'), findsOneWidget);
  });

  h.appTest('a cancelled save dialog says nothing, a failed one says so', (
    tester,
  ) async {
    h.files.nextSave = const SaveResult(SaveOutcome.cancelled);
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, exportButton);
    await settle(tester);
    expect(find.text(S.exportSavedPlain), findsNothing);
    expect(find.text(S.exportSaveFailed), findsNothing);
    expect(h.files.saved, hasLength(1));

    h.files.nextSave = const SaveResult(SaveOutcome.failed);
    await h.tapOn(tester, exportButton);
    await waitFor(tester, find.text(S.exportSaveFailed));
    expect(find.text(S.exportSaveFailed), findsOneWidget);
  });

  h.appTest('a double tap on Export saves once', (tester) async {
    h.files.holdSave = Completer<void>();
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.ensureVisible(exportButton);
    await settle(tester);
    await tester.tap(exportButton);
    await tester.pump();
    await tester.tap(exportButton, warnIfMissed: false);
    await tester.pump();
    await waitUntil(tester, () => h.files.saved.isNotEmpty);
    h.files.holdSave!.complete();
    await settle(tester);
    expect(h.files.saved, hasLength(1));
  });

  // Import: the order, the one confirmation, the result.

  h.appTest('Import: pick, check, ask once with the facts, replace, say what '
      'is there now; every table equals the backup', (tester) async {
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, _backupBytes);
    final source = await h.real(tester, () async {
      final d = AppDatabase(NativeDatabase.memory());
      await _seedBackup(d);
      final dump = await _dump(d);
      await d.close();
      return dump;
    });
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));

    // The one confirmation, with the file's name, its time in local time
    // and what is replaced.
    expect(find.text('Replace all data with this backup?'), findsOneWidget);
    expect(
      find.text(
        'daybook-2026-11-01.zip, made Nov 1, 2026: 3 meals, 2 weigh-ins, '
        '1 workout, 0 cardio sessions.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Everything now in Daybook is replaced: 1 meal, 1 weigh-in, '
        '0 workouts, 0 cardio sessions.',
      ),
      findsOneWidget,
    );
    expect(find.text('To keep a copy, export first.'), findsOneWidget);
    for (final b in ['Export first', 'Replace all data', 'Cancel']) {
      expect(find.text(b), findsOneWidget, reason: b);
    }
    // Nothing has changed yet.
    expect((await h.real(tester, () => currentDataCounts(h.db))).meals, 1);

    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    expect(
      find.text(
        'Imported: 3 meals, 2 weigh-ins, 1 workout, 0 cardio sessions. The '
        'rest alert and health sync settings of this phone were not changed.',
      ),
      findsOneWidget,
    );
    final after = await h.real(tester, () => _dump(h.db));
    expect(after, equals(source));
  });

  h.appTest('the time in the confirmation is the backup time in local time', (
    tester,
  ) async {
    // 03:00 UTC on Nov 2 is Nov 1 at 9 pm in UTC minus 6.
    final d = AppDatabase(NativeDatabase.memory());
    final bytes = await h.real(tester, () async {
      await _seedBackup(d);
      final b = Uint8List.fromList(
        await exportArchive(
          d,
          now: DateTime.utc(2026, 11, 2, 3),
          appVersion: '1.0.0',
        ),
      );
      await d.close();
      return b;
    });
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    expect(find.textContaining('made Nov 1, 2026'), findsOneWidget);
  });

  for (final size in [const Size(344, 700), const Size(673, 800)]) {
    h.appTest('the confirmation at ${size.width.toInt()} dp and text scale 2 '
        'fits, with three 48 dp buttons', (tester) async {
      await h.real(tester, () => _seedNow(h.db));
      final bytes = await h.real(tester, _backupBytes);
      await h.openApp(tester, size: size, textScale: 2);
      await h.openSettings(tester);
      await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
      expect(tester.takeException(), isNull);
      for (final b in ['Export first', 'Replace all data', 'Cancel']) {
        final f = find.text(b);
        expect(f, findsOneWidget, reason: b);
        final button = find.ancestor(
          of: f,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(tester.getSize(button).height, greaterThanOrEqualTo(47.9));
        // On the screen, not cut off.
        final r = tester.getRect(f);
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
      }
      await tester.tap(find.text('Cancel'));
      await settle(tester);
    });
  }

  h.appTest('Cancel changes nothing', (tester) async {
    await h.real(tester, () => _seedNow(h.db));
    final before = await h.real(tester, () => _dump(h.db));
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text(S.importConfirmTitle), findsNothing);
    expect(find.textContaining('Imported'), findsNothing);
    expect(await h.real(tester, () => _dump(h.db)), equals(before));
  });

  h.appTest('Export first runs the export, comes back to the same question, '
      'then Replace works', (tester) async {
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    await tester.tap(find.text('Export first'));
    await tester.pump();
    await waitUntil(tester, () => h.files.saved.isNotEmpty);
    await waitFor(tester, find.text(S.importConfirmTitle), rounds: 100);
    await settle(tester);
    expect(h.files.saved, hasLength(1));
    // The saved file holds what is in Daybook now, not the file picked.
    final saved = await h.real(
      tester,
      () => checkExport(h.files.saved.single.$2),
    );
    expect(saved.counts.meals, 1);
    expect(find.text(S.importConfirmTitle), findsOneWidget);
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    expect((await h.real(tester, () => currentDataCounts(h.db))).meals, 3);
  });

  h.appTest('a cancelled pick changes nothing and says nothing', (
    tester,
  ) async {
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, importButton);
    expect(h.files.picks, 1);
    expect(find.text(S.importConfirmTitle), findsNothing);
    expect(find.textContaining('Nothing was changed'), findsNothing);
  });

  h.appTest('a file over the cap is refused without being read', (
    tester,
  ) async {
    h.files.nextPick = const PickTooLarge();
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, importButton);
    expect(find.text(S.importTooBig), findsOneWidget);
    h.files.nextPick = const PickFailed();
    await h.tapOn(tester, importButton);
    expect(find.text(S.importPickFailed), findsOneWidget);
  });

  // One test for each reason a file is refused. Each says why in plain words
  // and leaves every table as it was.
  final bad = <ImportProblem, Uint8List Function(Uint8List)>{
    ImportProblem.notExport: (_) => Uint8List.fromList(utf8.encode('hello')),
    ImportProblem.damaged: (_) => _zipOf('this is not json {'),
    ImportProblem.unsupportedFormat: (b) =>
        _mutated(b, (d) => d['formatVersion'] = 2),
    ImportProblem.newerVersion: (b) =>
        _mutated(b, (d) => d['schemaVersion'] = 9999),
    ImportProblem.incomplete: (b) =>
        _mutated(b, (d) => (d['tables'] as Map).remove('goals')),
    ImportProblem.unknownData: (b) =>
        _mutated(b, (d) => (d['tables'] as Map)['martians'] = []),
    ImportProblem.badValues: (b) => _mutated(
      b,
      (d) => ((d['tables'] as Map)['weight_entries'] as List).first['weight_kg'] =
          1.0,
    ),
    ImportProblem.brokenLinks: (b) => _mutated(
      b,
      (d) => ((d['tables'] as Map)['meals'] as List).first['slot_id'] = 999,
    ),
  };
  for (final entry in bad.entries) {
    h.appTest('a bad file (${entry.key.name}) says why and changes nothing', (
      tester,
    ) async {
      await h.real(tester, () => _seedNow(h.db));
      final before = await h.real(tester, () => _dump(h.db));
      final good = await h.real(tester, _backupBytes);
      await h.openApp(tester);
      await h.openSettings(tester);
      final sentence = S.importProblem(entry.key.name);
      await pickAndCheck(
        tester,
        entry.value(good),
        until: find.text(sentence),
      );
      expect(find.text(sentence), findsOneWidget);
      expect(find.text(S.importConfirmTitle), findsNothing);
      expect(await h.real(tester, () => _dump(h.db)), equals(before));
    });
  }

  test('every reason has its own plain sentence, and the two a user can act '
      'on say what to do', () {
    final sentences = {
      for (final p in ImportProblem.values) p: S.importProblem(p.name),
    };
    expect(sentences.values.toSet(), hasLength(ImportProblem.values.length));
    for (final s in sentences.values) {
      expect(s, endsWith('Nothing was changed.'));
      expect(s, isNot(contains('—')));
      expect(s, isNot(contains('--')));
    }
    expect(sentences[ImportProblem.newerVersion], contains('Update the app'));
    expect(sentences[ImportProblem.tooLarge], contains('Pick a different'));
  });

  h.appTest('a double tap on Import picks once', (tester) async {
    h.files.holdPick = Completer<void>();
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.ensureVisible(importButton);
    await settle(tester);
    await tester.tap(importButton);
    await tester.pump();
    await tester.tap(importButton, warnIfMissed: false);
    await tester.pump();
    h.files.holdPick!.complete();
    await settle(tester);
    expect(h.files.picks, 1);
  });

  h.appTest('while the check runs the screen says so and ignores taps', (
    tester,
  ) async {
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, _backupBytes);
    h.files.nextPick = Picked('b.zip', bytes);
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.ensureVisible(importButton);
    await settle(tester);
    await tester.tap(importButton);
    await tester.pump();
    await tester.pump();
    // Right after the pick the check is running.
    expect(find.text(S.importReading), findsOneWidget);
    // A tap on Import, Export or Back does nothing meanwhile.
    await tester.tap(exportButton, warnIfMissed: false);
    await tester.pump();
    expect(h.files.saved, isEmpty);
    await waitFor(tester, find.text(S.importConfirmTitle), rounds: 400);
    expect(find.text(S.importReading), findsNothing);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
  });

  // What an import closes and drops.

  h.appTest('an import ends the rest and its alert, and keeps this phone\'s '
      'own settings', (tester) async {
    await h.real(tester, () async {
      await _seedNow(h.db);
      await h.db.setRestAlert(true);
      await h.db.setHealthOn(true);
      await h.db.setHealthWeights(false);
      await h.db.setHealthLastRead(HealthType.weights, 123456);
    });
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester, fakeStore: true);
    // Starts a rest the way a logged set does.
    final scope = AppScope.of(tester.element(find.byType(Scaffold).first));
    scope.restTimer!.start(1, 90);
    await settle(tester);
    expect(scope.restTimer!.isActive, isTrue);
    expect(h.alert.calls, contains('schedule'));
    h.alert.calls.clear();

    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    expect(scope.restTimer!.isActive, isFalse);
    expect(h.alert.calls, contains('cancel'));
    // This phone's own values stay; the last-read time is forgotten.
    final s = await h.real(tester, () => h.db.getHealthSettings());
    expect(s.on, isTrue);
    expect(s.weights, isFalse);
    expect(s.weightsLastReadMs, isNull);
    expect(await h.real(tester, () => h.db.getRestAlert()), isTrue);
  });

  // The Undo of an old message must not survive an import: it would act on
  // whatever imported row now has the old id. After a successful import every
  // tab is built again, so nothing a tab held is left.
  final undoAnywhere = find.text('Undo', skipOffstage: false);

  Future<void> importOver(
    WidgetTester tester,
    Uint8List bytes, {
    Future<void> Function()? whileAsking,
  }) async {
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    // The notice's ten seconds pass quickly in fake time: do what shows the
    // Undo again here, right before the step that must clear it.
    await whileAsking?.call();
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
  }

  Future<DeletedMeal> deletedOldMeal(WidgetTester tester) =>
      h.real(tester, () async {
        final m = await h.db.saveMeal(
          now: at('2026-11-12', 8, 0),
          localDate: '2026-11-12',
          slotId: 1,
          lines: [_line('Old toast', 100)],
        );
        return h.db.deleteMeal(m.meal.id);
      });

  h.appTest('a pending Undo on Home is gone after an import and its rows '
      'are not put back', (tester) async {
    final deleted = await deletedOldMeal(tester);
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    final home = tester.state<HomeScreenState>(find.byType(HomeScreen));
    await importOver(
      tester,
      bytes,
      whileAsking: () async {
        home.showFoodResult(FoodDeleted(deleted), (_) {});
        await tester.pump();
        // Still there right before Replace.
        expect(undoAnywhere, findsOneWidget);
      },
    );
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Today'));
    await settle(tester);
    // Where the Undo was, there is nothing to tap, and the tab is a new one.
    expect(undoAnywhere, findsNothing);
    final fresh = tester.state<HomeScreenState>(find.byType(HomeScreen));
    expect(fresh, isNot(same(home)));
    expect(fresh.notice, isNull);
    // Only the backup's meals are in the database.
    expect((await h.real(tester, () => currentDataCounts(h.db))).meals, 3);
  });

  h.appTest('a pending Undo on the Summary tab is gone after an import and '
      'its rows are not put back', (tester) async {
    final deleted = await deletedOldMeal(tester);
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Summary'));
    await settle(tester);
    _summary(tester).showFoodResult(FoodDeleted(deleted), (_) {});
    await settle(tester);
    expect(undoAnywhere, findsOneWidget);
    final oldSummary = _summary(tester);
    await importOver(
      tester,
      bytes,
      whileAsking: () async {
        _summary(tester).showFoodResult(FoodDeleted(deleted), (_) {});
        await tester.pump();
        expect(undoAnywhere, findsOneWidget);
      },
    );
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Summary'));
    await settle(tester);
    expect(undoAnywhere, findsNothing);
    expect(_summary(tester), isNot(same(oldSummary)));
    expect(_summary(tester).notice, isNull);
    expect((await h.real(tester, () => currentDataCounts(h.db))).meals, 3);
  });

  h.appTest('a pending Undo of a deleted routine on the Workouts tab is gone '
      'after an import, and the routine stays deleted', (tester) async {
    await h.real(
      tester,
      () => h.db.createRoutine('Push A', [
        const RoutineExerciseInput(
          exerciseRef: 'wger:192',
          exerciseName: 'Bench press',
          targetSets: 3,
        ),
      ], at('2026-11-01', 9, 0)),
    );
    // The backup has a deleted routine under the same id (1).
    final bytes = await h.real(tester, () async {
      final d = AppDatabase(NativeDatabase.memory());
      final r = await d.createRoutine('Pull B', [
        const RoutineExerciseInput(
          exerciseRef: 'wger:192',
          exerciseName: 'Bench press',
          targetSets: 3,
        ),
      ], at('2026-11-01', 9, 0));
      await d.deleteRoutine(r.routine.id);
      final b = Uint8List.fromList(
        await exportArchive(
          d,
          now: DateTime.utc(2026, 11, 1, 20),
          appVersion: '1.0.0',
        ),
      );
      await d.close();
      return b;
    });
    await h.openApp(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    await waitFor(tester, find.text('Edit'));
    await tester.tap(find.text('Edit').first);
    await settle(tester);
    await waitFor(tester, find.byTooltip('More options'));
    await tester.tap(find.byTooltip('More options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Delete routine'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Routine "Push A" deleted.'), findsOneWidget);
    expect(undoAnywhere, findsOneWidget);
    final oldWorkouts = tester.state<State>(find.byType(WorkoutsTab));

    await importOver(
      tester,
      bytes,
      whileAsking: () async {
        // The message is still there right before Replace (its ten seconds
        // are not up): put it back by deleting nothing more, check it.
        expect(undoAnywhere, findsOneWidget);
      },
    );
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    expect(undoAnywhere, findsNothing);
    expect(
      tester.state<State>(find.byType(WorkoutsTab)),
      isNot(same(oldWorkouts)),
    );
    expect(find.textContaining('deleted.'), findsNothing);
    // The imported routine is still deleted: nothing brought it back.
    final routines = await h.real(
      tester,
      () => h.db.select(h.db.routines).get(),
    );
    expect(routines.single.name, 'Pull B');
    expect(routines.single.archived, isTrue);
  });

  h.appTest('a pending Undo of a saved cardio session on the Workouts tab is '
      'gone after an import, and no imported session is deleted', (
    tester,
  ) async {
    await h.real(tester, () async {
      final table = await MetTable.load();
      await h.db.saveWeight(180, UnitSystem.imperial, at('2026-11-09', 7, 0));
      await h.db.saveCardio(table, _run, at('2026-11-12', 7, 0));
    });
    // The backup holds two sessions, so the new session's id (2) is one of
    // its own.
    final bytes = await h.real(tester, () async {
      final table = await MetTable.load();
      final d = AppDatabase(NativeDatabase.memory());
      await d.saveCardio(table, _run, at('2026-11-01', 7, 0));
      await d.saveCardio(table, _run, at('2026-11-02', 7, 0));
      final b = Uint8List.fromList(
        await exportArchive(
          d,
          now: DateTime.utc(2026, 11, 3, 20),
          appVersion: '1.0.0',
        ),
      );
      await d.close();
      return b;
    });
    await h.openApp(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    await tester.tap(find.text(S.logCardio));
    await settle(tester);
    await waitFor(tester, find.widgetWithText(ActionChip, S.cardioOther));
    await tester.enterText(find.widgetWithText(TextField, 'Duration'), '30');
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Running saved'), findsOneWidget);
    expect(undoAnywhere, findsOneWidget);
    final oldWorkouts = tester.state<State>(find.byType(WorkoutsTab));

    await importOver(
      tester,
      bytes,
      whileAsking: () async => expect(undoAnywhere, findsOneWidget),
    );
    await tester.pageBack();
    await settle(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    expect(undoAnywhere, findsNothing);
    expect(
      tester.state<State>(find.byType(WorkoutsTab)),
      isNot(same(oldWorkouts)),
    );
    expect(find.textContaining('Running saved'), findsNothing);
    final rows = await h.real(
      tester,
      () => h.db.select(h.db.cardioSessions).get(),
    );
    expect(rows, hasLength(2));
    expect(rows.every((r) => r.deletedAtMs == null), isTrue);
  });

  // The Weight tab's messages are snack bars on the app's own messenger: a
  // rebuilt tab does not remove them, and hiding the current one leaves a
  // queued one. Two messages in quick succession, then More inside the hide
  // animation, left an Undo that reached Settings.
  Future<void> logWeightQuickly(WidgetTester tester, String text) async {
    await tester.tap(find.text('+ Log'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  h.appTest('two Weight messages in a row leave no Undo on More or Settings, '
      'and an imported weigh-in is not touched', (tester) async {
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    await logWeightQuickly(tester, '181.8');
    expect(find.text('Undo'), findsOneWidget);
    await settle(tester);
    // The second message hides the first, which is still reversing when More
    // is tapped.
    await logWeightQuickly(tester, '182.2');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
    await tester.pump(const Duration(milliseconds: 50));
    await settle(tester);
    expect(undoAnywhere, findsNothing);
    await importOver(tester, bytes);
    await tester.pageBack();
    await settle(tester);
    expect(undoAnywhere, findsNothing);
    final rows = await h.real(
      tester,
      () => h.db.select(h.db.weightEntries).get(),
    );
    expect(rows, hasLength(2));
    expect(rows.every((r) => r.deletedAtMs == null), isTrue);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    expect(find.textContaining('78.2 kg'), findsWidgets);
    expect(find.textContaining('182.2'), findsNothing);
  });

  h.appTest('a snack bar with an Undo showing on Settings is cleared before an '
      'import writes', (tester) async {
    final bytes = await h.real(tester, _backupBytes);
    var undone = false;
    await h.openApp(tester);
    await h.openSettings(tester);
    ScaffoldMessenger.of(tester.element(find.byType(SettingsScreen))).showSnackBar(
      SnackBar(
        content: const Text('Old message'),
        duration: const Duration(minutes: 5),
        action: SnackBarAction(label: 'Undo', onPressed: () => undone = true),
      ),
    );
    await tester.pump();
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    await settle(tester);
    expect(find.text('Old message'), findsNothing);
    expect(find.text('Undo'), findsNothing);
    expect(undone, isFalse);
  });

  h.appTest('after an import Home and Weight show the imported rows with no '
      'restart', (tester) async {
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, () async {
      final d = AppDatabase(NativeDatabase.memory());
      await _seedBackup(d);
      // A meal today, so Home lists it.
      await d.saveMeal(
        now: at('2026-11-12', 8, 0),
        localDate: '2026-11-12',
        slotId: 1,
        lines: [_line('Imported eggs', 140)],
      );
      final b = Uint8List.fromList(
        await exportArchive(
          d,
          now: DateTime.utc(2026, 11, 1, 20),
          appVersion: '1.0.0',
        ),
      );
      await d.close();
      return b;
    });
    await h.openApp(tester);
    // The Workouts tab is built on first use: open it before the import.
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    expect(find.text('No routines yet.'), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    expect(find.textContaining('200'), findsWidgets);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    await tester.pageBack();
    await settle(tester);
    // Weight tab: the backup is in kilograms (172.4 lb is 78.2 kg).
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weight'));
    await settle(tester);
    expect(find.textContaining('78.2 kg'), findsWidgets);
    expect(find.textContaining('200'), findsNothing);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    expect(find.text('Push A'), findsOneWidget);
    expect(find.text('No routines yet.'), findsNothing);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Today'));
    await settle(tester);
    expect(find.textContaining('Imported eggs'), findsWidgets);
    expect(find.textContaining('Old toast'), findsNothing);
  });

  // A7: the copy of a big file by the picker has words on screen.

  h.appTest('while the picker copies the file the screen says it is reading '
      'the backup', (tester) async {
    h.files.holdPick = Completer<void>();
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.ensureVisible(importButton);
    await settle(tester);
    await tester.tap(importButton);
    await tester.pump();
    await tester.pump();
    expect(find.text(S.importReading), findsOneWidget);
    h.files.holdPick!.complete();
    await settle(tester);
    expect(find.text(S.importReading), findsNothing);
  });

  // The picker's leftovers are cleaned when the app starts and again when
  // Settings opens.

  h.appTest('the app start and opening Settings each tidy what an interrupted '
      'pick left', (tester) async {
    await h.openApp(tester);
    expect(h.files.tidies, 1);
    await h.openSettings(tester);
    expect(h.files.tidies, 2);
  });

  // A9: the two ways a backup can fail to be saved.

  h.appTest('a backup that could not be built says so, and never opens the '
      'save dialog', (tester) async {
    // A table the export reads but the screens here do not.
    await h.real(
      tester,
      () => h.db.customStatement('DROP TABLE learned_matches'),
    );
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, exportButton);
    await waitFor(tester, find.text(S.exportBuildFailed));
    expect(find.text(S.exportBuildFailed), findsOneWidget);
    expect(find.text(S.exportSaveFailed), findsNothing);
    expect(h.files.saved, isEmpty);
    // Nothing in the words says to pick another place: nothing was picked.
    expect(S.exportBuildFailed, isNot(contains('place')));
    expect(S.exportSaveFailed, contains('different place'));
  });

  // A11: Export first, when the save does not end well.

  for (final outcome in [SaveOutcome.cancelled, SaveOutcome.failed]) {
    h.appTest('Export first with a ${outcome.name} save comes back to the '
        'same question and changes nothing', (tester) async {
      await h.real(tester, () => _seedNow(h.db));
      final bytes = await h.real(tester, _backupBytes);
      final before = await h.real(tester, () => _dump(h.db));
      h.files.nextSave = SaveResult(outcome);
      await h.openApp(tester);
      await h.openSettings(tester);
      await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
      await tester.tap(find.text('Export first'));
      await tester.pump();
      await waitUntil(tester, () => h.files.saved.isNotEmpty);
      await waitFor(tester, find.text(S.importConfirmTitle), rounds: 100);
      await settle(tester);
      expect(h.files.saved, hasLength(1));
      expect(find.text(S.importConfirmTitle), findsOneWidget);
      expect(find.text('Replace all data'), findsOneWidget);
      expect(await h.real(tester, () => _dump(h.db)), equals(before));
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      if (outcome == SaveOutcome.failed) {
        expect(find.text(S.exportSaveFailed), findsOneWidget);
      }
    });
  }

  // A11: Back does nothing while the cover is up.

  h.appTest('Back does nothing while the backup is being read', (
    tester,
  ) async {
    h.files.holdPick = Completer<void>();
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.ensureVisible(importButton);
    await settle(tester);
    await tester.tap(importButton);
    await tester.pump();
    await tester.pump();
    expect(find.text(S.importReading), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(S.settingsTitle), findsOneWidget);
    expect(find.text(S.importReading), findsOneWidget);
    h.files.holdPick!.complete();
    await settle(tester);
    expect(find.text(S.settingsTitle), findsOneWidget);
  });

  h.appTest('the import does not wait for a health read that is running, and '
      'that read stores nothing when it ends', (tester) async {
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, _backupBytes);
    await h.real(tester, () => h.db.setHealthOn(true));
    // The read at the start of the app is running and held.
    h.store.hold = Completer<void>();
    await h.openApp(tester);
    expect(h.store.calls, contains('weights'));
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    expect(find.textContaining('Imported:'), findsOneWidget);
    expect((await h.real(tester, () => currentDataCounts(h.db))).meals, 3);
    // Released afterwards: it sets no last read time.
    h.store.hold!.complete();
    await settle(tester);
    final s = await h.real(tester, () => h.db.getHealthSettings());
    expect(s.weightsLastReadMs, isNull);
    expect(s.workoutsLastReadMs, isNull);
  });

  // A10: the cover hides what is under it from a screen reader too.

  h.appTest('while the cover is up the content under it is hidden from a '
      'screen reader and the health privacy row cannot be opened', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    h.files.holdPick = Completer<void>();
    await h.openApp(tester);
    await h.openSettings(tester);
    await tester.scrollUntilVisible(
      find.text(S.healthPrivacyRow),
      100,
      scrollable: scrollIn<SettingsScreen>(),
    );
    await settle(tester);
    // The whole semantics tree as text: what a screen reader can reach.
    String reachable() => tester.binding.renderViews.first.owner!.semanticsOwner!
        .rootSemanticsNode!
        .toStringDeep();
    expect(reachable(), contains(S.settingsImport));
    expect(reachable(), contains(S.healthPrivacyRow));
    await tester.tap(importButton);
    await tester.pump();
    await tester.pump();
    expect(find.text(S.importReading), findsOneWidget);
    expect(reachable(), contains(S.importReading));
    expect(reachable(), isNot(contains(S.settingsImport)));
    expect(reachable(), isNot(contains(S.healthPrivacyRow)));
    // And the row's own tap is off, whatever reaches it.
    final row = tester.widget<ListTile>(
      find.widgetWithText(ListTile, S.healthPrivacyRow, skipOffstage: false),
    );
    expect(row.onTap, isNull);
    h.files.holdPick!.complete();
    await settle(tester);
    expect(reachable(), contains(S.settingsImport));
    handle.dispose();
  });

  // A10: counts that cannot be read must not leave the screen silent.

  h.appTest('counts that cannot be read before the question: the screen says '
      'so and changes nothing', (tester) async {
    final fail = _FailCounts();
    h.db = AppDatabase(NativeDatabase.memory().interceptWith(fail));
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, _backupBytes);
    final before = await h.real(tester, () => _dump(h.db));
    await h.openApp(tester);
    await h.openSettings(tester);
    fail.on = true;
    h.files.nextPick = Picked('b.zip', bytes);
    await h.tapOn(tester, importButton);
    await waitFor(tester, find.text(S.importCompareFailed), rounds: 400);
    expect(find.text(S.importCompareFailed), findsOneWidget);
    expect(find.text(S.importConfirmTitle), findsNothing);
    expect(find.text(S.importReading), findsNothing);
    fail.on = false;
    expect(await h.real(tester, () => _dump(h.db)), equals(before));
    // The screen is usable again.
    expect(
      tester.widget<OutlinedButton>(importButton).onPressed,
      isNotNull,
    );
  });

  h.appTest('counts that cannot be read after the import: it says Imported.', (
    tester,
  ) async {
    final fail = _FailCounts();
    h.db = AppDatabase(NativeDatabase.memory().interceptWith(fail));
    await h.real(tester, () => _seedNow(h.db));
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    fail.on = true;
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.text(S.importDonePlain), rounds: 400);
    expect(find.text(S.importDonePlain), findsOneWidget);
    fail.on = false;
    expect((await h.real(tester, () => currentDataCounts(h.db))).meals, 3);
    expect(find.text(S.importReplacing), findsNothing);
  });

  // A11: a backup that does not say when it was made.

  h.appTest('a backup with no exportedAt shows the question without a date', (
    tester,
  ) async {
    await h.real(tester, () => _seedNow(h.db));
    final bytes = _mutated(
      await h.real(tester, _backupBytes),
      (doc) => doc.remove('exportedAt'),
    );
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    expect(
      find.text(
        'daybook-2026-11-01.zip: 3 meals, 2 weigh-ins, 1 workout, '
        '0 cardio sessions.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('made'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
  });

  // A11: the message after an import is from what is stored, not the file.

  h.appTest('the Imported message comes from the counts read back after the '
      'write', (tester) async {
    // A trigger on this phone's database deletes a workout as it is imported,
    // so what is stored differs from what the file holds.
    await h.real(
      tester,
      () => h.db.customStatement(
        'CREATE TRIGGER drop_workout AFTER INSERT ON workouts BEGIN '
        'DELETE FROM workouts WHERE id = NEW.id; END',
      ),
    );
    final bytes = await h.real(tester, _backupBytes);
    await h.openApp(tester);
    await h.openSettings(tester);
    await pickAndCheck(tester, bytes, until: find.text(S.importConfirmTitle));
    // The question reports the file: 1 workout.
    expect(find.textContaining('1 workout'), findsOneWidget);
    await tester.tap(find.text('Replace all data'));
    await tester.pump();
    await waitFor(tester, find.textContaining('Imported:'), rounds: 400);
    expect(
      find.textContaining('Imported: 3 meals, 2 weigh-ins, 0 workouts'),
      findsOneWidget,
    );
  });

  // A11: the units switch reaches the set row, the cardio screen and Goals.

  h.appTest('after the units switch a workout set, the cardio screen and the '
      'Goals screen show kilograms and kilometers', (tester) async {
    await h.real(tester, () async {
      await h.db.saveWeight(180, UnitSystem.imperial, at('2026-11-12', 7, 0));
      final w = await h.db.startEmptyWorkout(at('2026-11-12', 8, 0));
      await h.db.addExercise(w.workout!.id, 'wger:192', 'Bench press', sets: 1);
      await h.db.customStatement(
        'UPDATE workout_sets SET weight_kg = 80, reps = 8',
      );
    });
    await h.openApp(tester);
    await h.openSettings(tester);
    await h.tapOn(tester, find.text('kg and cm'));
    await tester.pageBack();
    await settle(tester);
    // The set row of the running workout.
    await tester.tap(find.widgetWithText(NavigationDestination, 'Workouts'));
    await settle(tester);
    await tester.tap(find.text(S.returnToWorkout));
    await settle(tester);
    await waitFor(tester, find.text('Bench press'));
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.textContaining(' lb'), findsNothing);
    await tester.pageBack();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    // The cardio screen.
    await tester.tap(find.text(S.logCardio));
    await settle(tester);
    await waitFor(tester, find.widgetWithText(ActionChip, S.cardioOther));
    expect(find.text('km'), findsOneWidget);
    expect(find.text('mi'), findsNothing);
    await tester.tap(find.byType(CloseButton));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    // The Goals screen.
    await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text(S.moreGoals),
      100,
      scrollable: find
          .descendant(
            of: find.byType(MoreScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text(S.moreGoals));
    await settle(tester);
    await waitFor(tester, find.textContaining('Latest weigh-in'));
    expect(find.textContaining('Latest weigh-in: 81.6 kg'), findsOneWidget);
    expect(find.textContaining(' lb'), findsNothing);
  });
}
