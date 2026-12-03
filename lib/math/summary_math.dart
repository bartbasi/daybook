// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'calorie_budget.dart' show roundForDisplay;

// Pure arithmetic for the Summary tab: percent of a goal and shares. No
// database, no Flutter.

/// A total as a whole percent of its goal, or null when there is no goal (or
/// it is zero or less). Worked from the unrounded total, then rounded half
/// away from zero with [roundForDisplay]: 48.52 of 70 is 69.3, so 69; 226.3%
/// is 226. Above 100 the real percent is returned (679 of 300 is 226).
int? percentOfGoal(double total, double? goal) {
  if (goal == null || goal <= 0) return null;
  return roundForDisplay(total * 100 / goal);
}

/// Whole-percent shares of [amounts] (none negative) that add up to exactly
/// 100 when the total is above 0, by the largest remainder method: each share
/// starts as its percent rounded down, and the points still missing go one
/// each to the largest fractional remainders, the earlier item first on a
/// tie. Three equal thirds give 34, 33, 33, never 33, 33, 33 (99). When the
/// total is 0 every share is 0.
List<int> sharesOf(List<double> amounts) {
  final total = amounts.fold<double>(0, (a, b) => a + b);
  if (total <= 0) return List.filled(amounts.length, 0);
  final exact = [for (final a in amounts) a * 100 / total];
  // The small nudge keeps 14.999999999 (really 15) from losing a point.
  final shares = [for (final e in exact) (e + 1e-9).floor()];
  var missing = 100 - shares.fold<int>(0, (a, b) => a + b);
  final order = List<int>.generate(amounts.length, (i) => i)
    ..sort((a, b) {
      final c = (exact[b] - shares[b]).compareTo(exact[a] - shares[a]);
      return c != 0 ? c : a.compareTo(b);
    });
  for (final i in order) {
    if (missing <= 0) break;
    shares[i]++;
    missing--;
  }
  return shares;
}
