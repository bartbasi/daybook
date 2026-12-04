// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

// The weight flow (speed target 3), the food flow (speed target 1), the
// workout flow (speed targets 4 and 5), the cardio flow (speed target 6), and
// two flows that need earlier days: a saved meal and "same as yesterday"
// (speed target 2) and yesterday's and last week's workout (speed target 4).
// All on a real build: the real app, the real database file on the device, the
// real food data and the real clock. CI runs it on an Android emulator and an
// iOS simulator. Each flow is also a widget test (test/speed/weight_speed_test.dart,
// food_speed_test.dart, workout_speed_test.dart and cardio_speed_test.dart)
// that runs the same steps.
//
// All six flows run from this one file, with one app.main(). The iOS job retries
// only when the test never connected to the app, so a hang in a later file
// would never be retried, and each extra launch adds exposure and 2 to 4
// minutes. app_launch_test.dart and widget_launch_test.dart stay apart because
// they test the first run and the launch link.
//
// A test that ends clears the widget tree, and a second app.main() would open
// the database a second time. So the flows are groups of steps in one test,
// each its own function. Each starts from Home, reads only its own rows,
// deletes them at the end, and does not rely on the other, so the order does
// not matter, except that the past workout flow runs before the workout flow
// (see earlier_days_flow.dart).
//
// The earlier days (a meal yesterday, a saved meal, a routine with workouts
// yesterday and last week) are written into the database file before
// app.main(), through the app's own database class, which is then closed. The
// two flows that use them check at their start that the run has not crossed
// midnight (or moved to the next meal slot) since the seeding, and fail with a
// message that says so. A crossing in the middle of a flow fails as an
// ordinary wait that gave up. A failure in any flow still removes the seeded
// rows at the end.

import 'package:daybook/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'flows/cardio_flow.dart';
import 'flows/earlier_days_flow.dart';
import 'flows/flow_helpers.dart' show pumpSome;
import 'flows/food_flow.dart';
import 'flows/weight_flow.dart';
import 'flows/workout_flow.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the food, weight, workout and cardio flows, and the saved meal, '
      'same as yesterday and past workout flows, each from Home, in one run '
      'of the app', (tester) async {
    final earlier = (await tester.runAsync(seedEarlierDaysOnDevice))!;
    app.main();
    await waitFor(
      tester,
      () => find.byType(NavigationBar).evaluate().isNotEmpty,
      'the app to start',
      tries: 480, // about 60 seconds, as in app_launch_test.dart
    );

    final db = appDatabase(tester);
    var flowsPassed = false;
    try {
      await runPastWorkoutFlow(tester, earlier);
      await runEarlierDaysFoodFlow(tester, earlier);
      await runFoodFlow(tester);
      await runWeightFlow(tester);
      await runWorkoutFlow(tester);
      await runCardioFlow(tester);
      flowsPassed = true;
    } finally {
      // Everything the seeding wrote goes, whatever the flows did. If this
      // fails while a flow failure is already on its way, the flow's failure
      // is the one that shows.
      try {
        await removeEarlierDays(db, earlier, settle: () => pumpSome(tester));
      } catch (_) {
        if (flowsPassed) rethrow;
      }
    }
  });
}
