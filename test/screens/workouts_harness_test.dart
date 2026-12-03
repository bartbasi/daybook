// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:daybook/data/cardio_data.dart';
import 'package:daybook/data/database.dart';
import 'package:daybook/data/met_table.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'workouts_harness.dart';

// The harness opens a database in setUp. A test that puts its own in place of
// it must not leave the first one open (memory is short on the test machine).

void main() {
  final h = WorkoutHarness()..register();

  test('putting a database in place of the first closes the first', () async {
    final first = h.db;
    // Opened and watched: a watched query ends when its database is closed.
    final ended = Completer<void>();
    final watch = first.select(first.settings).watch().listen(
      (_) {},
      onDone: ended.complete,
    );
    await first.select(first.settings).get();

    final second = AppDatabase(NativeDatabase.memory());
    addTearDown(second.close);
    h.db = second;
    expect(identical(h.db, second), isTrue);
    await ended.future.timeout(const Duration(seconds: 5));
    await watch.cancel();
  });

  // What this checks, and no more: a test body that returns while a save is
  // still held by its own interceptor (a cardio insert started in the test's
  // zone, as a tap on Save does) ends normally and the database closes. It
  // was checked that taking out the harness's release of the gates does not
  // make this fail: drift's close does not wait for a statement held in an
  // interceptor, so the release is a precaution that no test here can show
  // working. The hang that was seen once in a cardio test is not reproduced.
  h.appTest('a body that ends with a save still held finishes normally and '
      'the database closes', (tester) async {
    final held = _HoldInsert()..hold = h.gate();
    h.db = AppDatabase(NativeDatabase.memory().interceptWith(held));
    final table = (await tester.runAsync(MetTable.load))!;
    // Started in the test's own zone, as a tap on Save is.
    unawaited(
      h.db.saveCardio(
        table,
        const CardioInput(activityCode: '12050', durationSeconds: 1800),
        at('2026-11-12', 12, 0),
      ),
    );
    for (var i = 0; i < 5 && !held.reached; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    expect(held.reached, isTrue, reason: 'the insert is held');
    expect(held.hold!.isCompleted, isFalse);
  });
}

/// Holds the insert of a cardio session until [hold] completes.
class _HoldInsert extends QueryInterceptor {
  Completer<void>? hold;
  var reached = false;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (statement.contains('cardio_sessions')) {
      reached = true;
      await hold?.future;
    }
    return super.runInsert(executor, statement, args);
  }
}
