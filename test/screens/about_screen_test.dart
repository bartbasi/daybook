// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:io';

import 'package:daybook/app_info.dart';
import 'package:daybook/screens/more/about_screen.dart';
import 'package:daybook/screens/more/license_screen.dart';
import 'package:daybook/screens/more/more_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'settings_harness.dart';

// Task 8.3: the About screen (about.html frames 1 and 2). Every text that must
// match a file is compared with the file. Links go to a fake opener, so the
// test sees exactly which address each one opens.

/// The "About screen text" blocks of docs/data-sources.md, in order.
List<String> _creditBlocks() {
  final text = File('docs/data-sources.md').readAsStringSync();
  return [
    for (final m in RegExp(
      r'About screen text:\r?\n> (.*?)\r?\n',
    ).allMatches(text))
      m.group(1)!,
  ];
}

/// Opens each web address in [paragraph] as a tap on its link would.
bool _tapLink(WidgetTester tester, String address) {
  var tapped = false;
  for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
    rt.text.visitChildren((span) {
      if (span is TextSpan &&
          span.text == address &&
          span.recognizer is TapGestureRecognizer) {
        (span.recognizer! as TapGestureRecognizer).onTap!();
        tapped = true;
        return false;
      }
      return true;
    });
    if (tapped) break;
  }
  return tapped;
}

/// The text of every span on screen that can be tapped (has a recognizer).
List<String> _tappableSpans(WidgetTester tester) {
  final found = <String>[];
  for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
    rt.text.visitChildren((span) {
      if (span is TextSpan && span.recognizer != null) {
        found.add(span.text ?? '');
      }
      return true;
    });
  }
  return found;
}

