// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'app_info.dart';
import 'data/nutrients.dart' show Nutrients;
import 'math/calorie_budget.dart' show roundForDisplay;
import 'util/dates.dart';
import 'util/units.dart';

// A few strings can only live in native files. If the app is renamed or the
// wording changes, look here too:
//   android/app/src/main/AndroidManifest.xml (app label)
//   android/app/src/main/res/values/widget_strings.xml (widget name and
//     description in the widget picker)
//   android/app/src/main/res/values/strings.xml (the title and
//     text that Health Connect asks for; test/platform/health_privacy_native_test.dart
//     checks that they say the same as healthPrivacyTitle and healthPrivacyText
//     below)
//   ios/Runner/Info.plist (CFBundleDisplayName, and the camera, photo and
//     health usage texts)
//   ios/WeightWidget/WeightWidget.swift (widget name and description in the
//     widget gallery)
//   ios/WeightWidget/Info.plist (CFBundleDisplayName of the widget)

/// All user-facing text, in one place.
class S {
  static const title = appName;

  // Bottom bar.
  static const tabToday = 'Today';
  static const tabSummary = 'Summary';
  static const tabWorkouts = 'Workouts';
  static const tabWeight = 'Weight';
  static const tabMore = 'More';

  // Home.
  static const homeToday = 'Today';
  static const homeWeightLabel = 'Weight';
  static const homeNoWeight = 'No weight yet.';
  static String homeTrend(String weight, String unit) => 'Trend $weight $unit';
  static const addFood = '+ Food';
  static const addWeight = 'Weight';
  static const addCardio = 'Cardio';
  static const undo = 'Undo';
  static const undoFailed = 'Could not undo. The weight is still saved.';
  static String weightSaved(String weight, String unit, String when) =>
      'Weight saved: $weight $unit, $when';

  // Weight sheet.
  static const weightTitle = 'Weight';
  static const weightField = 'Weight';
  static const change = 'Change';
  static const save = 'Save';
  static String lastWeight(String weight, String unit, String when) =>
      'Last: $weight $unit, $when';
  static const weightMissing = 'Enter your weight.';
  static String weightNotNumber(UnitSystem units) =>
      'Enter a number, like ${units == UnitSystem.imperial ? '181.8' : '82.5'}.';
  static const timeInFuture = 'That time has not happened yet.';
  static String weightOutOfRange(UnitSystem units) =>
      units == UnitSystem.imperial
      ? 'Enter a weight from 50 to 1,000 lb.'
      : 'Enter a weight from 22.7 to 453.6 kg.';
  static String saveFailed(String typed, String unit) =>
      'Could not save. Your $typed $unit is still here. '
      'Tap Save to try again.';

  // Weight tab and the edit sheet.
  static const logWeight = '+ Log';
  static const range1Month = '1 month';
  static const range3Months = '3 months';
  static const range1Year = '1 year';
  static const rangeAll = 'All';
  static const trendToday = 'Trend today';
  static String trendChange(
    String direction,
    String amount,
    String unit,
    int days,
  ) => '$direction $amount $unit in $days days';
  static const trendDown = 'Down';
  static const trendUp = 'Up';
  static String trendSame(int days) => 'No change in $days days';
  static const weighIns = 'Weigh-ins';
  static const noWeighIns = 'No weigh-ins yet. Tap + Log to add one.';
  static const chartKey =
      "Dots: weigh-ins. Line: trend, labeled with today's value.";
  static String chartLabel(
    String from,
    String to,
    String trendFrom,
    String trendTo,
    String unit,
  ) => 'Weight, $from to $to. Trend from $trendFrom to $trendTo $unit.';
  static String chartLabelOne(
    String from,
    String to,
    String trend,
    String unit,
  ) => 'Weight, $from to $to. Trend $trend $unit.';
  static const fromHealthConnect = 'from Health Connect';
  static const fromAppleHealth = 'from Apple Health';
  static const editWeightTitle = 'Edit weigh-in';
  static const dateField = 'Date';
  static const timeField = 'Time';
  static const delete = 'Delete';
  static String enteredNote(String source, String created) => switch (source) {
    'health_connect' => 'From Health Connect. Created $created.',
    'apple_health' => 'From Apple Health. Created $created.',
    _ => 'Entered by hand. Created $created.',
  };
  static String weightDeleted(String weight, String unit, String day) =>
      'Deleted $weight $unit from $day';
  static const weighInGone = 'That weigh-in is no longer in your list.';
  static const deleteFailed =
      'Could not delete. The weigh-in is still in your list.';
  static const undoDeleteFailed =
      'Could not undo. The weigh-in is still deleted.';

  // Home-screen widget. Dart writes these words into the widget's data.
  static const widgetTitle = '$appName weight';
  static const widgetNoWeight = 'No weight yet';
  static const widgetTapToLog = 'Tap to log';

  // More.
  static const moreTitle = 'More';

  // Dates and times (used by Home and the weight sheet).
  static String unitWord(UnitSystem units) =>
      units == UnitSystem.imperial ? 'lb' : 'kg';

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _weekdaysLong = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// 'Thursday, Nov 12'.
  static String dateLong(String localDate) {
    final d = parseDate(localDate);
    return '${_weekdaysLong[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';
  }

  /// '7:02 am' from minutes since local midnight.
  static String timeOfDay(int minuteOfDay) {
    final h = minuteOfDay ~/ 60;
    final m = minuteOfDay % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
  }

  /// 'today', 'yesterday', or 'Wed, Nov 11' (with the year for another year).
  static String dayWord(String localDate, String today) {
    if (localDate == today) return 'today';
    if (localDate == addDays(today, -1)) return 'yesterday';
    final d = parseDate(localDate);
    final year = d.year == parseDate(today).year ? '' : ', ${d.year}';
    return '${_weekdays[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}$year';
  }

  /// 'Nov 11', with the year ('Nov 11, 2025') for another year.
  static String monthDay(String localDate, String today) {
    final d = parseDate(localDate);
    final year = d.year == parseDate(today).year ? '' : ', ${d.year}';
    return '${_months[d.month - 1]} ${d.day}$year';
  }

  /// 'Wed, Nov 11' (never 'yesterday'), with the year for another year.
  static String dayShort(String localDate, String today) {
    final d = parseDate(localDate);
    return '${_weekdays[d.weekday - 1]}, ${monthDay(localDate, today)}';
  }

  /// For the weigh-in list: 'Today, Nov 12, 7:02 am' or 'Wed, Nov 11, 6:55 am'.
  static String weighInWhen(String localDate, int minute, String today) {
    final day = localDate == today
        ? 'Today, ${monthDay(localDate, today)}'
        : dayShort(localDate, today);
    return '$day, ${timeOfDay(minute)}';
  }

  /// For a sentence: 'today 7:02 am'.
  static String whenInSentence(String localDate, int minute, String today) =>
      '${dayWord(localDate, today)} ${timeOfDay(minute)}';

  /// For a label: 'Today, 7:02 am'.
  static String whenAsLabel(String localDate, int minute, String today) {
    final w = dayWord(localDate, today);
    return '${w[0].toUpperCase()}${w.substring(1)}, ${timeOfDay(minute)}';
  }

  // Food entry screen, and the meal rows and messages on Home.
  static const foodBoxHint =
      'Type what you ate, for example: 2 eggs, toast with butter, coffee';
  static const foodBoxHintMore = 'Tap to type more';
  static const foodBoxLabel = 'What you ate';
  static const foodClose = 'Close';
  static const foodPreviousDay = 'Previous day';
  static const foodNextDay = 'Next day';
  static const foodMenu = 'More options';
  static const foodDeleteMeal = 'Delete meal';
  static const foodSaveAsSaved = 'Save as a saved meal';
  static const foodMealPicker = 'Meal';
  static String foodEditing(String slot) => 'Editing $slot';
  static const foodSheetStale = 'That line changed. Tap it again.';
  static const foodSheetRefusedAmount =
      'The text cannot show that amount, so nothing was changed.';
  static const foodSheetRefusedRemove =
      'That item could not be taken out cleanly, so nothing was changed.';
  static const foodSheetRefusedFood =
      'That food could not be used here, so nothing was changed.';
  static const foodSheetAmountReset =
      'That food could not keep the amount, so it is set to its usual amount.';
  static const foodSheetForgetFailed =
      'Could not forget that match. Try again.';
  static const foodGroupAdded = 'Added';
  static const foodGroupTyped = 'From your text';
  static const foodLoading = 'Getting the food list ready...';
  static const foodSaveFailed =
      'Could not save. Your meal is still here. Try again.';
  static const foodDeleteFailed = 'Could not delete. The meal is still logged.';
  static const foodParseFailed =
      'Could not read that just now. Keep typing and it will catch up.';
  static const foodParserStopped =
      'The food list stopped working. Your text is kept.';
  static const tryAgain = 'Try again';
  static const fixOne = 'Fix 1 item';
  static String fixItems(int n) => n == 1 ? fixOne : 'Fix $n items';
  static String itemsNotCounted(int n) =>
      n == 1 ? '1 item not counted' : '$n items not counted';

  // The correction sheet (grammar 8.3, food-entry frames 4, 7 and 8).
  static const sheetYouTyped = 'You typed';
  static const sheetAmount = 'Amount';
  static const sheetUnit = 'Unit';
  static const sheetMultiplier = 'Multiplier';
  static const sheetBareCount = 'count';
  static const sheetWhichFood = 'Which food?';
  static const sheetFoodsLabel = 'Foods to choose from';
  static const sheetCurrentPick = 'Current pick';
  static const sheetRemembered =
      'Your pick is remembered when you save the meal.';
  static const sheetSearchHint = 'Search all foods';
  static const sheetNoResults = 'No foods found.';
  static String sheetNothingMatches(
    String words, {
    bool canScan = false,
    bool canCreate = false,
  }) {
    final ways = [
      if (canScan) 'scan the package',
      if (canCreate) 'make it your own food',
    ];
    final tail = switch (ways.length) {
      0 => '',
      1 => ', or ${ways[0]}',
      _ => ', ${ways[0]}, or ${ways[1]}',
    };
    return 'Nothing in the food list or your own foods matches "$words". '
        'Search with other words$tail.';
  }

  static const sheetScan = 'Scan its barcode';
  static String sheetCreate(String name) => 'Create a food called "$name"';
  static const sheetAddOwn = 'Add it as your own food';
  static const sheetAddOwnShort = 'Add it';

