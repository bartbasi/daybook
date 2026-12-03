// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// The cardio flow (speed target 6) on a real build or in the whole app,
// written once and used twice: by test/speed/cardio_speed_test.dart (an
// in-memory database) and by integration_test/flows_test.dart (a real build,
// the real database). Like the other flows it finds widgets by type and by
// their words, reads the database through the app's own AppScope, and looks
// only at the rows its own steps added. Every tap goes through the
// TapCounter. Typing is not a tap.
//
// What it assumes when it starts: nothing about the database. On a fresh
// install there is no recent activity (so it picks Running with Other..., which
// is in view without a scroll because nothing is picked) and maybe no weigh-in
// (the weight flow runs before it and deletes its own weigh-in, so there is
// none, but this does not rely on that): the estimate is checked only when the
// app itself finds a weigh-in for the day. A device that already has a Running
// session has Running picked, and with the keyboard up Other... is then above
// the view: run the flow on a fresh install, as CI does.
//
// The steps: Home > Cardio > Other... > search "running 10 min/mile" > pick
// the first row (Running, 6-6.3 mph) > Duration 30 > Distance 3.1 > Save >
// Home lists the session under Exercise. Then Cardio again, the target path:
// Running is picked and Duration has the cursor; type 30, tap Distance, type
// the distance, Save: 3 counted taps (Cardio, Distance, Save). Then both
// sessions are deleted through the screen's menu (Undo is not used), and the
// flow ends on Home.
//
// The counted target taps of that second session (Cardio, Distance and Save)
// never scroll in code: they are in view or the flow fails. The distance is
// typed in the user's unit (miles or kilometers, as the database says).

import 'package:daybook/data/database.dart';
import 'package:daybook/data/goal_data.dart';
import 'package:daybook/data/settings_data.dart';
import 'package:daybook/screens/cardio/cardio_screen.dart';
import 'package:daybook/strings.dart';
import 'package:daybook/util/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/speed/tap_counter.dart';
import 'flow_helpers.dart';
import 'weight_flow.dart' show appDatabase, waitFor;

// The row of the search that comes first for the words below: "Running,
// 6-6.3 mph (10 min/mile)". The search is not a lazy list that has to load:
// the row is at the top, so no scroll is needed to reach it.
// This relies on the Compendium's wording: the flow fails with a clear
// message when the first row is another.
const _query = 'running 10 min/mile';
const _pickCode = '12050';

Finder _homeCardio() => find.widgetWithText(FilledButton, S.addCardio);
Finder _duration() => find.widgetWithText(TextField, S.cardioDuration);
Finder _distance() => find.widgetWithText(TextField, S.cardioDistance);

bool _hasCursor(WidgetTester tester, Finder field) {
  final editable = find.descendant(
    of: field,
    matching: find.byType(EditableText),
  );
  return editable.evaluate().isNotEmpty &&
      tester.widget<EditableText>(editable).focusNode.hasFocus;
}

Future<List<CardioSession>> _allRows(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() => db.select(db.cardioSessions).get()))!;

/// The one session that is not in [known]. Waits for it.
Future<CardioSession> _newRow(
  WidgetTester tester,
  AppDatabase db,
  Set<int> known,
) async {
  late List<CardioSession> found;
  await until(tester, () async {
    found = [
      for (final r in await db.select(db.cardioSessions).get())
        if (!known.contains(r.id)) r,
    ];
    return found.length == 1;
  }, 'one new cardio session');
  return found.single;
}

/// Waits for the cardio screen to be open and loaded (its chips show). It
/// does not wait for the cursor: see [_waitForCursor].
Future<void> _waitForScreen(WidgetTester tester) async {
  await waitForWidget(
    tester,
    find.widgetWithText(ActionChip, S.cardioOther),
    'the cardio screen',
  );
}

Future<void> _waitForCursor(WidgetTester tester, Finder field) async {
  await waitFor(tester, () => _hasCursor(tester, field), 'the cursor');
}

/// Moves Home's list (see [scrollHomeForChecks]) until the Exercise header can
/// be seen, then waits for the row of [id], which is built once its data has
/// loaded.
Future<Finder> _exerciseRow(WidgetTester tester, int id) async {
  await scrollHomeForChecks(tester, find.text(S.homeExercise));
  final row = find.byKey(ValueKey('cardio-$id'));
  await waitForWidget(tester, row, 'the session under Exercise');
  return row;
}

/// The distance to type in the user's unit, and what it is in meters.
(String, double) _distanceFor(UnitSystem units) => units == UnitSystem.imperial
    ? ('3.1', milesToMeters(3.1))
    : ('5', kmToMeters(5));

