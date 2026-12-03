// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// What the device flows share (workout_flow.dart, cardio_flow.dart): waiting
// for a screen, tapping only when a touch would reach the target, and the
// simulated keyboard of a run without a device. Moved out of workout_flow.dart
// without changing what they do.

import 'package:flutter/widgets.dart' show ScrollableState, Scrollable;
import 'package:flutter_test/flutter_test.dart';

import '../../test/speed/tap_counter.dart';
import 'weight_flow.dart' show waitFor;

// The height of the on-screen keyboard to simulate while a text field has the
// cursor. Zero on a device, where the real keyboard comes up by itself.
var keyboardHeight = 0.0;

Future<void> setKeyboard(WidgetTester tester, {required bool up}) async {
  if (keyboardHeight == 0) return;
  if (up) {
    tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
  } else {
    tester.view.resetViewInsets();
  }
  await tester.pump(const Duration(milliseconds: 100));
}

/// Pumps, with real time passing for the database, until [done] answers true.
Future<void> until(
  WidgetTester tester,
  Future<bool> Function() done,
  String what,
) async {
  for (var i = 0; i < 200; i++) {
    if ((await tester.runAsync(done))!) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('Gave up waiting for $what');
}

Future<void> waitForWidget(WidgetTester tester, Finder f, String what) async {
  await waitFor(tester, () => f.evaluate().isNotEmpty, what);
  // Let a route finish sliding in.
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> waitUntilGone(WidgetTester tester, Finder f, String what) async {
  await waitFor(tester, () => f.evaluate().isEmpty, what);
  await tester.pump(const Duration(milliseconds: 500));
}

/// Whether a touch at the centre of [f] would reach it.
bool hits(WidgetTester tester, Finder f) {
  final target = tester.renderObject(f);
  final hit = tester.hitTestOnBinding(tester.getCenter(f));
  return hit.path.any((e) => identical(e.target, target));
}

/// With a keyboard up on a small screen, a list also scrolls by itself (the
/// field with the cursor is brought back into view), and a list ignores
/// touches while it scrolls like that. A person would tap again a moment
/// later, so this waits, for up to two seconds, until a touch at the centre
/// of [f] would reach it. It does not scroll.
Future<void> waitForHit(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 20; i++) {
    if (hits(tester, f)) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('A touch on $f would not reach it after 2 seconds');
}

/// One counted tap on something that may be below the fold of a small phone:
/// it is scrolled into view first, then the tap waits for the target to be
/// hittable (see [waitForHit]).
Future<void> flowTap(WidgetTester tester, TapCounter taps, Finder f) async {
  var ready = false;
  for (var i = 0; i < 20 && !ready; i++) {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 100));
    ready = hits(tester, f);
  }
  if (!ready) fail('A touch on $f would not reach it after 20 tries');
  await taps.tap(f);
  await tester.pump(const Duration(milliseconds: 100));
}

/// One counted tap on a target of a speed number: it must already be in view
/// without scrolling, as on a phone, so no scroll is hidden in the count.
Future<void> tapInView(WidgetTester tester, TapCounter taps, Finder f) async {
  final box = tester.getRect(f);
  final view = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(
    box.top >= 0 && box.bottom <= view.height,
    isTrue,
    reason:
        'the target is in view without scrolling: ${box.top} to ${box.bottom} '
        'of ${view.height}',
  );
  await waitForHit(tester, f);
  await taps.tap(f);
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> pumpSome(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The one scroll a flow may do in code: Home's list is moved down, in steps,
/// until [header] can be SEEN (the list builds only what is near the screen,
/// so a header is built before it can be reached). It is used only to look at
/// rows and to delete them, after every counted target tap of the flow, and
/// never before one. The rule test in test/speed/weight_speed_test.dart forbids
/// every other jumpTo and animateTo under integration_test/flows, and allows
/// this function by its name.
Future<void> scrollHomeForChecks(WidgetTester tester, Finder header) async {
  final home = tester.state<ScrollableState>(find.byType(Scrollable).first);
  for (var i = 0; i < 30; i++) {
    if (header.evaluate().isNotEmpty && hits(tester, header)) return;
    final p = home.position;
    p.jumpTo((p.pixels + 200).clamp(p.minScrollExtent, p.maxScrollExtent));
    await tester.pump(const Duration(milliseconds: 100));
  }
}