  // Barcode scanning (food-entry frames 9, 10 and 7).
  static const scanButton = 'Scan';
  static const scanButtonLabel = 'Scan a barcode';
  static const scanTitle = 'Scan a barcode';
  static const scanHelp = 'Point the camera at the barcode.';
  static const scanPrivacy =
      'The number is looked up on Open Food Facts. Nothing else is sent.';
  static const scanTypeNumber = 'Type the number instead';
  static const scanUseCamera = 'Use the camera instead';
  static const scanNumberLabel = 'Barcode number';
  static const scanLookUp = 'Look up';
  static const scanNumberBad =
      'Enter the 8, 12, 13 or 14 digits printed under the barcode.';
  static const scanNumberCheck =
      'That number does not look right. Check the digits under the barcode '
      'and try again.';
  static const scanLooking = 'Looking it up on Open Food Facts...';
  static const scanNoPermission =
      'Camera access is off, so $appName cannot scan. To scan a barcode, '
      'allow the camera for $appName in your phone\'s settings. You can also '
      'type the number instead.';
  static const scanCameraFailed =
      'The camera could not start. You can type the number instead.';
  static String scanNotFound(String code) =>
      'No product found for $code. Add it as your own food?';
  static const scanNoConnection =
      'Could not reach Open Food Facts. Check the connection and try again.';
  static const scanSaveFailed =
      'Could not save that product. Nothing was added. Try again.';
  static const sheetRemove = 'Remove from meal';
  static const sheetForget = 'Forget this match';
  static const sheetDone = 'Done';
  static const sheetUseFood = 'Use a food instead';
  static const sheetQuantityBad = 'Enter a number above 0.';
  static const sheetRowHint = 'Double tap to choose this food';

  /// 'tbsp, 30 g': the unit with the weight of the current amount.
  static String sheetUnitWeight(String unit, double grams) =>
      '$unit, ${_gramsText(grams)} g';
  static String sheetRowLabel(String name, String sub) => '$name. $sub';

  /// The dataset of a food, for a row of the sheet. Empty for a food whose
  /// dataset is not known (a stored entry being edited): no label then.
  static String datasetName(String? dataset) => switch (dataset) {
    null => '',
    'fndds' => 'USDA FNDDS',
    'sr_legacy' => 'USDA SR Legacy',
    'foundation' => 'USDA Foundation',
    'local' => 'My food',
    'off' => 'Open Food Facts (ODbL)',
    _ => 'USDA',
  };

  /// '2 tbsp' or '2' for a bare count, as in the sheet's rows.
  static String sheetAmountShort(double? q, String? unit) {
    if (q == null) return '';
    final u = unit ?? '';
    return u.isEmpty ? quantityText(q) : '${quantityText(q)} $u';
  }

  /// 'USDA FNDDS. 2 tbsp, 39 kcal. Current pick' (frame 4). A search result
  /// from the worker has no amount and may have no energy.
  static String sheetRowSub({
    required String dataset,
    String amount = '',
    double? kcalValue,
    bool current = false,
  }) {
    final tail = [
      if (amount.isNotEmpty) amount,
      if (kcalValue != null) kcal(kcalValue),
    ].join(', ');
    return [
      if (dataset.isNotEmpty) dataset,
      if (tail.isNotEmpty) tail,
      if (current) sheetCurrentPick,
    ].join('. ');
  }

  // The markers on a line: each is a word and a shape (grammar 8.2).
  static const markerGuess = 'Guess';
  static const markerAssumed = 'Assumed';
  static const markerNotFound = 'Not found';
  static const markerYourPick = 'Your pick';
  static const markerScanned = 'Scanned';
  static const lineNotCounted = 'not counted';
  static const lineTapToPick = 'Tap to pick a food';
  static String lineItems(int n) => n == 1 ? '1 item' : '$n items';

  /// '1,255' style, for kcal.
  static String count(int n) {
    final s = n.abs().toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return '${n < 0 ? '-' : ''}$out';
  }

  /// '167 kcal'. A food with no energy value shows '-'.
  static String kcal(double? v) =>
      v == null ? '- kcal' : '${count(v.round())} kcal';
  static String _gram(double? v) => v == null ? '-' : count(v.round());
  static String macros(double? p, double? c, double? f) =>
      'P ${_gram(p)}  C ${_gram(c)}  F ${_gram(f)}';

  static String _trimmed(double v, int decimals) {
    var s = v.toStringAsFixed(decimals);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }

  static String quantityText(double q) => _trimmed(q, 2);
  static String _gramsText(double g) =>
      g >= 10 ? g.round().toString() : _trimmed(g, 1);

  /// '2 slice, 56 g', '1, 200 g' for a bare count, '200 g' when the amount is
  /// already in the base unit.
  static String amountText(
    double q,
    String unit,
    double base,
    String baseUnit,
  ) {
    final b = '${_gramsText(base)} $baseUnit';
    if (unit.isEmpty) return '${quantityText(q)}, $b';
    if (unit == baseUnit && (q - base).abs() < 0.05) return b;
    return '${quantityText(q)} $unit, $b';
  }

  /// The multiplier of a saved meal header, shown only when it is not 1.
  static String multiplierText(double m) {
    if (m == 0.5) return '× ½';
    return '× ${_trimmed(m, 2)}';
  }

  static String _spokenUnit(String unit, double q) {
    final one = q == 1;
    return switch (unit) {
      'g' => one ? 'gram' : 'grams',
      'ml' => one ? 'milliliter' : 'milliliters',
      'oz' => one ? 'ounce' : 'ounces',
      'fl oz' => one ? 'fluid ounce' : 'fluid ounces',
      'tbsp' => one ? 'tablespoon' : 'tablespoons',
      'tsp' => one ? 'teaspoon' : 'teaspoons',
      'cup' => one ? 'cup' : 'cups',
      _ => unit,
    };
  }

  static String spokenAmount(
    double q,
    String unit,
    double base,
    String baseUnit,
  ) {
    final b = '${_gramsText(base)} ${_spokenUnit(baseUnit, base)}';
    if (unit.isEmpty) return '${quantityText(q)}, $b';
    if (unit == baseUnit && (q - base).abs() < 0.05) return b;
    return '${quantityText(q)} ${_spokenUnit(unit, q)}, $b';
  }

  /// "Guess. Cream, half and half. 2 tablespoons, 30 grams. 39 calories.
  /// Double tap to change." [markers] are the marker words, in order.
  static String spokenLine(
    List<String> markers,
    String name,
    String amount,
    double? kcal,
  ) =>
      '${[...markers, name, amount, if (kcal != null) '${count(kcal.round())} calories'].join('. ')}. '
      'Double tap to change.';
  static String spokenNotFound(String typed) =>
      '$markerNotFound. $typed. Not counted. Double tap to pick a food.';
  static String spokenHeader(
    String name,
    String? multiplier,
    int items,
    double? kcal,
  ) =>
      '${['Saved meal', name, ?multiplier, lineItems(items), if (kcal != null) '${count(kcal.round())} calories'].join('. ')}. '
      'Double tap to change.';
  static String _spokenGrams(double? v) =>
      v == null ? 'not listed' : '${count(v.round())} grams';
  static String spokenTotals(
    double? kcal,
    double? p,
    double? c,
    double? f,
    int notCounted,
  ) =>
      'Meal total: ${count((kcal ?? 0).round())} calories, '
      'protein ${_spokenGrams(p)}, carbs ${_spokenGrams(c)}, '
      'fat ${_spokenGrams(f)}.${notCounted > 0 ? ' ${itemsNotCounted(notCounted)}.' : ''}';

  /// The macros after the kcal in the totals bar.
  static String totalsMacros(double? p, double? c, double? f) =>
      '  ${macros(p, c, f)}';

  /// The typed words of a line, in quotes.
  static String quoted(String typed) => '"$typed"';

  /// A saved meal header's name, with its multiplier when it is not 1.
  static String headerTitle(String name, double? multiplier) =>
      multiplier == null || multiplier == 1
      ? name
      : '$name  ${multiplierText(multiplier)}';

  /// The foods of a meal in brief, for a Home row.
  static String foodsInBrief(List<String> names) => names.join(', ');

  /// 'Today, Nov 12', 'Yesterday, Nov 11' or 'Wed, Nov 4'.
  static String foodDate(String localDate, String today) {
    if (localDate == today) return 'Today, ${monthDay(localDate, today)}';
    if (localDate == addDays(today, -1)) {
      return 'Yesterday, ${monthDay(localDate, today)}';
    }
    return dayShort(localDate, today);
  }

  // Save as a saved meal.
  static const savedMealTitle = 'Save as a saved meal';
  static const savedMealName = 'Name';
  static const savedMealNameEmpty = 'Give it a name.';
  static const savedMealNeedsFix =
      'An item was not found, so the saved meal was not made. Fix it first.';
  static const savedMealFailed = 'Could not save the saved meal. Try again.';
  static String savedMealCreated(String name) => 'Saved meal "$name" created.';
  static const cancel = 'Cancel';

  // The chips row on the food screen (food-entry frame 1) and the message on
  // Home when a whole-meal chip logs at once (frame 12).
  static const chipsWholeLabel = 'Log a whole meal. Tap logs it now.';
  static const chipsWholeLabelAdds = 'Tap adds its items';
  static const chipsFoodLabel = 'Recent and frequent. Tap adds a line.';
  static const chipSameAsYesterday = 'Same as yesterday';
  static const chipSameAsYesterdayShort = 'same as yesterday';
  static String chipYesterdaySub(String slot, double? kcalValue) =>
      '$slot, ${kcal(kcalValue)}';
  static String spokenYesterdayChip(
    String slot,
    int items,
    double? kcalValue,
    bool logsNow,
  ) =>
      spokenWholeChip('$chipSameAsYesterday, $slot', items, kcalValue, logsNow);
  static String chipSavedSub(int items, double? kcalValue) =>
      '${lineItems(items)}, ${kcal(kcalValue)}';
  static String spokenWholeChip(
    String name,
    int items,
    double? kcalValue,
    bool logsNow,
  ) =>
      '${[name, '${lineItems(items)}${kcalValue == null ? '' : ', ${count(kcalValue.round())} calories'}'].join('. ')}. '
      '${logsNow ? 'Double tap to log it now.' : 'Double tap to add its items.'}';
  static String spokenFoodChip(String name, String amount, double? kcalValue) =>
      '${[amount.isEmpty ? name : '$name, $amount', if (kcalValue != null) '${count(kcalValue.round())} calories'].join('. ')}. '
      'Double tap to add a line.';
  static const chipSavedMealGone = 'That saved meal is no longer there.';
  static const chipsRowLabel = 'Meals and foods to add';
  static String mealLogged(
    String slot,
    String what,
    double? kcalValue, [
    String? day,
  ]) =>
      '$slot logged${day == null ? '' : ' for $day'}: $what, '
      '${kcalValue == null ? '-' : count(kcalValue.round())} kcal';

  // Saved meals under More (saved-meals frames 1 and 2).
  static const moreSavedMeals = 'Saved meals and aliases';
  static const moreSavedMealsNone = 'None yet';
  static String moreSavedMealsSummary(String first, int others) =>
      others <= 0 ? first : '$first and $others more';
  static const savedMealsTitle = 'Saved meals';
  static const savedMealsNew = '+ New';
  static const savedMealsNewLabel = 'New saved meal';
  static const savedMealsHelpType =
      "Type a saved meal's name, or one of its other names, in Food entry "
      'and it expands to its items.';
  static const savedMealsHelpMake =
      'To save a meal you logged: open it from Home, then "Save as a saved '
      'meal" in its menu.';

