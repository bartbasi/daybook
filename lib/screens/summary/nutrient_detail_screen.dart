// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../app_scope.dart';
import '../../data/food_data.dart';
import '../../data/nutrients.dart';
import '../../data/summary_data.dart';
import '../../strings.dart';
import '../../util/dates.dart';
import '../food/confirm_bar.dart';
import '../food/food_entry_screen.dart';
import '../food/notice_state.dart';
import 'nutrient_row.dart';

/// Which foods gave the most of one nutrient (summary.html frame 2), for a day
/// or for a week. A day's foods are tapped to open their meal in Food entry;
/// a week's foods are one row per food with no meal, so they are not tapped.
///
/// The header comes from the same line the Summary row used, not from the sum
/// of the rows (the rows are rounded, the total is not).
class NutrientDetailScreen extends StatefulWidget {
  /// The foods of [day] for nutrient [id].
  const NutrientDetailScreen.day({
    super.key,
    required this.id,
    required this.day,
    required this.today,
  }) : week = null;

  /// The foods of the week with Monday [day], for the row [week] of the
  /// Summary. The week's header is not live: nothing on this screen changes
  /// the week, and watching the whole week again would repeat about 110 reads
  /// for every change.
  const NutrientDetailScreen.week({
    super.key,
    required this.id,
    required this.day,
    required this.today,
    required WeekNutrient this.week,
  });

  final int id;

  /// The day, or the Monday of the week.
  final String day;
  final String today;
  final WeekNutrient? week;

  @override
  State<NutrientDetailScreen> createState() => _NutrientDetailScreenState();
}