void main() {
  final h = SettingsHarness()..register();

  Future<void> openAbout(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    double scale = 1,
    void Function()? beforeAbout,
  }) async {
    // Read outside the test's fake time (see license_screen_test.dart).
    await tester.runAsync(() => rootBundle.loadString('NOTICE'));
    await h.openApp(tester, size: size, textScale: scale);
    beforeAbout?.call();
    await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('About'),
      100,
      scrollable: scrollIn<MoreScreen>(),
    );
    await settle(tester);
    await tester.tap(find.text('About'));
    await settle(tester);
    await waitFor(tester, find.text('Version $appVersion'));
    // The author lines are read from the NOTICE asset a moment later.
    await settle(tester);
  }

  h.appTest('the app name and version come from the app\'s own constants, '
      'and the author lines are the NOTICE file\'s lines', (tester) async {
    await openAbout(tester);
    expect(find.text(appName), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);
    final notice = File('NOTICE').readAsLinesSync();
    final designed = notice.firstWhere(
      (l) => l.startsWith('Designed and written by'),
    );
    final copyright = notice.firstWhere((l) => l.startsWith('Copyright '));
    expect(find.text(designed), findsOneWidget);
    expect(find.text(copyright), findsOneWidget);
  });

  test('each credit constant is exactly the "About screen text" block of '
      'docs/data-sources.md', () {
    final blocks = _creditBlocks();
    expect(blocks, hasLength(4));
    expect(creditUsda, blocks[0]);
    expect(creditOpenFoodFacts, blocks[1]);
    expect(creditWger, blocks[2]);
    expect(creditCompendium, blocks[3]);
    expect(
      creditWger,
      contains('Descriptions were changed from HTML to plain text.'),
    );
  });

  h.appTest('the four credits are on screen, character for character', (
    tester,
  ) async {
    await openAbout(tester, size: const Size(400, 3000));
    for (final block in _creditBlocks()) {
      expect(find.text(block), findsOneWidget, reason: block);
    }
  });

  h.appTest('the web addresses inside the credits open the browser, and '
      'nothing else is a link', (tester) async {
    await openAbout(tester, size: const Size(400, 3000));
    expect(
      _tappableSpans(tester),
      unorderedEquals([
        'https://openfoodfacts.org',
        'https://opendatacommons.org/licenses/odbl/1-0/',
        'https://wger.de',
        'https://pacompendium.com',
      ]),
    );
    for (final a in [
      'https://openfoodfacts.org',
      'https://opendatacommons.org/licenses/odbl/1-0/',
      'https://wger.de',
      'https://pacompendium.com',
    ]) {
      expect(_tapLink(tester, a), isTrue, reason: a);
      await settle(tester);
    }
    expect(h.links.opened.map((u) => u.toString()), [
      'https://openfoodfacts.org',
      'https://opendatacommons.org/licenses/odbl/1-0/',
      'https://wger.de',
      'https://pacompendium.com',
    ]);
  });

  h.appTest('Send feedback opens the mail app with the address and the '
      'subject, and nothing else', (tester) async {
    await openAbout(tester);
    await tester.tap(find.text('Send feedback'));
    await settle(tester);
    expect(h.links.opened, hasLength(1));
    expect(
      h.links.opened.single.toString(),
      'mailto:bartbasi@gmail.com?subject=Daybook%201.0.0%20feedback',
    );
    expect(h.links.opened.single.hasFragment, isFalse);
    expect(h.links.opened.single.queryParameters.keys, ['subject']);
    expect(
      h.links.opened.single.queryParameters['subject'],
      '$appName $appVersion feedback',
    );
    expect(
      find.text('Opens your email app, to bartbasi@gmail.com'),
      findsOneWidget,
    );
  });

  h.appTest('Source code opens the repository in the browser', (tester) async {
    await openAbout(tester);
    expect(find.text('github.com/bartbasi/daybook'), findsOneWidget);
    await tester.tap(find.text('Source code'));
    await settle(tester);
    expect(h.links.opened.map((u) => u.toString()), [
      'https://github.com/bartbasi/daybook',
    ]);
  });

  h.appTest('License opens the License page', (tester) async {
    await openAbout(tester);
    await tester.tap(find.text('License'));
    await settle(tester);
    await waitFor(tester, find.byType(LicenseScreen));
    expect(find.byType(LicenseScreen), findsOneWidget);
    expect(h.links.opened, isEmpty);
  });

  h.appTest('Buy Me a Coffee is the last row, says "appreciated but never '
      'expected", and opens its page', (tester) async {
    await openAbout(tester, size: const Size(400, 3000));
    final rows = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect((rows.last.title! as Text).data, 'Buy Me a Coffee');
    expect(
      (rows.last.subtitle! as Text).data,
      'Appreciated but never expected. buymeacoffee.com/playinc',
    );
    // Nothing is below the last row but empty space.
    final last = tester.getRect(
      find.widgetWithText(ListTile, 'Buy Me a Coffee'),
    );
    final texts = find.descendant(
      of: find.byType(AboutScreen),
      matching: find.byType(Text),
    );
    for (final e in texts.evaluate()) {
      final r = tester.getRect(find.byElementPredicate((x) => x == e));
      expect(r.top, lessThanOrEqualTo(last.bottom));
    }
    await tester.tap(find.text('Buy Me a Coffee'));
    await settle(tester);
    expect(h.links.opened.map((u) => u.toString()), [
      'https://buymeacoffee.com/playinc',
    ]);
  });

  test('Buy Me a Coffee appears nowhere else in the app', () {
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (RegExp(
        'buy me a coffee|buymeacoffee',
        caseSensitive: false,
      ).hasMatch(f.readAsStringSync())) {
        found.add(f.path.replaceAll(r'\', '/'));
      }
    }
    expect(found..sort(), [
      'lib/screens/more/about_screen.dart',
      'lib/strings.dart',
    ]);
    // In strings.dart it is only the row's own two texts.
    final strings = File('lib/strings.dart').readAsLinesSync().where(
      (l) => RegExp(
        'buy me a coffee|buymeacoffee',
        caseSensitive: false,
      ).hasMatch(l),
    );
    expect(strings, hasLength(2));
  });

  h.appTest('one plain line says Daybook collects no data, then the '
      'backup sentence the owner approved', (tester) async {
    await openAbout(tester, size: const Size(400, 3000));
    expect(find.text('Daybook collects no data.'), findsOneWidget);
    final summary = File('docs/phase-4-summary.md').readAsStringSync();
    const sentence =
        'Daybook sends nothing to us or anyone else. If your phone\'s own '
        'backup is on, it includes Daybook\'s data like any other app.';
    expect(summary, contains(sentence));
    expect(find.text(sentence), findsOneWidget);
  });

  h.appTest('a link the phone cannot open says so in plain words and shows '
      'the address to copy', (tester) async {
    await openAbout(tester);
    h.links.result = false;
    await tester.tap(find.text('Send feedback'));
    await settle(tester);
    expect(
      find.text(
        'No email app could be opened. You can write to this address '
        'instead:',
      ),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(SelectableText, 'bartbasi@gmail.com'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('OK'), findsNothing);

    await tester.tap(find.text('Source code'));
    await settle(tester);
    expect(
      find.text(
        'No browser could be opened. You can copy this address '
        'instead:',
      ),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(
        SelectableText,
        'https://github.com/bartbasi/daybook',
      ),
      findsOneWidget,
    );
  });

  h.appTest('each row says what it opens', (tester) async {
    final semantics = tester.ensureSemantics();
    await openAbout(tester);
    String hint(String title) =>
        tester.getSemantics(find.widgetWithText(ListTile, title)).hint;
    expect(hint('Send feedback'), contains('Opens your email app'));
    expect(hint('Source code'), contains('Opens the browser'));
    expect(hint('License'), contains('Opens the license page'));
    semantics.dispose();
  });

  for (final size in [const Size(344, 800), const Size(673, 800)]) {
    for (final scale in [1.0, 2.0]) {
      h.appTest('lays out at ${size.width.toInt()} dp, text x$scale, with '
          '48 dp rows and nothing cut off', (tester) async {
        await openAbout(tester, size: size, scale: scale);
        final list = scrollIn<AboutScreen>();
        await tester.scrollUntilVisible(
          find.text('Buy Me a Coffee'),
          200,
          scrollable: list,
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        for (final title in ['Buy Me a Coffee']) {
          expect(
            tester.getSize(find.widgetWithText(ListTile, title)).height,
            greaterThanOrEqualTo(48),
          );
        }
        await tester.scrollUntilVisible(
          find.text('Send feedback'),
          -200,
          scrollable: list,
        );
        expect(
          tester.getSize(find.widgetWithText(ListTile, 'Send feedback')).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.widgetWithText(ListTile, 'Source code')).height,
          greaterThanOrEqualTo(48),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('About and the License page read assets and make no network call', () {
    for (final f in [
      'lib/screens/more/about_screen.dart',
      'lib/screens/more/license_screen.dart',
      'lib/screens/more/native_licenses.dart',
      'lib/screens/links.dart',
    ]) {
      final src = File(f).readAsStringSync();
      expect(src, isNot(contains('package:http')), reason: f);
      expect(src, isNot(contains('dart:io')), reason: f);
      expect(src, isNot(contains('HttpClient')), reason: f);
    }
  });

  h.appTest('opening About and the License page creates no HTTP client', (
    tester,
  ) async {
    final spy = _NoHttp();
    addTearDown(() => HttpOverrides.global = null);
    // The app itself makes its barcode client when it starts; count from here.
    await openAbout(tester, beforeAbout: () => HttpOverrides.global = spy);
    await tester.tap(find.text('License'));
    await settle(tester);
    await waitFor(tester, find.byType(LicenseScreen));
    expect(spy.created, 0);
  });
}

class _NoHttp extends HttpOverrides {
  int created = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    created++;
    return super.createHttpClient(context);
  }
}
