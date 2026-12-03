// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:daybook/app.dart';
import 'package:daybook/clock.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/platform/health_sync.dart';
import 'package:daybook/screens/more/health_privacy_screen.dart';
import 'package:daybook/strings.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 7.1: the app reads at start and when it comes back to the front, and
// with sync off it never calls the health channel at all.

class _Counting extends HealthSync {
  int reads = 0;
  @override
  String get source => 'health_connect';
  @override
  Future<HealthAccess> requestAccess() async => HealthAccess.granted;
  @override
  Future<List<HealthWeight>> readWeights(int a, int b) async {
    reads++;
    return const [];
  }

  @override
  Future<List<HealthWorkout>> readWorkouts(int a, int b) async => const [];
}

void main() {
  late AppDatabase db;
  var now = Now.fromLocal('2026-11-12', 7 * 60, -360);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = Now.fromLocal('2026-11-12', 7 * 60, -360);
  });

  Future<void> open(WidgetTester tester, HealthSync store) async {
    final m = tester.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
      const MethodChannel('home_widget'),
      (c) async => null,
    );
    m.setMockMethodCallHandler(
      const MethodChannel('home_widget/updates'),
      (c) async => null,
    );
    addTearDown(() {
      m.setMockMethodCallHandler(const MethodChannel('home_widget'), null);
      m.setMockMethodCallHandler(
        const MethodChannel('home_widget/updates'),
        null,
      );
      m.setMockMethodCallHandler(const MethodChannel('flutter_health'), null);
    });
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      DaybookApp(
        db: db,
        clock: () => now,
        foodsPath: Completer<String>().future,
        healthSync: store,
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
    await tester.runAsync(db.close);
  }

  Future<void> resume(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  testWidgets('sync off: start and resume make no call on the health channel',
      (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_health'),
      (c) async {
        calls.add(c);
        return null;
      },
    );
    // The real wrapper, which would call the channel if it were asked.
    await open(tester, PluginHealthSync(platform: TargetPlatform.android));
    await resume(tester);
    await resume(tester);
    expect(calls, isEmpty);
    await close(tester);
  });

  testWidgets('sync on: a read at start, and one when the app comes back '
      'after the wait', (tester) async {
    final store = _Counting();
    await tester.runAsync(() async {
      await db.setHealthOn(true);
    });
    await open(tester, store);
    expect(store.reads, 1);
    // Straight back to the front: too soon, no second read.
    await resume(tester);
    expect(store.reads, 1);
    now = Now(utcMs: now.utcMs + 20 * 60000, offsetMinutes: -360);
    await resume(tester);
    expect(store.reads, 2);
    await close(tester);
  });

  testWidgets('the app no longer asks anything on the launch channel',
      (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('daybook/launch'),
      (c) async {
        calls.add(c);
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('daybook/launch'),
        null,
      ),
    );
    await open(tester, _Counting());
    await resume(tester);
    expect(calls, isEmpty);
    expect(find.byType(HealthPrivacyScreen), findsNothing);
    await close(tester);
  });

  testWidgets('the in-app privacy screen shows the text', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HealthPrivacyScreen()));
    expect(find.text(S.healthPrivacyTitle), findsOneWidget);
    expect(find.textContaining('Nothing is sent anywhere else'), findsOneWidget);
    expect(find.textContaining('lists Steps as well'), findsOneWidget);
  });
}
