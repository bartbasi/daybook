// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/summary_data.dart';
import '../../strings.dart';
import 'nutrient_row.dart';

/// The Week view of the Summary (summary.html frame 3): the headline average,
/// the eaten-of-budget sentence, seven day bars with budget lines, and the
/// nutrient averages. Plain values in; it never reads the database.
///
/// The headline and the sentence cover different sets of days on purpose (see
/// [WeekSummary]), so each comes from its own getter and they are never mixed.
class WeekView extends StatelessWidget {
  const WeekView({
    super.key,
    required this.week,
    required this.today,
    required this.onNutrient,
  });

  final WeekSummary week;
  final String today;
  final void Function(WeekNutrient nutrient) onNutrient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final average = week.shownAverageKcal;
    final budget = week.shownBudget;
    final under = week.shownUnder;
    // One scale for the seven bars and their lines.
    var top = 0;
    for (final d in week.days) {
      if (d.localDate.compareTo(today) > 0) continue;
      top = math.max(top, math.max(d.shownEaten, d.shownBudget ?? 0));
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: average == null
                  ? const Text(S.summaryNothingWeek)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 8,
                          children: [
                            Text(
                              S.count(average),
                              style: theme.textTheme.displaySmall,
                            ),
                            const Text(S.summaryAverageHeadline),
                          ],
                        ),
                        if (budget != null && under != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            S.summaryWeekSentence(
                              week.shownEatenOnBudgetDays,
                              budget,
                              under,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final d in week.days)
              Expanded(
                child: _DayColumn(day: d, today: today, top: top),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(S.summaryChartKey, style: theme.textTheme.bodySmall),
        if (average != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                S.summaryDailyAverageTap,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          for (final n in week.nutrients)
            NutrientRow(
              id: n.id,
              total: n.average,
              goal: n.goal,
              percent: n.percent,
              over: n.over,
              mean: n.goalVaries,
              onTap: () => onNutrient(n),
            ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

/// One day of the chart: its kcal, its bar and budget line, its weekday and
/// "over". One spoken node for the whole column.
class _DayColumn extends StatelessWidget {
  const _DayColumn({required this.day, required this.today, required this.top});

  final DaySummary day;
  final String today;
  final int top;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final future = day.localDate.compareTo(today) > 0;
    final weekday = S.weekdayLong(day.localDate);
    final shown = !future && day.hasFood;
    final label = shown
        ? S.summaryDaySpoken(weekday, day.shownEaten, day.shownBudget, day.over)
        : S.summaryDayEmptySpoken(weekday, future: future);
    final small = theme.textTheme.bodySmall;
    Widget fit(String text, {TextStyle? style}) => SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, style: style ?? small, maxLines: 1),
      ),
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: label,
      child: Column(
        children: [
          fit(shown ? S.count(day.shownEaten) : ''),
          SizedBox(
            height: 140,
            child: CustomPaint(
              size: const Size.fromHeight(140),
              painter: DayBarPainter(
                eaten: shown ? day.shownEaten : 0,
                // No line for a day that has not come.
                budget: future ? null : day.shownBudget,
                top: top,
                hatched: shown && day.over,
                color: theme.colorScheme.primary,
                line: theme.colorScheme.onSurface,
                baseline: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          fit(S.weekdayShort(day.localDate)),
          fit(shown && day.over ? S.summaryOverWord : ''),
        ],
      ),
    );
  }
}

/// One day's bar (kcal eaten, hatched when over) and its budget line, drawn
/// against [top], the largest number of the week. Tests read the fields.
class DayBarPainter extends CustomPainter {
  const DayBarPainter({
    required this.eaten,
    required this.budget,
    required this.top,
    required this.hatched,
    required this.color,
    required this.line,
    required this.baseline,
  });

  final int eaten;

  /// The day's budget, or null for no line.
  final int? budget;
  final int top;
  final bool hatched;
  final Color color;
  final Color line;
  final Color baseline;

  @override
  void paint(Canvas canvas, Size size) {
    double y(int v) => size.height - size.height * (top <= 0 ? 0 : v / top);
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );
    final barWidth = math.min(size.width - 6, 28.0);
    final left = (size.width - barWidth) / 2;
    if (eaten > 0) {
      paintFill(
        canvas,
        Rect.fromLTRB(left, y(eaten), left + barWidth, size.height),
        hatched,
        color,
      );
    }
    final b = budget;
    if (b != null && b > 0) {
      final by = y(b);
      canvas.drawLine(
        Offset(left - 3, by),
        Offset(left + barWidth + 3, by),
        Paint()
          ..color = line
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(DayBarPainter old) =>
      old.eaten != eaten ||
      old.budget != budget ||
      old.top != top ||
      old.hatched != hatched ||
      old.color != color ||
      old.line != line ||
      old.baseline != baseline;
}
