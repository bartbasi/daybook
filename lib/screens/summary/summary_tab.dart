// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../app_scope.dart';
import '../../data/summary_data.dart';
import '../../strings.dart';
import '../../util/dates.dart';
import '../food/confirm_bar.dart';
import '../food/notice_state.dart';
import 'nutrient_detail_screen.dart';
import 'nutrient_row.dart';
import 'week_view.dart';

/// The bar on the calories card, for tests.
const caloriesBar = Key('calories-bar');

/// The Summary tab (summary.html frames 1 and 3): a day or a week, with < and
/// > to move and a Day / Week switch. Opening the tab shows today. Home's
/// budget card selects this tab, so it shows Home's day (today).
///
/// Like Home, each stream is made once for the day or week on screen and read
/// by one builder above the list; the views below get plain values. Only the
/// view on screen is watched (a week's read is about 110 queries).
class SummaryTab extends StatefulWidget {
  const SummaryTab({super.key, required this.today, required this.selected});

  /// Today's date from the clock. The shell computes it on every redraw.
  final String today;

  /// Whether this is the tab on screen. Leaving the tab brings back today.
  final bool selected;

  @override
  State<SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<SummaryTab> with NoticeState<SummaryTab> {
  late String _day = widget.today;
  var _week = false;

  // Raised each time the tab is left, so the list starts at the top.
  var _opened = 0;

  Stream<DaySummary>? _dayStream;
  Stream<WeekSummary>? _weekStream;
  String? _watching;

  /// Makes the stream for what is on screen, once per day or week.
  void _follow() {
    final key = _week ? 'w${mondayOf(_day)}' : 'd$_day';
    if (key == _watching) return;
    _watching = key;
    final db = AppScope.of(context).db;
    _dayStream = _week ? null : db.watchDaySummary(_day);
    _weekStream = _week ? db.watchWeekSummary(_day) : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(SummaryTab old) {
    super.didUpdateWidget(old);
    // The reset is when the tab is left, not when it is chosen: a hidden tab
    // then never keeps the costly week stream alive, and today's day is ready
    // when the user comes back.
    if (!widget.selected && old.selected) {
      _day = widget.today;
      _week = false;
      _opened++;
    }
    if (widget.today != old.today) {
      // Left open across midnight: a tab on today moves to the new today.
      if (_day == old.today) _day = widget.today;
    }
    if (_day.compareTo(widget.today) > 0) _day = widget.today;
    _follow();
  }

  bool get _atEnd => _week
      ? mondayOf(_day).compareTo(mondayOf(widget.today)) >= 0
      : _day.compareTo(widget.today) >= 0;

  void _move(int direction) {
    final step = _week ? 7 : 1;
    var next = addDays(_day, direction * step);
    if (next.compareTo(widget.today) > 0) next = widget.today;
    setState(() {
      _day = next;
      _follow();
    });
  }

  void _setWeek(bool week) => setState(() {
    _week = week;
    _follow();
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monday = mondayOf(_day);
    return ContentWidth(
      child: Column(
        children: [
          // The title has its row and the switch has its own under it
          // (summary.html frame 1), so a large text size never breaks the
          // title.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                header: true,
                // Shrinks to fit rather than break the word at the largest text.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    S.tabSummary,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  fixedSize: const Size.fromHeight(48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                segments: const [
                  ButtonSegment(value: false, label: Text(S.summaryDay)),
                  ButtonSegment(value: true, label: Text(S.summaryWeek)),
                ],
                selected: {_week},
                onSelectionChanged: (s) => _setWeek(s.first),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: _week ? S.summaryPrevWeek : S.summaryPrevDay,
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _move(-1),
                ),
                Expanded(
                  child: Text(
                    _week
                        ? S.summaryWeekRange(
                            monday,
                            addDays(monday, 6),
                            widget.today,
                          )
                        : S.dayShort(_day, widget.today),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: _week ? S.summaryNextWeek : S.summaryNextDay,
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _atEnd ? null : () => _move(1),
                ),
              ],
            ),
          ),
          Expanded(child: _week ? _weekBody(monday) : _dayBody()),
          if (notice != null)
            ConfirmBar(
              message: notice!.message(),
              onUndo: notice!.undo == null ? null : undoNotice,
            ),
        ],
      ),
    );
  }

  /// Opens a nutrient. A message still showing when the user comes back (a
  /// meal deleted there, with its Undo) is shown here, for ten seconds again.
  Future<void> _open(Widget screen) async {
    final n = await Navigator.of(context)
        .push<Notice>(MaterialPageRoute(builder: (_) => screen));
    if (n != null && mounted) showNotice(n);
  }

  Widget _failed() => const Padding(
    padding: EdgeInsets.all(16),
    child: Align(alignment: Alignment.topLeft, child: Text(S.summaryFailed)),
  );

  Widget _dayBody() => StreamBuilder<DaySummary>(
    stream: _dayStream,
    builder: (context, snap) {
      if (snap.hasError) return _failed();
      final d = snap.data;
      // Nothing before the first read, and nothing of another day while the
      // new day is read: no spinner for a local read, and no wrong numbers.
      if (d == null || d.localDate != _day) return const SizedBox.shrink();
      return _DayView(
        key: ValueKey('day-$_day-$_opened'),
        summary: d,
        today: widget.today,
        onNutrient: (n) => _open(
          NutrientDetailScreen.day(id: n.id, day: _day, today: widget.today),
        ),
      );
    },
  );

  Widget _weekBody(String monday) => StreamBuilder<WeekSummary>(
    stream: _weekStream,
    builder: (context, snap) {
      if (snap.hasError) return _failed();
      final w = snap.data;
      if (w == null || w.monday != monday) return const SizedBox.shrink();
      return WeekView(
        key: ValueKey('week-$monday-$_opened'),
        week: w,
        today: widget.today,
        onNutrient: (n) => _open(
          NutrientDetailScreen.week(
            id: n.id,
            day: monday,
            today: widget.today,
            week: n,
          ),
        ),
      );
    },
  );
}

