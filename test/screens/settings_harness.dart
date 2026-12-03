// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:daybook/app.dart';
import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/platform/backup_files.dart';
import 'package:daybook/platform/health_sync.dart';
import 'package:daybook/platform/link_opener.dart';
import 'package:daybook/platform/rest_alert.dart';
import 'package:daybook/screens/more/more_screen.dart';
import 'package:daybook/screens/more/settings_screen.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// What the Settings screen tests share (tasks 7.2 and 8.2): an in memory
// database, a clock the test moves, a fake save dialog and picker, a fake
// health store, and every channel the app could use recorded.

/// Records what it is asked and answers what the test says.
class FakeBackupFiles extends BackupFiles {
  final saved = <(String, Uint8List)>[];
  SaveResult nextSave = const SaveResult(SaveOutcome.saved);
  PickResult nextPick = const PickCancelled();
  int picks = 0;
  int tidies = 0;

  /// Holds the pick (or the save) until it completes.
  Completer<void>? holdPick;
  Completer<void>? holdSave;

  @override
  Future<SaveResult> save(String name, Uint8List bytes) async {
    saved.add((name, bytes));
    await holdSave?.future;
    return nextSave;
  }

  @override
  Future<void> tidy() async => tidies++;

  @override
  Future<PickResult> pick(int maxBytes) async {
    picks++;
    await holdPick?.future;
    return nextPick;
  }
}

/// A health store the test controls. Records every call.
class FakeStore extends HealthSync {
  FakeStore({this.source = 'health_connect'});

  @override
  final String source;

  HealthAccess access = HealthAccess.granted;
  Object? accessError;
  Object? weightsError;
  Object? workoutsError;
  List<HealthWeight> weights = [];
  final calls = <String>[];

  /// Holds each read until it completes (a read that is running).
  Completer<void>? hold;

  @override
  Future<HealthAccess> requestAccess() async {
    calls.add('access');
    if (accessError != null) throw accessError!;
    return access;
  }

  @override
  Future<List<HealthWeight>> readWeights(int a, int b) async {
    calls.add('weights');
    await hold?.future;
    if (weightsError != null) throw weightsError!;
    return weights;
  }

  @override
  Future<List<HealthWorkout>> readWorkouts(int a, int b) async {
    calls.add('workouts');
    await hold?.future;
    if (workoutsError != null) throw workoutsError!;
    return const [];
  }
}

/// A link opener that records every address and answers what the test says.
class FakeLinks extends LinkOpener {
  final opened = <Uri>[];
  bool result = true;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return result;
  }
}

/// A rest alert that records what it is asked.
class SpyRestAlert extends RestAlert {
  final calls = <String>[];

  @override
  Future<bool> requestPermission() async {
    calls.add('request');
    return true;
  }

  @override
  Future<bool> isAllowed() async => true;

  @override
  Future<void> schedule(int endUtcMs) async => calls.add('schedule');

  @override
  Future<void> cancel() async => calls.add('cancel');
}

/// The first scrollable inside the screen [T] (the screens under it are
/// still in the tree).
Finder scrollIn<T extends Widget>() => find
    .descendant(of: find.byType(T), matching: find.byType(Scrollable))
    .first;

Now at(String date, int h, int m, [int offset = -360]) =>
    Now.fromLocal(date, h * 60 + m, offset);

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Waits (a little at a time, outside the fake clock) until [finder] finds
/// something, for at most 60 rounds.
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  int rounds = 60,
}) async {
  for (var i = 0; i < rounds && finder.evaluate().isEmpty; i++) {
    await settle(tester);
  }
}

const _deviceInfoChannel = 'dev.fluttercommunity.plus/device_info';

/// Waits (a little at a time, outside the fake clock) until [done] is true,
/// for at most [rounds] rounds. For what runs on another isolate, such as the
/// export.
Future<void> waitUntil(
  WidgetTester tester,
  bool Function() done, {
  int rounds = 100,
}) async {
  for (var i = 0; i < rounds && !done(); i++) {
    await settle(tester);
  }
}

class SettingsHarness {
  late AppDatabase db;
  late Now now;
  late FakeBackupFiles files;
  late FakeLinks links;
  late FakeStore store;
  late SpyRestAlert alert;

  /// Every call on the health plugin's channel and on the device info channel
  /// it uses (there must be none while sync is off and no fake store is
  /// given).
  final healthChannel = <String>[];

  void register() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      now = at('2026-11-12', 17, 29);
      files = FakeBackupFiles();
      links = FakeLinks();
      store = FakeStore();
      alert = SpyRestAlert();
      healthChannel.clear();
    });
  }

  /// A test with the plugin channels answered, the app unmounted at the end,
  /// and the database closed.
  void appTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      final m = tester.binding.defaultBinaryMessenger;
      for (final c in ['home_widget', 'home_widget/updates']) {
        m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
      }
      m.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      for (final c in ['flutter_health', _deviceInfoChannel]) {
        m.setMockMethodCallHandler(MethodChannel(c), (call) async {
          healthChannel.add('$c ${call.method}');
          return null;
        });
      }
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(
          () => db.close().timeout(
            const Duration(seconds: 5),
            onTimeout: () {},
          ),
        );
        for (final c in ['home_widget', 'home_widget/updates']) {
          m.setMockMethodCallHandler(MethodChannel(c), null);
        }
        m.setMockMethodCallHandler(SystemChannels.platform, null);
        for (final c in ['flutter_health', _deviceInfoChannel]) {
          m.setMockMethodCallHandler(MethodChannel(c), null);
        }
      }
    });
  }

  Future<void> openApp(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    double textScale = 1,
    bool fakeStore = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      DaybookApp(
        db: db,
        clock: () => now,
        foodsPath: Completer<String>().future,
        restAlert: alert,
        healthSync: fakeStore ? store : null,
        backupFiles: files,
        linkOpener: links,
      ),
    );
    await settle(tester);
  }

  /// More tab, then Settings.
  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(tester);
    // At a big text size the row is below the first screen of the list.
    await tester.scrollUntilVisible(
      find.text('Settings'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(MoreScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);
    await tester.tap(find.text('Settings'));
    await settle(tester);
    await waitFor(tester, find.text('Units'));
  }

  /// Scrolls [finder] into view, taps it, and lets the screen settle.
  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    // The list is lazy: a row below the first screen is not built yet.
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        100,
        scrollable: scrollIn<SettingsScreen>(),
      );
    }
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<T> real<T>(WidgetTester tester, Future<T> Function() f) async =>
      (await tester.runAsync(f)) as T;
}