  /// '2 items, 260 kcal. Also typed as: usual breakfast, ub' (frame 1).
  static String savedMealRowSub(
    int items,
    double? kcalValue,
    List<String> names,
  ) =>
      '${lineItems(items)}, ${kcal(kcalValue)}'
      '${names.isEmpty ? '' : '. Also typed as: ${names.join(', ')}'}';
  static String savedMealRowLabel(String name, String sub) =>
      '$name. $sub. Double tap to edit.';
  static const savedMealEditNew = 'New saved meal';
  static const savedMealOtherNames = 'Other names you can type';
  static const savedMealNewName = 'New name';
  static const savedMealAddName = '+ Add';
  static String savedMealRemoveName(String name) => 'Remove the name $name';
  static const savedMealItemsHeading = 'Items';
  static const savedMealItemsEmpty = 'No items yet.';
  static const savedMealBoxHint =
      'Type to add items, the same way as Food entry';
  static const savedMealBoxLabel = 'Items to add';
  static const savedMealMenu = 'More options';
  static const savedMealDelete = 'Delete saved meal';
  static const savedMealNeedsItems = 'Add at least one item.';
  static const savedMealAliasEmpty = 'Type a name to add.';
  static String savedMealAliasInList(String p) =>
      '"$p" is already in this list.';
  static String savedMealAliasTaken(String p) =>
      '"$p" is already used by another saved meal. Pick a different name.';
  static const savedMealAliasBlank = 'A name was empty, so nothing was saved.';
  static String savedMealSavedMsg(String name) => 'Saved meal "$name" saved.';
  static String savedMealDeletedMsg(String name) =>
      'Saved meal "$name" deleted.';
  static const undoDeleteSavedMealFailed =
      'Could not undo. The saved meal is still deleted.';
  static const savedMealsLoadFailed = 'Could not read the saved meals.';
  static const savedMealDeleteFailed =
      'Could not delete. The saved meal is still there.';

  // My foods and recipes (food-editor frames 1 and 2).
  static const moreMyFoods = 'My foods and recipes';
  static const moreMyFoodsSub = 'Foods you made, recipes, scanned products';
  static const myFoodsTitle = 'My foods and recipes';
  static const myFoodsNew = '+ New';
  static const myFoodsNewLabel = 'New food or recipe';
  static const myFoodsNewFood = 'New food';
  static const myFoodsNewRecipe = 'New recipe';
  static const myFoodsEmpty =
      'Nothing here yet. Tap + New to make a food or a recipe.';
  static const myFoodsHelp =
      'A food or recipe you make here can be typed in Food entry like any '
      'other food.';
  static const myFoodsLoadFailed = 'Could not read your foods.';
  static const myFoodsMenu = 'More options';
  static const foodDelete = 'Delete food';
  static const recipeDelete = 'Delete recipe';
  static String myFoodSaved(String name) => '"$name" saved.';
  static String myFoodDeleted(String name) => '"$name" deleted.';
  static const myFoodUndoFailed = 'Could not undo. It is still deleted.';
  static String myFoodBarcodeTaken(String name) =>
      '"$name" is back. Its barcode now belongs to another food, so it was '
      'left off.';
  static const myFoodDeleteFailed = 'Could not delete. It is still there.';
  static const myFoodWriteFailed =
      'Could not save. Nothing was changed. Try again.';

  /// '120 kcal per serving', with the brand in front when there is one.
  static String foodRowSub(String? brand, double? kcalValue, String basis) =>
      '${brand == null ? '' : '$brand, '}${kcal(kcalValue)} $basis';
  static const basisServing = 'per serving';
  static const basisPer100g = 'per 100 g';
  static const basisPer100ml = 'per 100 ml';

  /// 'Scanned product, Brand, 60 kcal per 100 g'.
  static String scannedRowSub(String? brand, double? kcalValue, String basis) =>
      'Scanned product, ${brand == null ? '' : '$brand, '}${kcal(kcalValue)} '
      '$basis';
  static const scannedDelete = 'Delete';
  static String scannedDeleteLabel(String name) => 'Delete $name';
  static String scannedRowLabel(String name, String sub) =>
      '$name. $sub. $offCredit.';

  /// 'Recipe, 4 servings, 309 kcal a serving'.
  static String recipeRowSub(double servings, double? kcalPerServing) =>
      'Recipe, ${servingsText(servings)}, ${kcal(kcalPerServing)} a serving';
  static String servingsText(double n) =>
      n == 1 ? '1 serving' : '${quantityText(n)} servings';
  static String myFoodRowLabel(String name, String sub) => '$name. $sub.';

  /// A number typed back into a field: up to 4 decimals, no trailing zeros.
  static String numberText(double v) => _trimmed(v, 4);

  // The custom food editor.
  static const foodEditNew = 'New food';
  static const foodEditName = 'Name';
  static const foodEditNameEmpty = 'Give it a name.';
  static const foodEditBrand = 'Brand (optional)';
  static const foodEditBarcode = 'Barcode (optional)';
  static const foodEditBarcodeBad =
      'That barcode does not look right. Check the digits under the barcode.';
  static const foodEditBarcodeTaken = 'Another food already has this barcode.';
  static const foodEditFor = 'Nutrition is for';
  static const foodEditAmount = 'Amount';
  static const foodEditUnit = 'Unit';
  static const foodUnitServing = 'serving';
  static const foodUnitG = 'grams';
  static const foodUnitMl = 'milliliters';
  static const foodEditAmountBad = 'Enter an amount above 0.';
  static const foodEditWeight = 'One serving weighs (optional)';
  static const foodEditWeightBad = 'Enter a weight above 0, or leave it empty.';
  static const foodEditCaloriesEmpty = 'Enter the calories.';
  static const foodEditNumberBad = 'Enter a number, or leave it empty.';
  static const foodEditNumberComma =
      'Type it without the comma, for example 1000. A comma is read as a '
      'decimal point.';
  static String foodEditKcalTooHigh(String unit) =>
      'That works out to more than 900 kcal in 100 $unit, which no food has. '
      'Check the amount and the calories.';
  static String foodEditNutrientTooHigh(String unit) =>
      'That works out to more than 100 g in 100 $unit, which cannot be. '
      'Check the amount and this number.';
  static const foodEditPortionServing =
      'Pick another name. A serving already has its own portion.';
  static const foodEditPortionDigit =
      'Start the name with a letter, for example "slice".';

  // Nutrient names and unit words as the food editor shows them.
  static const unitKcal = 'kcal';
  static const unitG = 'g';
  static const unitMl = 'ml';
  static const unitMg = 'mg';
  static const unitMcg = 'µg';
  static String nutrientUnit(String unit) => switch (unit) {
    'kcal' => unitKcal,
    'g' => unitG,
    'mg' => unitMg,
    'µg' => unitMcg,
    _ => unit,
  };
  static String nutrientName(int id) => switch (id) {
    1008 => 'Calories',
    1003 => 'Protein',
    1005 => 'Carbs',
    1004 => 'Fat',
    1079 => 'Fiber',
    2000 => 'Sugar',
    1235 => 'Added sugar',
    1258 => 'Saturated fat',
    1257 => 'Trans fat',
    1253 => 'Cholesterol',
    1093 => 'Sodium',
    1092 => 'Potassium',
    1087 => 'Calcium',
    1089 => 'Iron',
    1090 => 'Magnesium',
    1095 => 'Zinc',
    1106 => 'Vitamin A',
    1162 => 'Vitamin C',
    1114 => 'Vitamin D',
    1109 => 'Vitamin E',
    1185 => 'Vitamin K',
    1175 => 'Vitamin B6',
    1178 => 'Vitamin B12',
    1190 => 'Folate',
    _ => '',
  };
  static const foodEditFix =
      'Some fields need a look. Each one says what is wrong.';
  static const foodEditMore = 'More nutrients';
  static String foodEditMoreHint(int others) =>
      'Fiber, sugar, sodium and $others more. Optional.';
  static const foodEditPortions = 'Portions';
  static const foodEditPortionsNone = 'None yet.';
  static const foodEditPortionsNeedWeight =
      'Give the weight of one serving above to use portions.';
  static const foodEditPortionAdd = '+ Add';
  static const foodEditPortionName = 'Portion name';
  static const foodEditPortionWeight = 'Weight';
  static const foodEditPortionBad =
      'Give each portion a name and a weight above 0.';
  static String foodEditPortionRemove(int n) => 'Remove portion $n';

  // The recipe editor.
  static const recipeEditNew = 'New recipe';
  static const recipeName = 'Name';
  static const recipeNameEmpty = 'Give it a name.';
  static const recipeIngredients = 'Ingredients';
  static const recipeIngredientsEmpty = 'No ingredients yet.';
  static const recipeBoxHint = 'Type to add ingredients';
  static const recipeBoxLabel = 'Ingredients to add';
  static const recipeMakes = 'Makes';
  static const recipeServingsUnit = 'servings';
  static const recipeServingsBad =
      'Enter how many servings it makes, a number above 0.';
  static const recipeNeedsIngredients = 'Add at least one ingredient.';
  static String recipeIngredientUnpriced(String name) =>
      'Could not work out "$name". Tap it to remove it or pick another food.';
  static String recipeAmountReset(List<String> names) =>
      '${names.length == 1 ? 'The amount of' : 'The amounts of'} '
      '${names.map((n) => '"$n"').join(', ')} could not be kept, because '
      '${names.length == 1 ? 'that food changed' : 'those foods changed'}. '
      'The usual amount is used.';
  static const recipePricing =
      'Working out the amounts again. You can change ingredients when that is '
      'done.';
  static String recipeContainsItself(String name) =>
      'A recipe cannot contain itself. Take "$name" out of the ingredients.';
  static const recipeFailed = 'Could not save the recipe. Try again.';
  static String recipeKcalServing(double kcalValue) =>
      '${count(kcalValue.round())} kcal a serving';
  static String recipeWhole(double kcalValue) =>
      'Whole: ${count(kcalValue.round())} kcal';
  static String recipeSpokenTotals(
    double kcalPerServing,
    double? p,
    double? c,
    double? f,
    double whole,
    int notCounted,
  ) =>
      'Each serving: ${count(kcalPerServing.round())} calories, '
      'protein ${_spokenGrams(p)}, carbs ${_spokenGrams(c)}, '
      'fat ${_spokenGrams(f)}. Whole recipe: ${count(whole.round())} '
      'calories.${notCounted > 0 ? ' ${itemsNotCounted(notCounted)}.' : ''}';

  // Home: the meals.
  static const homeMeals = 'Meals';
  static const mealEmpty = 'Nothing yet. Tap to add.';
  // [day] is set when the meal is for a day other than today.
  static String mealSaved(String slot, double? kcal, [String? day]) =>
      '$slot saved${day == null ? '' : ' for $day'}, '
      '${kcal == null ? '-' : count(kcal.round())} kcal';
  static String mealNotSaved(String slot) =>
      '${slot.isEmpty ? 'Meal' : slot} not saved';
  static String mealChangesNotSaved(String slot) =>
      slot.isEmpty ? 'Changes not saved' : 'Changes to $slot not saved';
  static String mealDeleted(String slot, double? kcal, [String? day]) =>
      '$slot deleted${day == null ? '' : ' for $day'}, '
      '${kcal == null ? '-' : count(kcal.round())} kcal';
  static const undoMealFailed = 'Could not undo. The meal is still saved.';
  static const undoDeleteMealFailed =
      'Could not undo. The meal is still deleted.';