/// One day: the calories card, then every nutrient against its goal.
class _DayView extends StatelessWidget {
  const _DayView({
    super.key,
    required this.summary,
    required this.today,
    required this.onNutrient,
  });

  final DaySummary summary;
  final String today;
  final void Function(NutrientLine line) onNutrient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = summary.budget;
    final eaten = summary.shownEaten;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        const SizedBox(height: 8),
        // The numbers are the day budget's shown numbers, the same ones Home
        // shows; before any goals there is only what was eaten.
        Semantics(
          container: true,
          excludeSemantics: true,
          label: b == null
              ? S.summaryEatenSpoken(eaten)
              : S.summaryBudgetSpoken(
                  eaten,
                  summary.shownBudget!,
                  b.shownGoal,
                  b.shownAddBack,
                  b.shownLeft,
                ),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 8,
                    children: [
                      Text(S.count(eaten), style: theme.textTheme.displaySmall),
                      const Text(S.summaryEaten),
                    ],
                  ),
                  if (b != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      S.summaryBudgetLine(
                        summary.shownBudget!,
                        b.shownGoal,
                        b.shownAddBack,
                        b.shownLeft,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Eaten of the budget; full and hatched when over.
                    SizedBox(
                      height: 8,
                      child: CustomPaint(
                        key: caloriesBar,
                        painter: NutrientBarPainter(
                          fraction: summary.over || summary.shownBudget! <= 0
                              ? (eaten > 0 ? 1.0 : 0.0)
                              : (eaten / summary.shownBudget!).clamp(0.0, 1.0),
                          hatched: summary.over,
                          fill: theme.colorScheme.primary,
                          track: theme.colorScheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (!summary.hasFood)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text(S.summaryNothingDay),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                S.summaryNutrients,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          for (final n in summary.nutrients)
            NutrientRow(
              id: n.id,
              total: n.total,
              goal: n.goal,
              percent: n.percent,
              over: n.over,
              onTap: () => onNutrient(n),
            ),
          // What "not listed" means, only when a row says it.
          if (summary.nutrients.any((n) => n.total == null))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                S.summaryNotListedNote(summary.localDate == today),
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}