Future<void> runCardioFlow(WidgetTester tester, {double keyboard = 0}) async {
  keyboardHeight = keyboard;
  final db = appDatabase(tester);
  final units = (await tester.runAsync(db.getUnits))!;
  final (typed, meters) = _distanceFor(units);
  final before = {for (final r in await _allRows(tester, db)) r.id};
  final known = {...before};
  var taps = TapCounter(tester);

  try {
    // Home > Cardio.
    await tapInView(tester, taps, _homeCardio());
    await _waitForScreen(tester);
    await setKeyboard(tester, up: true);
    // Other... > search > pick. Nothing is picked yet and nothing has the
    // cursor, so Other... is in view without a scroll.
    await tapInView(tester, taps, find.widgetWithText(ActionChip, S.cardioOther));
    final search = find.widgetWithText(TextField, S.cardioSearchHint);
    await waitForWidget(tester, search, 'the activity search');
    // The search has the cursor already: no tap on it.
    await _waitForCursor(tester, search);
    await taps.type(search, _query);
    final pick = find.byKey(const ValueKey('activity-$_pickCode'));
    await waitForWidget(tester, pick, 'Running 6-6.3 mph in the search');
    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('activity-'),
    );
    expect(
      (rows.evaluate().first.widget.key! as ValueKey<String>).value,
      'activity-$_pickCode',
      reason:
          'the first row of the search for "$_query" is no longer '
          '$_pickCode: the Compendium wording changed',
    );
    await flowTap(tester, taps, pick);
    await waitUntilGone(
      tester,
      find.text(S.cardioSearchTitle),
      'the search to close',
    );
    // Duration 30, Distance 3.1. The pick gives Duration the cursor, so it
    // is typed into without a tap; Distance needs one.
    await _waitForCursor(tester, _duration());
    await taps.type(_duration(), '30');
    await flowTap(tester, taps, _distance());
    await tester.pump();
    await taps.type(_distance(), typed);
    await tester.pump(const Duration(milliseconds: 300));
    await tapInView(tester, taps, find.widgetWithText(FilledButton, S.save));
    await setKeyboard(tester, up: false);
    // Cardio, Other..., the pick, a tap on Distance, Save.
    taps.expectCount(5, flow: 'Log cardio the first time');
    final first = await _newRow(tester, db, known);
    await waitUntilGone(
      tester,
      find.byType(CardioScreen),
      'the cardio screen to close',
    );
    expect(first.activityName, 'Running');
    expect(first.activityCode, _pickCode);
    expect(first.durationSeconds, 1800);
    expect(first.distanceMeters, closeTo(meters, 1e-9));
    // The estimate is there when the app finds a weigh-in for the day.
    final weight = await tester.runAsync(
      () => db.weightOnOrBefore(first.localDate),
    );
    if (weight == null) {
      expect(first.kcalEstimated, isNull);
    } else {
      expect(first.kcalEstimated, closeTo(9.3 * weight.weightKg * 0.5, 1e-9));
    }
    known.add(first.id);
    // Home lists it under Exercise.
    await _exerciseRow(tester, first.id);

    // Cardio again, the target path: Running is picked and Duration has the
    // cursor. Type 30, tap Distance, type the distance, Save: 3 counted taps.
    taps = TapCounter(tester);
    await tapInView(tester, taps, _homeCardio()); // 1
    await _waitForScreen(tester);
    // The bar at the bottom names the picked activity. On a device the
    // keyboard is already up here (Duration has the cursor) and the list above
    // has the chips out of view, so the bar is what is looked at. In the
    // simulated run the keyboard goes up just after.
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('cardio-bar-name')))
          .data,
      'Running',
      reason: 'the last activity is picked and the bar says so',
    );
    await setKeyboard(tester, up: true);
    await _waitForCursor(tester, _duration());
    await taps.type(_duration(), '30');
    await tapInView(tester, taps, _distance()); // 2, no scroll
    await tester.pump();
    await taps.type(_distance(), typed);
    await tester.pump(const Duration(milliseconds: 300));
    await tapInView(tester, taps, find.widgetWithText(FilledButton, S.save)); // 3
    await setKeyboard(tester, up: false);
    taps.expectCount(3, flow: 'Log cardio again');
    final second = await _newRow(tester, db, known);
    await waitUntilGone(
      tester,
      find.byType(CardioScreen),
      'the cardio screen to close',
    );
    expect(second.activityName, 'Running');
    expect(second.durationSeconds, 1800);
    expect(second.distanceMeters, closeTo(meters, 1e-9));
    known.add(second.id);

    // Delete both through the menu of the open session (no Undo).
    for (final id in [second.id, first.id]) {
      final row = await _exerciseRow(tester, id);
      await flowTap(tester, taps, row);
      final menu = find.byTooltip(S.cardioMenu);
      await waitForWidget(tester, menu, 'the session screen');
      await flowTap(tester, taps, menu);
      final delete = find.text(S.delete);
      await waitForWidget(tester, delete, 'the menu');
      await flowTap(tester, taps, delete);
      await waitUntilGone(
        tester,
        find.byType(CardioScreen),
        'the session screen to close',
      );
      await until(tester, () async {
        final r = await (db.select(db.cardioSessions)
              ..where((c) => c.id.equals(id)))
            .getSingle();
        return r.deletedAtMs != null;
      }, 'the session to be deleted');
    }
    // On Home: the screen closes onto it.
    expect(_homeCardio(), findsOneWidget);
  } finally {
    await setKeyboard(tester, up: false);
    // CI removes the app after each entry file. This is for a phone or a
    // simulator that is kept: what the flow added is taken out, deleted ones
    // too.
    await tester.runAsync(
      () => (db.delete(db.cardioSessions)
            ..where((c) => c.id.isNotIn(before)))
          .go(),
    );
    await pumpSome(tester);
  }
}