  // More: the Goals row (settings frame 1).
  static const moreGoals = 'Goals';
  static const moreGoalsSub = 'Calories, macros, other nutrients';

  // Home: the budget card and the macro meters (home frames 1 and 2).
  static const homeSetGoals = 'Set your goals';
  static const homeSetGoalsSub = 'Work out how much you can eat each day.';
  static const homeKcalLeft = 'kcal left';
  static const homeKcalOver = 'kcal over';
  static const homeBudgetFailed =
      'Could not load your budget. It will try again when something changes.';

  /// 'Goal 2,138 + exercise 383 - food 1,266': the shown parts, so it adds up.
  static String homeBudgetSum(int goal, int exercise, int food) =>
      'Goal ${count(goal)} + exercise ${count(exercise)} - food ${count(food)}';
  static String homeBudgetSpoken(int left, int goal, int exercise, int food) =>
      '${count(left.abs())} kcal ${left < 0 ? 'over' : 'left'}. '
      'Goal ${count(goal)} plus exercise ${count(exercise)} '
      'minus food ${count(food)}.';

  /// '86 of 150 g', with ', over' once the goal is passed.
  static String homeMacroOf(int eaten, int goal, bool over) =>
      '${count(eaten)} of ${count(goal)} g${over ? ', over' : ''}';
  static String homeMacroSpoken(String name, int eaten, int goal, bool over) =>
      '$name, ${count(eaten)} of ${count(goal)} grams${over ? ', over' : ''}';

  // Food entry: the "left today" line in the totals bar (food-entry frames 1,
  // 3 and 13). [today] is false for another date.
  static String leftToday(int left, bool today, String after) =>
      '${count(left.abs())} ${left < 0 ? 'over' : 'left'} '
      '${today ? 'today' : 'that day'}$after';
  static const leftAfterThisMeal = ' after this meal';
  static const leftWithThisMeal = ' with this meal';

  // Goals (goals.html).
  static const goalsTitle = 'Goals';
  static String goalsResting(int kcal) =>
      'Resting rate (Mifflin-St Jeor): ${count(kcal)} kcal';
  static String goalsActivityLine(String factor, String level, int kcal) =>
      'x $factor ${level.toLowerCase()}: ${count(kcal)} kcal to stay the same';
  static String goalsRateLose(int kcal, String amount, String unit) =>
      '- ${count(kcal)} to lose $amount $unit a week';
  static String goalsRateGain(int kcal, String amount, String unit) =>
      '+ ${count(kcal)} to gain $amount $unit a week';
  static const goalsRateStay = 'No change, to stay the same';
  static const goalsKcalADay = 'kcal a day';
  static String goalsCalculated(String when) => 'Calculated $when.';
  static const goalsRecalculate = 'Recalculate';
  static String goalsNewFromWeighIn(String weight, String unit, String when) =>
      'New, from your latest weigh-in ($weight $unit, $when). '
      'Kept when you tap Save.';
  static const goalsDrifted =
      'Your weight or details changed after this goal was calculated. The '
      'steps above use them as they are now, so they do not add up to the '
      'goal. Tap Recalculate to update it.';
  static const goalsLowIntakeMen =
      'This is under 1,500 kcal a day, which is very low.';
  static const goalsLowIntakeWomen =
      'This is under 1,200 kcal a day, which is very low.';
  static const goalsNeedProfile =
      'Fill in About you below to see your calorie goal.';
  static const goalsNeedWeight =
      'Your calorie goal is worked out from your weight, and you have no '
      'weigh-in yet. Log your weight on Today, then come back. Or use your '
      'own calorie goal below.';
  static const goalsAbout = 'About you';
  static const goalsProfileMissing =
      'Fill in your sex, birth date and height to work out a calorie goal.';
  static const goalsSex = 'Sex (for the formula)';
  static const goalsMale = 'Male';
  static const goalsFemale = 'Female';
  static const goalsSexMissing = 'Pick male or female.';
  static const goalsBorn = 'Born';
  static const goalsBornMissing = 'Pick your birth date.';
  static const goalsBornFuture = 'Pick a birth date in the past.';
  static const goalsHeight = 'Height';
  static const goalsFeet = 'Feet';
  static const goalsInches = 'Inches';
  static const goalsCentimeters = 'Centimeters';
  static const unitFt = 'ft';
  static const unitIn = 'in';
  static const unitCm = 'cm';
  static const goalsHeightBad = 'Enter your height.';
  static const goalsHeightRange =
      'That height looks wrong. Check the feet and inches.';
  static const goalsHeightRangeMetric =
      'That height looks wrong. Enter it in centimeters, from 50 to 275.';
  static const goalsWeight = 'Weight';
  static const goalsWeightNote =
      'Comes from your weigh-ins. The calorie goal stays fixed until you tap '
      'Recalculate or save new goals, which use your latest weigh-in.';
  static String goalsLatestWeight(String weight, String unit, String when) =>
      'Latest weigh-in: $weight $unit, $when';
  static const goalsActivity = 'Activity, not counting logged workouts';
  static const goalsSedentary = 'Sedentary';
  static const goalsSedentaryNote = 'Desk job, little walking';
  static const goalsLightly = 'Lightly active';
  static const goalsLightlyNote = 'On your feet some of the day';
  static const goalsModerately = 'Moderately active';
  static const goalsModeratelyNote = 'On your feet most of the day';
  static const goalsVery = 'Very active';
  static const goalsVeryNote = 'Physical job';
  static const goalsExtra = 'Extra active';
  static const goalsExtraNote = 'Hard physical job every day';
  static String goalsFactor(String factor) => 'x $factor';
  static const goalsTarget = 'Target';
  static const goalsLose = 'Lose';
  static const goalsStay = 'Stay the same';
  static const goalsGain = 'Gain';
  static const goalsPerWeek = 'Per week';
  static String goalsRateChip(String amount, String unit) => '$amount $unit';
  static String goalsRateChipSpoken(String amount, String unit) =>
      '$amount $unit a week';
  static String goalsRateKept(String amount, String unit, String target) =>
      'Your saved rate is $amount $unit a week to $target. Pick one of these '
      'to change it.';
  static const goalsRateMissing = 'Pick how much you want to change a week.';
  static const goalsOwnHeader = 'Your own number';
  static const goalsOwnToggle = 'Use my own calorie goal instead';
  static const goalsOwnField = 'Calories a day';
  static const goalsOwnBad = 'Enter a whole number of calories above 0.';
  static String goalsOwnNotUsed(int kcal) =>
      'The calculated ${count(kcal)} is not used while this is on.';
  static const goalsAddBack = 'Exercise calories added to the day';
  static String goalsAddBackExample(int run, int added) =>
      "A ${count(run)} kcal run adds ${count(added)} to that day's budget.";
  static const goalsAddBackBad = 'Pick 0%, 50% or 100%.';
  static String percentOption(int p) => '$p%';
  static const goalsMacros = 'Macros';
  static const goalsGrams = 'Grams';
  static const goalsPercent = 'Percent';
  static const goalsTotal = 'Total';
  static String goalsKcal(int kcal) => '${count(kcal)} kcal';
  static String goalsGramsOut(int g) => '${count(g)} g';
  static const goalsMatches = 'Matches your calorie goal.';
  static String goalsMoreThanGoal(int kcal) =>
      'That is ${count(kcal)} kcal more than your calorie goal.';
  static String goalsLessThanGoal(int kcal) =>
      'That is ${count(kcal)} kcal less than your calorie goal.';
  static String goalsPercentAdds(int total, int left) => left >= 0
      ? 'Adds to $total%. $left% left.'
      : 'Adds to $total%. ${-left}% over.';
  static String goalsPercentNote(int pct, int goal, int kcal, int grams) =>
      'Grams follow the calorie goal: $pct% of ${count(goal)} kcal is '
      '${count(kcal)} kcal, or ${count(grams)} g of protein.';
  static const goalsMacrosIncomplete =
      'Fill in all three, or leave all three empty.';
  static const goalsMacrosWillClear =
      'Saving with these empty removes your macro goals.';
  static const goalsPercentBad = 'Enter a whole number from 0 to 100.';
  static String goalsPercentsDontAdd(int total) =>
      'The percents must add to 100. They add to $total%.';
  static const goalsOther = 'Other nutrients';
  static const goalsOtherUnsaved =
      'Not saved yet. Tap Save on Goals to keep these.';
  static const goalsOtherSub =
      'Fiber, sodium, vitamins and more. Daily Values unless you change them.';
  static const goalsApplies = 'Applies from today. Past days keep their goals.';
  static String goalsSaved(int? kcal) => kcal == null
      ? 'Saved. Your goals apply from today.'
      : 'Saved. Your goal is ${count(kcal)} kcal a day, from today.';
  static String goalsRecalculated(int? kcal) => kcal == null
      ? 'Recalculated.'
      : 'Recalculated. Your goal is ${count(kcal)} kcal a day, from today.';
  static const goalsSaveFailed =
      'Could not save. Nothing was changed. Tap Save to try again.';
  static const goalsRecalcFailed =
      'Could not recalculate. Nothing was changed. Tap Recalculate to try '
      'again.';
  static const goalsFix =
      'Some fields need a look. Each one says what is wrong.';
  static const goalsNoGoals = 'Save your goals first.';
  static const goalsNotUsable =
      'These numbers do not give a usable calorie goal. Check them, or use '
      'your own number below.';
  static const goalsLoadFailed =
      'Could not load your goals. Nothing was changed.';
  static const unitPercent = '%';
  static const goalsBadRate =
      'The weekly rate saved with your goals is not one of the rates offered. '
      'Pick one here and tap Save.';
  static const goalsBadActivity =
      'The activity level saved with your goals is not one of the five. Pick '
      'one here and tap Save.';

  // Other nutrients.
  static const otherTitle = 'Other nutrients';
  static const otherIntro =
      'Daily Values unless you change them. Changes are kept when you tap '
      'Save on Goals.';
  static const otherDailyValue = 'Daily Value';
  static const otherYourGoal = 'Your goal';
  static const otherNoGoal = 'No goal';
  static String otherRowSub(String amount, String unit, String source) =>
      '$amount $unit. $source';
  static String otherEditTitle(String name) => 'Goal for $name';
  static const otherField = 'Goal';
  static const otherBad = 'Enter a number above 0.';
  static const otherUseDaily = 'Use the Daily Value';
  static const otherClear = 'Remove my goal';
  static const otherCancel = 'Cancel';
  static const otherDone = 'Done';

  // Used by the food editor and the barcode lines.
  static const notListed = 'not listed';
  static const offCredit = 'Data from Open Food Facts (ODbL)';

  // Workouts (workout.html and home.html). The weekday words are used by the
  // Workouts tab too.
  static String weekdayLong(String localDate) =>
      _weekdaysLong[parseDate(localDate).weekday - 1];

