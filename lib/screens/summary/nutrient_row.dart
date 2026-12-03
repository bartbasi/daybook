// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/material.dart';

import '../../data/nutrients.dart';
import '../../strings.dart';

// What the day view and the week view share (summary.html frames 1 and 3): one
// nutrient against its goal, with a bar, and the hatching for "Over".

/// A bar for a percent of a goal. The fill is the percent capped at 100. An
/// over bar is full and hatched with diagonal lines, a pattern and not a
/// colour. No percent (no goal, not listed) is an empty bar. Tests read
/// [fraction] and [hatched].
class NutrientBarPainter extends CustomPainter {
  const NutrientBarPainter({
    required this.fraction,
    required this.hatched,
    required this.fill,
    required this.track,
  });

  /// 0 to 1.
  final double fraction;
  final bool hatched;
  final Color fill;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(4),
    );
    canvas.drawRRect(r, Paint()..color = track);
    final w = size.width * fraction;
    if (w <= 0) return;
    canvas.save();
    canvas.clipRRect(r);
    paintFill(canvas, Rect.fromLTWH(0, 0, w, size.height), hatched, fill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(NutrientBarPainter old) =>
      old.fraction != fraction ||
      old.hatched != hatched ||
      old.fill != fill ||
      old.track != track;
}

/// Fills [rect] solid, or with diagonal lines in a frame when [hatched].
void paintFill(Canvas canvas, Rect rect, bool hatched, Color color) {
  if (!hatched) {
    canvas.drawRect(rect, Paint()..color = color);
    return;
  }
  canvas.save();
  canvas.clipRect(rect);
  final line = Paint()
    ..color = color
    ..strokeWidth = 2;
  for (var x = rect.left - rect.height; x < rect.right; x += 6) {
    canvas.drawLine(
      Offset(x, rect.bottom),
      Offset(x + rect.height, rect.top),
      line,
    );
  }
  canvas.restore();
  canvas.drawRect(
    rect.deflate(1),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
}

/// One nutrient row: name (with "Over"), the amount, a bar, and "58% of 150".
/// It reads as one line to a screen reader. [total] null is "not listed".
/// Everything is plain values from the data layer; nothing is worked out here
/// but the words.
class NutrientRow extends StatelessWidget {
  const NutrientRow({
    super.key,
    required this.id,
    required this.total,
    required this.goal,
    required this.percent,
    required this.over,
    required this.onTap,
    this.mean = false,
  });

  final int id;
  final double? total;
  final double? goal;
  final int? percent;
  final bool over;
  final VoidCallback onTap;

  /// [goal] is a week's mean of the days' goals.
  final bool mean;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = Nutrients.byId(id)!.unit;
    final name = S.nutrientName(id);
    final t = total;
    final g = goal;
    final against = S.summaryAgainstGoal(
      percent,
      g == null ? null : S.goalNumber(id, unit, g, mean: mean),
      g == null ? null : S.goalAmount(id, unit, g, mean: mean),
    );
    final amount = t == null ? null : S.nutrientAmount(t, unit);
    final p = percent;
    // Not listed has no percent, so no fill: an empty bar.
    final fraction = p == null ? 0.0 : (p.clamp(0, 100)) / 100;
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      label: S.summaryRowSpoken(
        name: name,
        amount: t == null ? null : S.nutrientAmountSpoken(t, unit),
        over: over,
        against: S.summaryAgainstGoalSpoken(
          percent,
          g == null ? null : S.goalAmountSpoken(id, unit, g, mean: mean),
        ),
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
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(name, style: theme.textTheme.titleMedium),
                          if (over)
                            Text(
                              S.summaryOver,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(amount ?? S.notListed, textAlign: TextAlign.end),
                  ],
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 8,
                  child: CustomPaint(
                    painter: NutrientBarPainter(
                      fraction: fraction,
                      hatched: over,
                      fill: theme.colorScheme.primary,
                      track: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(against, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
