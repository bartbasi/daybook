// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:daybook/math/summary_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('percentOfGoal', () {
    final cases = <(double, double?, int?)>[
      (48.52, 70, 69), // summary.html: fat shows 49 g but is 69%
      (679, 300, 226), // over: the percent above 100
      (300, 300, 100), // exactly the goal
      (0, 150, 0),
      (86.255, 150, 58), // the sample day: 57.5
      (86.4, 150, 58), // 57.6
      (112, 150, 75), // 74.67
      (2610, 2300, 113), // 113.48
      (6, null, null), // no goal
      (6, 0, null),
      (0.5, 200, 0), // 0.25
      (1, 200, 1), // exactly 0.5 rounds up
    ];
    for (final c in cases) {
      test('${c.$1} of ${c.$2} is ${c.$3}', () {
        expect(percentOfGoal(c.$1, c.$2), c.$3);
      });
    }
  });

  group('sharesOf', () {
    test('the summary.html frame 2 day', () {
      // 86.255 g of protein: chicken, egg, milk, toast, rice, half and half,
      // coffee, apple, butter.
      final s = sharesOf([
        53.6,
        11.8,
        8.1984,
        6.608,
        4.2186,
        0.939,
        0.432,
        0.34,
        0.119,
      ]);
      expect(s, [62, 14, 10, 8, 5, 1, 0, 0, 0]);
    });

    test('thirds: plain rounding gives 99, this gives 100', () {
      expect(sharesOf([1, 1, 1]), [34, 33, 33]);
    });

    test('plain rounding gives 101, this gives 100', () {
      // 33.5 + 33.5 + 33 of 100: plain rounding is 34 + 34 + 33.
      expect(sharesOf([33.5, 33.5, 33]), [34, 33, 33]);
    });

    test('ties on the remainder go to the earlier item', () {
      expect(sharesOf([1, 1, 1, 1, 1, 1, 1]), [15, 15, 14, 14, 14, 14, 14]);
    });

    test('one item is 100, a zero among them is 0', () {
      expect(sharesOf([5]), [100]);
      expect(sharesOf([0, 5]), [0, 100]);
    });

    test('a total of 0, or no items, gives zeros', () {
      expect(sharesOf([0, 0]), [0, 0]);
      expect(sharesOf([]), isEmpty);
    });

    test('always adds to 100', () {
      for (var n = 1; n < 40; n++) {
        final a = [for (var i = 0; i < n; i++) (i * 7 % 11 + 1) * 0.37];
        expect(sharesOf(a).fold<int>(0, (x, y) => x + y), 100, reason: '$n');
      }
    });
  });
}