  static String _cap(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  /// "Monday's workout" for the last week, else "the workout from Nov 2".
  static String earlierWorkoutName(String localDate, String today) =>
      localDate.compareTo(addDays(today, -6)) >= 0
      ? "${weekdayLong(localDate)}'s workout"
      : 'the workout from ${monthDay(localDate, today)}';

  static String minutesShort(int minutes) => '$minutes min';
  static String minutesSeconds(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  static String repsCount(int n) => n == 1 ? '1 rep' : '$n reps';
  static const workoutDefaultName = 'Workout';
  static const bodyWeight = 'Body weight';
  static const bodyWeightLower = 'body weight';

  /// 'Bench press, overhead press, 2 more'. [show] names are listed; with one
  /// more than that all are listed, since "1 more" saves nothing.
  static String exercisesInBrief(List<String> names, int show) {
    if (names.isEmpty) return 'No exercises';
    if (names.length <= show + 1) return names.join(', ');
    return '${names.take(show).join(', ')}, ${names.length - show} more';
  }

  // The Workouts tab.
  static const workoutsTitle = 'Workouts';
  static const exercisesButton = 'Exercises';
  static const startAgainTitle = 'Start again';
  static const routinesTitle = 'Routines';
  static const noRoutines = 'No routines yet.';
  static const routineNoExercises = 'No exercises yet';
  static const start = 'Start';
  static const editRoutine = 'Edit';
  static const newRoutine = '+ New routine';
  static const emptyWorkout = 'Empty workout';
  static String startSpoken(String name, String? when) =>
      when == null ? 'Start $name' : 'Start $name, $when';
  static String whenYesterday(String dayShort) => 'Yesterday, $dayShort';
  static String whenLastWeekday(String weekday, String monthDay) =>
      'Last $weekday, $monthDay';
  static String workoutFacts(int exercises, int sets, int? minutes) =>
      '$exercises ${exercises == 1 ? 'exercise' : 'exercises'}, '
      '$sets ${sets == 1 ? 'set' : 'sets'}'
      '${minutes == null ? '' : ', $minutes min'}';
  static const returnToWorkout = 'Return to workout';
  static String returnToEarlier(String name) => 'Return to $name';
  static String workoutRunning(int minutes) => 'Workout running, $minutes min';
  static String earlierStillRunning(String name) =>
      '${_cap(name)} is still running.';
  static const startRefusedToday =
      'A workout is already running today, so nothing new was started. '
      'Return to it, or finish it first.';
  static String finishedEarlier(String name) =>
      '${_cap(name)} was still running, so it was finished first. '
      'Its logged sets are kept.';
  static const startFailed =
      'Could not start the workout. Nothing was changed.';
  static const weeklyTitle = 'This week, sets by muscle';
  static const weeklyUnavailable =
      'The exercise list could not be read, so the weekly totals are not '
      'shown.';
  static String weeklySets(int n) => n == 1 ? '1 set' : '$n sets';
  static String weeklySpoken(String group, int n) => '$group, ${weeklySets(n)}';

  /// The word for a volume group, by the group's enum name.
  static String groupName(String group) => switch (group) {
    'chest' => 'Chest',
    'shoulders' => 'Shoulders',
    'triceps' => 'Triceps',
    'back' => 'Back',
    'biceps' => 'Biceps',
    'quads' => 'Quads',
    'hamstrings' => 'Hamstrings',
    'glutes' => 'Glutes',
    'calves' => 'Calves',
    'abs' => 'Abs',
    _ => group,
  };

  // Home: the workout bar (home.html note 2).
  static const homeReturn = 'Return';

  // The active workout (workout.html frames 2 to 5).
  static String workoutStarted(String time, int minutes) =>
      'Started $time, $minutes min';

  /// For a workout that started on an earlier day: 'Started Wed 5:00 pm'.
  static String workoutStartedOn(String localDate, String today, String time) {
    final day = localDate.compareTo(addDays(today, -6)) >= 0
        ? _weekdays[parseDate(localDate).weekday - 1]
        : monthDay(localDate, today);
    return 'Started $day $time';
  }

  static String removedSetMessage(String exercise, int number) =>
      'Removed set $number of $exercise.';
  static String removedExerciseMessage(String exercise, int sets) =>
      'Removed $exercise, ${weeklySets(sets)}.';
  static const finish = 'Finish';
  static const workoutLoadFailed =
      'Could not read this workout. Go back and try again.';
  static const noExercises = 'No exercises yet.';
  static const addExercise = '+ Add exercise';
  static String exerciseMenuSpoken(String name) => 'Menu for $name';
  static const moveUp = 'Move up';
  static const moveDown = 'Move down';
  static const replaceExercise = 'Replace exercise';
  static const replaceNotAfterLogged =
      'Not once a set is logged. Add the new exercise instead.';
  static const removeExercise = 'Remove exercise';
  static const exerciseDetails = 'Exercise details';
  static const firstTimeNote = 'First time. Add the weight and reps.';
  static String lastTime(String date, List<String> sets) =>
      'Last time ($date): ${sets.join(', ')}';
  static const addSet = '+ Add set';
  static const weightCellEmpty = 'Add weight';
  static const repsCellEmpty = 'Add reps';
  static const doneWord = 'Done';
  static String _weightReps(String weightWords, int reps) =>
      '$weightWords, ${repsCount(reps)}';
  static String checkSpoken(int n, String weightWords, int reps) =>
      'Log set $n: ${_weightReps(weightWords, reps)}';
  static String checkNeedsReps(int n) =>
      'Set $n needs its reps first. Opens the set.';
  static String setDoneSpoken(int n, String weightWords, int reps) =>
      'Set $n done: ${_weightReps(weightWords, reps)}';
  static String setWeightSpoken(int n, String weightWords) =>
      'Set $n weight, $weightWords. Tap to change.';
  static String setRepsSpoken(int n, String? repsWords) =>
      'Set $n reps, ${repsWords ?? 'not set'}. Tap to change.';
  static String upNext(int n, String weightWords, int? reps) =>
      'Up next: set $n, $weightWords'
      '${reps == null ? '' : ' x $reps'}';
  static const changedBadge = 'Changed';
  static String changedFrom(String was) => 'Changed, from $was';
  static const newRecord = 'New record';
  static String newRecordWhat({
    required bool heaviest,
    required String? estimate,
    required String unit,
  }) {
    final est = estimate == null ? null : 'est. 1-rep max $estimate $unit';
    if (heaviest && est != null) return 'heaviest, and $est';
    return heaviest ? 'heaviest' : (est ?? '');
  }

  // Plain words for a change that was refused.
  static const needsRepsFirst =
      'Add the reps first. A set needs its reps before it can be logged.';
  static const loggedSetNeedsReps = 'A logged set needs at least 1 rep.';
  static const workoutSaveFailed = 'Could not save that. Nothing was changed.';
  static const problemAnotherRunning = 'Another workout is already running.';
  static const problemNotRunning =
      'This workout is finished, so it cannot be changed.';
  static const problemNeedsReps =
      'A set needs its reps before it can be logged.';
  static const problemBadNumber = 'That is not a number this can use.';
  static const problemDuplicate = 'That exercise is already in this workout.';
  static const problemLoggedSets =
      'Sets of this exercise are already logged. Add the new exercise instead.';
  static const resumeRefused =
      'Another workout is running, so this one cannot be resumed. Finish '
      'the other one first.';

  // The adjust sheet (frame 4).
  static String setSheetTitle(String name, int n) => '$name, set $n';
  static String setSheetLast(
    String weight,
    String unit,
    bool bodyWeight,
    int reps,
  ) => 'Last time: ${bodyWeight ? bodyWeightLower : '$weight $unit'} x $reps';
  static const setWeightLabel = 'Weight';
  static const setRepsLabel = 'Reps';
  static String setTakeOffWeight(String step, String unit) =>
      'Take $step $unit off the weight';
  static String setAddWeight(String step, String unit) =>
      'Add $step $unit to the weight';
  static const setTakeOffRep = 'Take 1 rep off';
  static const setAddRep = 'Add 1 rep';
  static const setRemove = 'Remove set';
  static const setSheetDone = 'Done';
  static const setWeightBad = 'Enter a weight like 175 or 62.5.';
  static const setRepsBad = 'Enter whole reps, like 8.';

  // The rest timer (frame 3).
  static String restRunning(String left, String total) =>
      'Rest $left of $total';
  static const restDone = 'Rest done';
  static const restHide = 'Hide';
  static const restMinus = '-15 s';
  static const restPlus = '+15 s';
  static const restSkip = 'Skip';
  static const restMinusSpoken = 'Take 15 seconds off the rest';
  static const restPlusSpoken = 'Add 15 seconds to the rest';
  static const restSkipSpoken = 'Skip the rest';

  // The finish summary (frame 6).
  static const finishTitle = 'Workout done';
  static String finishSub(String name, String day) => '$name, $day';
  static const finishLoadFailed =
      'Could not read the summary. Your workout is saved.';
  static const resume = 'Resume';
  static const finishDone = 'Done';
  static const finishTime = 'Time';
  static const finishSets = 'Sets';
  static const finishVolume = 'Volume';
  static const finishRecords = 'New personal records';
  static String recordTitle(
    String name,
    String weight,
    String unit,
    int reps,
  ) => '$name, $weight $unit x $reps';
  static String recordHeaviest(String weight, String unit, String? was) =>
      'Heaviest weight: $weight $unit${was == null ? '' : ' (was $was $unit)'}';
  static String recordEstimate(String value, String unit, String? was) =>
      'Estimated 1-rep max: $value $unit'
      '${was == null ? '' : ' (was $was $unit)'}';
  static const finishCalories = 'Calories';
  static const finishEstimateWord = 'estimate';
  static const finishOwnWord = 'your number';
  static String finishEstimateWas(String kcal) => 'The estimate was $kcal.';
  static String finishBasis(
    String met,
    String weight,
    String unit,
    String? weighed,
    int minutes,
  ) =>
      'MET $met, $weight $unit'
      '${weighed == null ? '' : ' (weighed $weighed)'}, $minutes min';
  static const finishNoEstimate = 'No estimate.';
  static const finishNoEstimateWhy =
      'An estimate needs a weigh-in and at least one logged set. You can '
      'type your own number with Change.';
  static const finishNoGoals = 'Set your goals to add this to your budget.';
  static String finishAdded(String day, int percent) => day == 'today'
      ? "Added to today's budget at $percent%."
      : 'Added to the budget for $day at $percent%.';
  static const plannedTitle = 'Planned sets not logged';
  static const plannedNone = 'None. Every planned set was logged.';
  static const plannedBadge = 'Not logged';
  static String plannedNotLogged(int n) =>
      '$n planned ${n == 1 ? 'set' : 'sets'} not logged, removed';
  static const kcalTitle = 'Calories for this workout';
  static const kcalField = 'Calories';
  static const kcalUnit = 'kcal';
  static const kcalUseEstimate = 'Use the estimate';
  static const kcalNegative = 'Calories cannot be below 0.';
  static const kcalBad = 'Enter a number of calories, like 250.';

  // Task 4.4: the exercise picker, create exercise, the routine editor,
  // exercise detail and the weekly volume screen.
  static const pickerTitle = 'Add exercise';
  static const exerciseListTitle = 'Exercises';
  static const pickerSearch = 'Search exercises';
  static const pickerChips = ['Chest', 'Shoulders', 'Back', 'Legs', 'Arms'];
  static const pickerRecent = 'Recent';
  static const pickerAll = 'All exercises';
  static const pickerResults = 'Results';
  static const pickerLoading = 'Loading the exercise list.';
  static const pickerLoadFailed = 'The exercise list could not be read.';
  static const pickerNone = 'No exercises match.';
  static const pickerAdd = 'Add';
  static const pickerAdded = 'Added';
  static String pickerAddSpoken(String name) => 'Add $name';
  static String pickerAddedSpoken(String name) => '$name, already added';
  static String pickerOpenSpoken(String name, String sub) =>
      sub.isEmpty ? 'Details for $name' : 'Details for $name. $sub';
  static String pickerCreate(String q) => '+ Create "$q" as your own exercise';

  /// 'Chest, triceps, shoulders. Barbell' (muscles first, then equipment).
  static String exerciseSub(
    List<String> primary,
    List<String> secondary,
    List<String> equipment,
  ) {
    final muscles = [...primary, ...secondary];
    final m = muscles.isEmpty
        ? ''
        : '${muscles.first}'
              '${muscles.skip(1).map((x) => ', ${x.toLowerCase()}').join()}';
    final e = equipment.join(', ');
    if (m.isEmpty) return e;
    return e.isEmpty ? m : '$m. $e';
  }

  static const createExerciseTitle = 'New exercise';
  static const createExerciseName = 'Name';
  static const createExercisePrimary = 'Primary muscles';
  static const createExerciseSecondary = 'Secondary muscles';
  static const createExerciseEquipment = 'Equipment (optional)';
  static const createExerciseSave = 'Save';
  static const problemExerciseBlank = 'Enter a name for the exercise.';
  static const problemExerciseSame =
      'An exercise with that name is already in the list.';
  static const createExerciseFailed =
      'Could not save the exercise. Nothing was changed.';

  static const routineNewTitle = 'New routine';
  static const routineNameLabel = 'Name';
  static const routineExercises = 'Exercises';
  static const routineNote =
      'Weights and reps are not set here. Each workout takes them from the '
      'last time you did each exercise.';
  static const routineLoadFailed =
      'Could not read this routine. Go back and try again.';
  static const problemDuplicateRoutine =
      'That exercise is already in this routine.';
  static const routineSave = 'Save';
  static const routineMenu = 'More options';
  static const routineDelete = 'Delete routine';
  static String routineSets(int n) => n == 1 ? '1 set' : '$n sets';

  /// '3 sets, rest 1:30', or '3 sets, no rest' when the rest is 0.
  static String routineFacts(int sets, int restSeconds) =>
      '${routineSets(sets)}, '
      '${restSeconds == 0 ? 'no rest' : 'rest ${restClock(restSeconds)}'}';
  static const routineMenuSets = 'Number of sets';
  static const routineMenuRest = 'Rest time';
  static String routineDragSpoken(String name) => 'Drag to move $name';
  static const routineBlankName = 'Give the routine a name.';
  static const routineSaveFailed =
      'Could not save the routine. Nothing was changed.';
  static const routineLeaveWarn =
      'Your changes are not saved. Tap Save, or go back again to leave '
      'without them.';
  static String routineSaved(String name) => 'Routine "$name" saved.';
  static String routineDeleted(String name) => 'Routine "$name" deleted.';
  static const routineUndoFailed = 'Could not bring the routine back.';
  static String setsSheetTitle(String name) => 'Sets for $name';
  static String restSheetTitle(String name) => 'Rest for $name';
  static const setsFewer = 'One fewer set';
  static const setsMore = 'One more set';
  static const restShorter = 'Take 15 seconds off the rest';
  static const restLonger = 'Add 15 seconds to the rest';
  static const restNone = 'No rest';

  /// '1:30' for 90 seconds.
  static String restClock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  static const detailRecords = 'Records';
  static const detailHeaviest = 'Heaviest';
  static const detailEstimate = 'Est. 1-rep max';
  static String detailHeaviestSmall(int reps, String date) => 'x $reps, $date';
  static String detailFrom(String set, String date) => 'from $set, $date';
  static const detailBySession = 'Est. 1-rep max by session';
  static String detailBest(String set) => 'best $set';
  static const detailHistory = 'History';
  static const detailAbout = 'About this exercise';
  static const detailNoSets = 'Nothing logged for this exercise yet.';
  static const detailNoRecords = 'No records yet.';
  static const detailLoadFailed = 'Could not read this exercise.';
  static const detailNotListed = 'This exercise is no longer in the list.';
  static String detailLicenseUrl(String url) => 'License: $url';
  static String detailSourceUrl(String url) => 'Source: $url';
  static String detailCredit(String authors, String? license) =>
      license == null ? 'Text by $authors.' : 'Text by $authors, $license.';

  /// 'Chest (primary). Triceps, shoulders (secondary). Barbell.'
  static String detailMuscles(
    List<String> primary,
    List<String> secondary,
    List<String> equipment,
  ) {
    String list(List<String> l) =>
        '${l.first}${l.skip(1).map((x) => ', ${x.toLowerCase()}').join()}';
    return [
      if (primary.isNotEmpty) '${list(primary)} (primary).',
      if (secondary.isNotEmpty) '${list(secondary)} (secondary).',
      if (equipment.isNotEmpty) '${equipment.join(', ')}.',
    ].join(' ');
  }

  static const weeklyScreenTitle = 'Sets by muscle';
  static const weeklyNote =
      'Completed sets, primary muscles only, Monday to Sunday.';
  static const weeklyThisWeek = 'This week';
  static const weeklySoFar = 'so far';
  static String weeklyRowSpoken(
    String group,
    int now,
    String a,
    int an,
    String b,
    int bn,
  ) =>
      '$group: this week so far ${weeklySets(now)}, week of $a '
      '${weeklySets(an)}, week of $b ${weeklySets(bn)}';

  static const moreExercises = 'Exercises';
  static const moreExercisesSub = 'The exercise list and your own exercises';

  // The alert when a rest ends (task 4.5).
  static const restAlertChannel = 'Rest timer';
  static const restAlertOff = 'Alert me when rest ends';
  static const restAlertRefused =
      'Notifications are turned off for Daybook. To get the alert, turn them '
      'on in your phone settings, under Notifications.';

  // The cardio screen and its rows (task 5.3).
  static const cardioTitle = 'Cardio';
  static const cardioOther = 'Other...';
  static const cardioOtherSpoken = 'Other activity, search the list';
  static String cardioChipSpoken(String name, bool picked) =>
      picked ? '$name, picked' : name;
  static const cardioPickPrompt =
      'Pick an activity, or tap Other... to search.';

  /// The words for a stored activity name. The three groups are stored under
  /// the Compendium's heading; 'Bicycling' is worded 'Cycling'.
  static String cardioName(String stored) =>
      stored == 'Bicycling' ? 'Cycling' : stored;

  static String cardioMatched(String description, String code, String met) =>
      'Matched $description, code $code, MET $met.';
  static String cardioPaceIn(String pace) =>
      'Your pace, $pace, is in this band.';
  static String cardioPaceNearest(String pace) =>
      'Nearest to your pace, $pace.';

  /// '6.2 mph', with '(10 km/h)' after it for a user of kilometers.
  static String cardioPace(double mph, UnitSystem units) {
    final base = '${_trimmed(mph, 1)} mph';
    if (units == UnitSystem.imperial) return base;
    return '$base (${_trimmed(mph * metersPerMile / 1000, 1)} km/h)';
  }

  static const cardioUsedLastTime = 'Used last time.';
  static const cardioGeneralEntry =
      'General entry. Add a distance to match your pace.';
  static const cardioChosenEntry = 'You chose this entry.';
  static const cardioNoEntry = 'No Compendium entry is kept for this session.';
  static String cardioKeptMet(String met) => 'MET $met, kept as it was saved.';
  static const cardioChangeEntrySpoken = 'Change the entry';
  static const cardioChangeTimeSpoken = 'Change the date and time';
  static String cardioEntriesTitle(String name) => 'Other entries for $name';
  static const cardioInUse = 'In use';
  static String cardioEntryRow(String description, String met) =>
      '$description, MET $met';

  static const cardioDuration = 'Duration';
  static const cardioMinUnit = 'min';
  static const cardioDistance = 'Distance (optional)';
  static String distanceUnit(UnitSystem units) =>
      units == UnitSystem.imperial ? 'mi' : 'km';
  static const cardioHeartRate = 'Avg heart rate (optional)';
  static const cardioBpm = 'bpm';
  static const cardioCalories = 'Calories (own number)';
  static const cardioKcalUnit = 'kcal';

  static String cardioBarEstimate(String kcal) => '$kcal kcal estimate';
  static String cardioBarYours(String kcal) => '$kcal kcal your number';
  static String cardioBarSpoken(String kcal, bool yours) =>
      '$kcal kilocalories, ${yours ? 'your number' : 'estimate'}';
  static const cardioBarNeedsDuration = 'Estimate: needs a duration';
  static const cardioNeedsWeighIn =
      'An estimate needs a weigh-in. Add your weight, or type your own number.';
  static const cardioNoEstimate =
      'No estimate for this session. Type your own number.';
  static String cardioEstimateFrom(
    String met,
    String weight,
    String unit,
    int minutes,
  ) => 'MET $met, $weight $unit, $minutes min';
  static String cardioEstimateWas(String kcal) => 'Estimate was $kcal.';
  static const cardioUseEstimate = 'Use estimate';

  static const cardioDurationBad = 'Enter a duration above 0.';
  static const cardioDistanceBad = 'Enter a number, like 3.1.';
  static const cardioHeartBad =
      'Enter a heart rate above 0, or leave it empty.';
  static const cardioKcalBad = 'Enter a number, like 360, or leave it empty.';
  static const cardioNeedActivity = 'Pick an activity first.';
  static const cardioFailed =
      'Could not save. What you typed is still here. Tap Save to try again.';
  static const cardioGone = 'This session was deleted, or is no longer there.';
  static const cardioDeleteFailed =
      'Could not delete. The session is still logged.';
  static const cardioLoadFailed =
      'Could not load the activity list. Go back and try again.';
  static const cardioMenu = 'Session options';

  static const cardioSearchTitle = 'Other activity';
  static const cardioSearchHint = 'Search activities';
  static const cardioSearchPrompt =
      'Type part of an activity name, like rowing or yoga.';
  static const cardioSearchNone = 'No activity matches that.';
  static String cardioSearchMore(int shown) =>
      'Showing the first $shown. Type more to narrow the list.';

  // Home: the Exercise section and its messages.
  static const homeExercise = 'Exercise';
  static const exerciseEmpty = 'Nothing yet.';
  static String cardioDetail(int minutes, String? distance, String time) =>
      '$minutes min, ${distance == null ? '' : '$distance, '}$time';
  static String cardioDistanceShown(double meters, UnitSystem units) {
    final v = units == UnitSystem.imperial
        ? metersToMiles(meters)
        : metersToKm(meters);
    return '${_trimmed(v, 2)} ${distanceUnit(units)}';
  }

  /// The distance as typed in the field: no unit word.
  static String cardioDistanceField(double meters, UnitSystem units) =>
      _trimmed(
        units == UnitSystem.imperial
            ? metersToMiles(meters)
            : metersToKm(meters),
        2,
      );
  static String? cardioSourceMark(String source) => switch (source) {
    'health_connect' => 'From Health Connect',
    'apple_health' => 'From Apple Health',
    _ => null,
  };
  static String cardioSaved(String name, int? kcal, [String? day]) =>
      '$name saved${day == null ? '' : ' for $day'}'
      '${kcal == null ? '' : ', ${count(kcal)} kcal'}';
  static String cardioChanged(String name, int? kcal, [String? day]) =>
      '$name changed${day == null ? '' : ' for $day'}'
      '${kcal == null ? '' : ', ${count(kcal)} kcal'}';
  static String cardioDeleted(String name, int? kcal, [String? day]) =>
      '$name deleted${day == null ? '' : ' for $day'}'
      '${kcal == null ? '' : ', ${count(kcal)} kcal'}';
  static const cardioUndoFailed = 'Could not undo. The session is still saved.';
  static const cardioUndoDeleteFailed =
      'Could not undo. The session is still deleted.';

  // The Workouts tab.
  static const logCardio = 'Log cardio';

  // The Summary tab (summary.html).
  static const summaryDay = 'Day';
  static const summaryWeek = 'Week';
  static const summaryPrevDay = 'Previous day';
  static const summaryNextDay = 'Next day';
  static const summaryPrevWeek = 'Previous week';
  static const summaryNextWeek = 'Next week';
  static const summaryEaten = 'kcal eaten';
  static const summaryNutrients = 'Nutrients, tap one for its top foods';
  static const summaryNothingDay = 'Nothing logged on this day.';
  static const summaryNothingWeek = 'Nothing logged this week.';
  static const summaryFailed =
      'Could not load the summary. It will try again when something changes.';
  static const summaryNoGoal = 'no goal';
  static const summaryOver = 'Over';
  static const summaryHomeHint = 'Opens the summary';

  /// 'Mon, Nov 2 to Sun, Nov 8'.
  static String summaryWeekRange(String monday, String sunday, String today) =>
      '${dayShort(monday, today)} to ${dayShort(sunday, today)}';

  /// 'Budget 2,521 = goal 2,138 + exercise 383. 1,255 left.' Every number is
  /// one of the day budget's shown numbers, so it adds up.
  static String summaryBudgetLine(
    int budget,
    int goal,
    int exercise,
    int left,
  ) =>
      'Budget ${count(budget)} = goal ${count(goal)} '
      '+ exercise ${count(exercise)}. '
      '${count(left.abs())} ${left < 0 ? 'over' : 'left'}.';
  static String summaryBudgetSpoken(
    int eaten,
    int budget,
    int goal,
    int exercise,
    int left,
  ) =>
      '${count(eaten)} kcal eaten. Budget ${count(budget)}: '
      'goal ${count(goal)} plus exercise ${count(exercise)}. '
      '${count(left.abs())} ${left < 0 ? 'over' : 'left'}.';
  static String summaryEatenSpoken(int eaten) => '${count(eaten)} kcal eaten.';

  /// A nutrient amount without its unit. Grams are whole numbers; milligrams
  /// and micrograms keep one decimal below 10 ("7.5 mg") and are whole from 10.
  /// For showing only.
  static String nutrientNumber(double v, String unit) {
    if (unit != 'g' && v < 10) {
      final tenths = roundForDisplay(v * 10);
      return tenths % 10 == 0
          ? '${tenths ~/ 10}'
          : '${tenths ~/ 10}.${tenths % 10}';
    }
    return count(roundForDisplay(v));
  }

  static String nutrientAmount(double v, String unit) =>
      '${nutrientNumber(v, unit)} ${nutrientUnit(unit)}';
  static String nutrientAmountSpoken(double v, String unit) =>
      '${nutrientNumber(v, unit)} ${unitSpoken(unit)}';

  /// A goal of nutrient [id] without its unit, the one place the Summary
  /// decides how a goal is written. Protein, carbs and fat goals are whole
  /// grams as Home's meters show them (a goal set as 30% of 2,138 kcal is
  /// 160.35 g and reads "160"). A week's goal ([mean]) is the mean of the days'
  /// goals, a fraction nobody typed, and is written like an amount ("2,071").
  /// Every other goal is a Daily Value or one typed on Other nutrients, and
  /// keeps its own decimals ("28.5", "1.25"), to two places.
  static String goalNumber(
    int id,
    String unit,
    double v, {
    bool mean = false,
  }) {
    final macro =
        id == Nutrients.protein || id == Nutrients.carbs || id == Nutrients.fat;
    if (mean || macro) {
      return nutrientNumber(v, unit);
    }
    return v == v.roundToDouble() ? count(v.round()) : _trimmed(v, 2);
  }

  static String goalAmount(
    int id,
    String unit,
    double v, {
    bool mean = false,
  }) => '${goalNumber(id, unit, v, mean: mean)} ${nutrientUnit(unit)}';
  static String goalAmountSpoken(
    int id,
    String unit,
    double v, {
    bool mean = false,
  }) => '${goalNumber(id, unit, v, mean: mean)} ${unitSpoken(unit)}';
  static String unitSpoken(String unit) => switch (unit) {
    'kcal' => 'kilocalories',
    'g' => 'grams',
    'mg' => 'milligrams',
    'µg' => 'micrograms',
    _ => unit,
  };

  /// '58% of 150', or 'goal 0 g' for a goal of 0 (no percent), or 'no goal'.
  /// [goal] is the number, [goalWithUnit] the number and its unit.
  static String summaryAgainstGoal(
    int? percent,
    String? goal,
    String? goalWithUnit,
  ) => goal == null
      ? summaryNoGoal
      : percent == null
      ? 'goal $goalWithUnit'
      : '$percent% of $goal';

  /// The spoken form says the unit of the goal in both cases.
  static String summaryAgainstGoalSpoken(int? percent, String? goalSpoken) =>
      goalSpoken == null
      ? summaryNoGoal
      : percent == null
      ? 'goal $goalSpoken'
      : '$percent percent of $goalSpoken';

  /// '62%': a food's share of a nutrient.
  static String summaryShare(int share) => '$share%';

  /// 'Protein, 86 grams, 58 percent of 150' and its over and not listed forms.
  static String summaryRowSpoken({
    required String name,
    required String? amount,
    required bool over,
    required String against,
  }) =>
      '$name, ${over ? 'over, ' : ''}${amount ?? notListed}, $against';

  // The nutrient screens.
  static const summaryNotListedDay =
      "None of this day's foods has a value for it, so there is no total.";
  static String summaryNotListedNote(bool today) =>
      '"not listed": none of ${today ? "today's" : "this day's"} foods has a '
      'value for it in the data, so no total is shown rather than a wrong 0.';
  static const summaryNotListedWeek =
      "None of this week's foods has a value for it, so there is no total.";
  static const summaryDailyAverage = 'Daily average';
  static const summaryDailyAverageTap =
      "Daily average, tap one for the week's top foods";
  static String summaryTopFoodsDay(String day, String today) => day == today
      ? 'Top foods today'
      : 'Top foods on ${dayShort(day, today)}';
  static const summaryTopFoodsWeek = 'Top foods for the week';
  static const summaryFoodsNone = 'No foods to list.';

  /// 'Goal 150 g. 58% of the goal.'
  static String summaryGoalSentence(
    String? goal,
    int? percent, {
    required bool over,
  }) {
    if (goal == null) return 'No goal.';
    if (percent == null) return 'Goal $goal.';
    return 'Goal $goal. $percent% of the goal${over ? ', over' : ''}.';
  }

  /// '200 g, lunch': the amount as logged and the meal's name.
  static String summaryFoodWhat(double q, String unit, String slot) =>
      '${quantityText(q)}${unit.isEmpty ? '' : ' $unit'}, ${_slotInSentence(slot)}';

  /// 'Lunch' reads 'lunch'; 'BBQ' and 'Late Snack' stay as they are.
  static String _slotInSentence(String slot) =>
      slot.isEmpty || slot.substring(1) != slot.substring(1).toLowerCase()
      ? slot
      : slot[0].toLowerCase() + slot.substring(1);
  static String summaryFoodSpoken(
    String name,
    String amount,
    String what,
    int share,
  ) => '$name, $amount, $what, $share percent. Opens the meal.';
  static String summaryWeekFoodSpoken(String name, String amount, int share) =>
      '$name, $amount, $share percent';

  // The week chart.
  static String weekdayShort(String localDate) =>
      _weekdays[parseDate(localDate).weekday - 1];
  static const summaryChartKey =
      "Bars are kcal eaten. The line is that day's budget (goal + exercise). "
      'Hatched means over.';
  static const summaryOverWord = 'over';
  static const summaryAverageHeadline = 'kcal a day, average';
  static String summaryWeekSentence(int eaten, int budget, int under) =>
      'Eaten ${count(eaten)} of a ${count(budget)} budget this week: '
      '${count(under.abs())} ${under < 0 ? 'over' : 'under'}.';
  static String summaryDaySpoken(
    String weekday,
    int eaten,
    int? budget,
    bool over,
  ) =>
      budget == null
      ? '$weekday: ${count(eaten)} kcal'
      : '$weekday: ${count(eaten)} of ${count(budget)} kcal${over ? ', over' : ''}';
  static String summaryDayEmptySpoken(String weekday, {required bool future}) =>
      '$weekday: ${future ? 'not yet' : 'nothing logged'}';
  static const cardioPreviewFailed = 'Could not work out the estimate.';

  // Health sync privacy text (task 7.1). Shown by the Settings row, and the same
  // sentences are in the native screen that Health Connect opens.
  static const healthPrivacyTitle = 'Your health data';
  static const healthPrivacyText =
      'Health sync is off until you turn it on in Settings. When it is on, '
      '$appName reads your weigh-ins and workouts from Health Connect and keeps '
      'them on this phone, in the $appName database.\n\n'
      '$appName only reads. It never writes anything to Health Connect.\n\n'
      'On Android, Health Connect lists Steps as well, because workouts cannot '
      'be read without it. $appName does not keep step counts.\n\n'
      'Nothing is sent anywhere else. $appName has no accounts, no ads and no '
      'tracking.\n\n'
      'You can turn sync off in Settings at any time. Entries already read stay '
      'in $appName until you delete them. You can also take away $appName '
      'access in Health Connect.';

  // The same screen on iPhone: Apple Health, no Steps paragraph, no other
  // platform named. (The native Android copy compares against the text above.)
  static const healthPrivacyTextApple =
      'Health sync is off until you turn it on in Settings. When it is on, '
      '$appName reads your weigh-ins and workouts from Apple Health and keeps '
      'them on this phone, in the $appName database.\n\n'
      '$appName only reads. It never writes anything to Apple Health.\n\n'
      'Nothing is sent anywhere else. $appName has no accounts, no ads and no '
      'tracking.\n\n'
      'You can turn sync off in Settings at any time. Entries already read stay '
      'in $appName until you delete them. You can also take away $appName '
      'access in the Health app.';

  // Settings (tasks 7.2 and 8.2).
  static const moreSettings = 'Settings';
  static String moreSettingsSub(String healthName) =>
      'Units, meal slots, backup, $healthName';
  static const settingsTitle = 'Settings';
  static const settingsUnits = 'Units';
  static const settingsUnitsImperial = 'lb and in';
  static const settingsUnitsMetric = 'kg and cm';
  static const settingsUnitsNote =
      'Changes only how numbers are shown. Nothing stored is converted.';
  static const settingsFood = 'Food';
  static const settingsMealSlots = 'Meal slots';
  static const settingsMealSlotsSub = 'Names, order and default times';
  static const settingsBackup = 'Backup';
  static const settingsExport = 'Export all data';
  static const settingsExportSub =
      'One .zip file with JSON and CSV. You choose where it goes.';
  static const settingsExportButton = 'Export';
  static const settingsImport = 'Import a backup';
  static const settingsImportSub = 'Replaces everything in $appName with the file';
  static const settingsImportButton = 'Import';

  // Export.
  static const exportPreparing = 'Preparing the backup...';
  static const exportSavedPlain = 'Saved.';
  static String exportSavedAs(String name) => 'Saved as $name.';
  static const exportBuildFailed =
      'The backup could not be made. Nothing in $appName was changed. Try '
      'again.';
  static const exportSaveFailed =
      'The backup was not saved. Nothing in $appName was changed. Try again, '
      'or pick a different place.';

  // Import.
  static const importReading = 'Reading the backup...';
  static const importReplacing = 'Replacing your data...';
  static const importCompareFailed =
      'The backup could not be compared with what is in $appName. Nothing '
      'was changed.';
  static const importDonePlain = 'Imported.';
  static const importPickFailed =
      'The file could not be opened. Nothing was changed.';
  static const importTooBig =
      'That file is over 256 MB, which is too large to be a $appName backup. '
      'Nothing was changed.';
  static const importConfirmTitle = 'Replace all data with this backup?';
  static const importExportFirst = 'Export first';
  static const importReplace = 'Replace all data';
  static String importFacts(String name, String? made, String counts) =>
      made == null ? '$name: $counts.' : '$name, made $made: $counts.';
  static String importWillReplace(String counts) =>
      'Everything now in $appName is replaced: $counts.';
  static const importKeepCopy = 'To keep a copy, export first.';
  static String importDone(String counts) =>
      'Imported: $counts. The rest alert and health sync settings of this '
      'phone were not changed.';
  static String importProblem(String reason) => switch (reason) {
    'notExport' =>
      'This is not a $appName backup. Pick the .zip file that Export made. '
          'Nothing was changed.',
    'damaged' => 'This backup is damaged and cannot be read. Nothing was changed.',
    'unsupportedFormat' =>
      'This backup is in a format this version of $appName cannot read. '
          'Nothing was changed.',
    'newerVersion' =>
      'This backup was made by a newer version of $appName. Update the app '
          'and try again. Nothing was changed.',
    'incomplete' =>
      'This backup is missing parts and cannot be used. Nothing was changed.',
    'unknownData' =>
      'This backup holds data this version of $appName does not know. '
          'Update the app and try again. Nothing was changed.',
    'badValues' =>
      'This backup holds values $appName cannot use. Nothing was changed.',
    'brokenLinks' =>
      'Some records in this backup point to records that are not in it. '
          'Nothing was changed.',
    'tooLarge' =>
      'This file is too large to be a $appName backup (the limit is 256 MB). '
          'Pick a different file. Nothing was changed.',
    _ => 'The backup could not be imported. Nothing was changed.',
  };

  /// 'Nov 1, 2026', always with the year.
  static String dateWithYear(String localDate) {
    final d = parseDate(localDate);
    return '${_months[d.month - 1]} ${d.day}, ${d.year}';
  }

  static String countMeals(int n) => n == 1 ? '1 meal' : '${_n(n)} meals';
  static String countWeighIns(int n) =>
      n == 1 ? '1 weigh-in' : '${_n(n)} weigh-ins';
  static String countWorkouts(int n) =>
      n == 1 ? '1 workout' : '${_n(n)} workouts';
  static String countCardio(int n) =>
      n == 1 ? '1 cardio session' : '${_n(n)} cardio sessions';
  static String _n(int n) => count(n);

  // Meal slots.
  static const mealSlotsTitle = 'Meal slots';
  static const mealSlotsHeading = 'Slots, in order';
  static String mealSlotUsed(int n) =>
      n == 1 ? 'Used 1 time' : 'Used ${_n(n)} times';
  static const mealSlotRename = 'Rename';
  static const mealSlotRemove = 'Remove';
  static const mealSlotAdd = '+ Add slot';
  static const mealSlotAddTitle = 'New slot';
  static const mealSlotRenameTitle = 'Rename slot';
  static const mealSlotNameLabel = 'Name';
  static String mealSlotDragSpoken(String name) => 'Reorder $name';
  static String mealSlotMenuSpoken(String name) => 'Options for $name';
  static String mealSlotRenamed(String name) => 'Renamed to $name.';
  static String mealSlotAdded(String name) => 'Added $name.';
  static String mealSlotRemoved(String name) =>
      'Removed $name. Meals already logged in it are kept.';
  static String mealSlotMoved(String name, int position) =>
      'Moved $name to number $position.';
  static const mealRulesHeading = 'Default meal by time of day';
  static String mealRuleLine(int minute, String slot) =>
      'From ${timeOfDay(minute)}, $slot';
  static const mealRuleAdd = '+ Add a time';
  static const mealRuleRemove = 'Remove';
  static const mealRuleChangeTitle = 'Change time';
  static const mealRuleAddTitle = 'Add a time';
  static const mealRuleTime = 'From';
  static const mealRuleSlot = 'Slot';
  static const mealRulePickTime = 'Pick a time';
  static String mealRuleChangeSpoken(String line) => 'Change: $line';
  static String mealRuleRemoveSpoken(String line) => 'Remove: $line';
  static String mealRuleSaved(String line) => 'Saved: $line.';
  static String mealRuleRemoved(String line) => 'Removed: $line.';
  static const mealSlotsLoadFailed = 'Could not read the meal slots.';
  static String mealSlotProblem(String problem) => switch (problem) {
    'blankName' => 'Type a name for the slot.',
    'nameTaken' => 'Another slot already has that name.',
    'noSuchSlot' => 'That slot is no longer there.',
    'lastSlot' =>
      'This is the only slot left. $appName needs at least one, so it cannot '
          'be removed.',
    'badMinute' => 'Pick a time of day.',
    'minuteTaken' => 'Another default already starts at that time.',
    'noSuchRule' => 'That time is no longer there.',
    'firstRule' =>
      'The 12:00 am time cannot be moved or removed. You can change its slot.',
    _ => 'That change could not be saved.',
  };

  // Health section of Settings.
  static String healthName(bool ios) => ios ? 'Apple Health' : 'Health Connect';
  static String healthTitle(String name) => 'Sync with $name';
  static String healthOffText(String name) =>
      'Off. When on, $appName reads weigh-ins and workouts from $name. '
      'Nothing is sent anywhere else.';
  static String healthOnText(String name) =>
      'On. $appName reads weigh-ins and workouts from $name. '
      'Nothing is sent anywhere else.';
  static const healthReadWeights = 'Read weigh-ins';
  static const healthReadWorkouts = 'Read workouts';
  static const healthNotReadYet = 'Not read yet';
  static String healthLastRead(String when) => 'Last read $when';
  static const healthPrivacyRow = 'How $appName uses health data';
  static const healthIosManaged =
      'Access is managed in the Health app. Open it, then Sharing, then Apps.';
  static const healthBusy =
      'A read is already running. Try again in a moment.';
  static String healthDenied(bool ios) => ios
      ? 'Access was not given. Sync is still off. You can give access in the '
            'Health app.'
      : 'Access was not given. Sync is still off. You can give it in Health '
            'Connect, under App permissions.';
  static String healthUnavailable(bool ios) => ios
      ? 'Apple Health is not available on this device. Sync is still off.'
      : 'Health Connect is not available on this phone, or needs an update. '
            'Sync is still off. On Android 9 to 13 you can get it from the '
            'Play Store.';
  static const healthStillOff = 'Sync is still off. Try again.';
  static const healthFailed =
      'Could not read from the health store just now. $appName will try again '
      'later.';
  static String healthOnDone(int weights, int workouts) =>
      'Sync is on. Added ${countWeighIns(weights)} and '
      '${countWorkouts(workouts)}.';
  static String healthTypeDone(String type, int added) =>
      '$type is on. Added $added.';
  static String healthTypeOff(String type) => '$type is off.';
  static String healthTypeProblem(String type, bool denied, bool ios) => denied
      ? '$type: access was not given.${ios ? '' : ' You can give it in Health Connect.'}'
      : '$type: could not be read. $appName will try again later.';
  static const healthOffDone = 'Sync is off. Entries already read stay.';

  // About and License (task 8.3). The credit texts and the author line are
  // not here: they must match docs/data-sources.md and NOTICE exactly, so they
  // live beside the tests that pin them (about_screen.dart).
  static const moreAbout = 'About';
  static const moreAboutSub = 'Version, license, credits, feedback';
  static const aboutTitle = 'About';
  static String aboutVersion(String version) => 'Version $version';
  static const aboutFeedback = 'Send feedback';
  static String aboutFeedbackSub(String email) =>
      'Opens your email app, to $email';
  static String aboutFeedbackSubject(String name, String version) =>
      '$name $version feedback';
  static const aboutOpensEmail = 'Opens your email app';
  static const aboutSource = 'Source code';
  static const aboutOpensBrowser = 'Opens the browser';
  static const aboutLicense = 'License';
  static const aboutLicenseSub = 'GNU GPL v3 with additional terms';
  static const aboutOpensLicense = 'Opens the license page';
  static const aboutNoData = '$appName collects no data.';
  static const aboutNoDataMore =
      '$appName sends nothing to us or anyone else. If your phone\'s own '
      'backup is on, it includes $appName\'s data like any other app.';
  static const aboutCredits = 'Data and credits';
  static const aboutFood = 'Food data';
  static const aboutBarcode = 'Barcode data';
  static const aboutExercise = 'Exercise data';
  static const aboutCalories = 'Calories burned';
  static const aboutCoffee = 'Buy Me a Coffee';
  static const aboutCoffeeSub =
      'Appreciated but never expected. buymeacoffee.com/playinc';
  static const linkFailedMail =
      'No email app could be opened. You can write to this address instead:';
  static const linkFailedWeb =
      'No browser could be opened. You can copy this address instead:';
  static const linkOk = 'OK';
  static const licenseTitle = 'License';
  static const licenseGpl = 'GNU General Public License v3';
  static const licensePackages = 'Third-party packages';
  static const licenseBuiltIn = 'Libraries built into the app';
  static const licenseBuiltInNote =
      'Android and iPhone: zxing-cpp, zint, libzueci and the MIT parts. '
      'Android only: CameraX, AndroidX, Gson, Kotlin, Protocol Buffers, '
      'desugar_jdk_libs, Guava and the rest.';
  static const licenseTexts = 'License texts for the libraries above';
  static const licenseLoading = 'Loading the licenses';
  static const licenseFailed = 'The licenses could not be read.';
  static String licenseOf(String name) => 'License: $name';
}