class _NutrientDetailScreenState extends State<NutrientDetailScreen>
    with NoticeState<NutrientDetailScreen>, WidgetsBindingObserver {
  Stream<DaySummary>? _daySummary;
  Stream<TopFoods<TopFood>>? _dayFoods;
  Stream<TopFoods<WeekTopFood>>? _weekFoods;
  var _opening = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Left open across midnight, "today" is read again from the clock.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_daySummary != null || _weekFoods != null) return;
    final db = AppScope.of(context).db;
    if (widget.week == null) {
      _daySummary = db.watchDaySummary(widget.day);
      _dayFoods = db.watchTopFoods(widget.day, widget.id);
    } else {
      _weekFoods = db.watchWeekTopFoods(widget.day, widget.id);
    }
  }

  /// Today by the clock now, not the day this screen was opened on.
  String get _today => AppScope.of(context).clock().localDate;

  /// Opens a logged meal, or the screen again from a [draft], and shows what
  /// happened on this screen, as Home does.
  Future<void> _openFood({int? mealId, FoodDraft? draft}) async {
    // A fast double tap opens one screen. After this screen is gone, the Undo
    // of "not saved" it handed to the Summary tab has nothing to open from.
    if (_opening || !mounted) return;
    _opening = true;
    final FoodEntryResult? result;
    try {
      final db = AppScope.of(context).db;
      final meal = mealId == null ? null : await db.loadMeal(mealId);
      if ((mealId != null && meal == null) || !mounted) return;
      result = await Navigator.of(context, rootNavigator: true)
          .push<FoodEntryResult>(
            MaterialPageRoute(
              builder: (_) => FoodEntryScreen(
                date: widget.day,
                editing: meal,
                draft: draft,
              ),
            ),
          );
    } finally {
      _opening = false;
    }
    if (!mounted || result == null) return;
    showFoodResult(result, (draft) => unawaited(_openFood(draft: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final week = widget.week != null;
    final range = week
        ? S.summaryWeekRange(widget.day, addDays(widget.day, 6), _today)
        : S.dayShort(widget.day, _today);
    // Going back with a message still showing hands it to the Summary tab, so
    // the Undo is not lost with this screen.
    return PopScope<Notice>(
      canPop: notice == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(notice?.handedBack());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(S.nutrientName(widget.id)),
              Text(range, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: ContentWidth(child: _content())),
              if (notice != null)
                ConfirmBar(
                  message: notice!.message(),
                  onUndo: notice!.undo == null ? null : undoNotice,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content() {
    final week = widget.week != null;
    return week
        ? StreamBuilder<TopFoods<WeekTopFood>>(
            stream: _weekFoods,
            builder: (context, foods) => _body(
              context,
              failed: foods.hasError,
              loaded: foods.hasData,
              total: widget.week!.average,
              goal: widget.week!.goal,
              percent: widget.week!.percent,
              over: widget.week!.over,
              rows: [
                for (final f in foods.data?.foods ?? <WeekTopFood>[])
                  _FoodRow(
                    name: f.foodName,
                    amount: f.amount,
                    unit: Nutrients.byId(widget.id)!.unit,
                    share: f.share,
                    what: null,
                    onTap: null,
                  ),
              ],
            ),
          )
        : StreamBuilder<DaySummary>(
            stream: _daySummary,
            builder: (context, summary) => StreamBuilder<TopFoods<TopFood>>(
              stream: _dayFoods,
              builder: (context, foods) {
                final line = summary.data?.nutrients
                    .where((n) => n.id == widget.id)
                    .firstOrNull;
                return _body(
                  context,
                  failed: summary.hasError || foods.hasError,
                  // Both reads, and the header's line is of this day.
                  loaded:
                      line != null &&
                      summary.data!.localDate == widget.day &&
                      foods.hasData,
                  total: line?.total,
                  goal: line?.goal,
                  percent: line?.percent,
                  over: line?.over ?? false,
                  rows: [
                    for (final f in foods.data?.foods ?? <TopFood>[])
                      _FoodRow(
                        name: f.foodName,
                        amount: f.amount,
                        unit: Nutrients.byId(widget.id)!.unit,
                        share: f.share,
                        what: S.summaryFoodWhat(
                          f.quantity,
                          f.unitLabel,
                          f.slotName,
                        ),
                        onTap: () => _openFood(mealId: f.mealId),
                      ),
                  ],
                );
              },
            ),
          );
  }

  Widget _body(
    BuildContext context, {
    required bool failed,
    required bool loaded,
    required double? total,
    required double? goal,
    required int? percent,
    required bool over,
    required List<_FoodRow> rows,
  }) {
    if (failed) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(S.summaryFailed),
      );
    }
    // Nothing is drawn before the first read: no spinner for a local read.
    if (!loaded) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final week = widget.week != null;
    final unit = Nutrients.byId(widget.id)!.unit;
    final goalText = goal == null
        ? null
        : S.goalAmount(
            widget.id,
            unit,
            goal,
            mean: widget.week?.goalVaries ?? false,
          );
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        const SizedBox(height: 8),
        Semantics(
          container: true,
          header: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (week) const Text(S.summaryDailyAverage),
              Text(
                total == null ? S.notListed : S.nutrientAmount(total, unit),
                style: theme.textTheme.displaySmall,
              ),
              Text(
                total == null
                    ? (week ? S.summaryNotListedWeek : S.summaryNotListedDay)
                    : S.summaryGoalSentence(goalText, percent, over: over),
              ),
            ],
          ),
        ),
        if (total != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                week
                    ? S.summaryTopFoodsWeek
                    : S.summaryTopFoodsDay(widget.day, _today),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          if (rows.isEmpty) const Text(S.summaryFoodsNone),
          ...rows,
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

/// One food: its name, the amount of the nutrient it gave, what was logged
/// and its share. [onTap] is null for a week's food (there is no meal).
class _FoodRow extends StatelessWidget {
  const _FoodRow({
    required this.name,
    required this.amount,
    required this.unit,
    required this.share,
    required this.what,
    required this.onTap,
  });

  final String name;
  final double amount;
  final String unit;
  final int share;
  final String? what;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = S.nutrientAmount(amount, unit);
    return Semantics(
      container: true,
      button: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      label: what == null
          ? S.summaryWeekFoodSpoken(
              name,
              S.nutrientAmountSpoken(amount, unit),
              share,
            )
          : S.summaryFoodSpoken(
              name,
              S.nutrientAmountSpoken(amount, unit),
              what!,
              share,
            ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name),
                          if (what != null)
                            Text(what!, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(shown),
                        Text(
                          S.summaryShare(share),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 8,
                  child: CustomPaint(
                    painter: NutrientBarPainter(
                      fraction: share / 100,
                      hatched: false,
                      fill: theme.colorScheme.primary,
                      track: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
