// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:io';

import 'package:daybook/screens/more/license_screen.dart';
import 'package:daybook/screens/more/native_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 8.3: the License page (about.html frame 3). NOTICE and the GPL text are
// shown word for word from the files shipped as assets, then the third-party
// licenses: Flutter's registry for the Dart packages and, by hand, the
// native and Android libraries the registry does not collect.

String _words(String s) =>
    s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ');

String _file(String path) => File(path).readAsStringSync();

/// Reads every asset the screen reads once, outside the test's fake time. The
/// asset bundle keeps what it read, and a read made inside one test's fake
/// time could not be finished from the next test.
Future<void> _warm(WidgetTester tester) => tester.runAsync(
  () => Future.wait([
    rootBundle.loadString('NOTICE'),
    rootBundle.loadString('LICENSE'),
    for (final (_, assets) in nativeLicenseTexts)
      for (final a in assets) rootBundle.loadString(a),
  ]),
);

Future<void> _open(
  WidgetTester tester, {
  Size size = const Size(400, 800),
  double scale = 1,
}) async {
  await _warm(tester);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  LicenseRegistry.reset();
  LicenseRegistry.addLicense(
    () => Stream.fromIterable([
      LicenseEntryWithLineBreaks(['fakepkg', 'otherpkg'], 'Fake license text.'),
      LicenseEntryWithLineBreaks(['apkg'], 'A license text.'),
    ]),
  );
  await tester.pumpWidget(const MaterialApp(home: LicenseScreen()));
  for (var i = 0; i < 400 && find.byType(ListView).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

/// Everything shown in the list, top to bottom, as the words of its texts.
String _shown(WidgetTester tester) {
  final texts = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Text),
  );
  return _words(
    [for (final w in tester.widgetList<Text>(texts)) w.data ?? ''].join('\n'),
  );
}

void main() {
  testWidgets('the assets are the NOTICE and LICENSE files', (tester) async {
    final notice = await tester.runAsync(() => rootBundle.loadString('NOTICE'));
    final gpl = await tester.runAsync(() => rootBundle.loadString('LICENSE'));
    expect(
      notice!.replaceAll('\r\n', '\n'),
      _file('NOTICE').replaceAll('\r\n', '\n'),
    );
    expect(
      gpl!.replaceAll('\r\n', '\n'),
      _file('LICENSE').replaceAll('\r\n', '\n'),
    );
  });

  testWidgets('NOTICE, then the GPL v3 text, then the packages, word for '
      'word', (tester) async {
    await _open(tester, size: const Size(600, 200000));
    final shown = _shown(tester);
    final notice = _words(_file('NOTICE'));
    final gpl = _words(_file('LICENSE'));
    expect(shown.startsWith(notice), isTrue);
    final gplAt = shown.indexOf(gpl);
    expect(gplAt, greaterThan(notice.length));
    expect(
      shown.substring(notice.length, gplAt).trim(),
      'GNU General Public License v3',
    );
    final packagesAt = shown.indexOf('Third-party packages');
    expect(packagesAt, gplAt + gpl.length + 1);
    expect(find.text('License'), findsOneWidget); // the bar
  });

  testWidgets('the Dart packages come from the license registry', (
    tester,
  ) async {
    await _open(tester, size: const Size(600, 200000));
    final shown = _shown(tester);
    expect(shown, contains('apkg A license text.'));
    expect(shown, contains('fakepkg, otherpkg Fake license text.'));
    expect(shown.indexOf('apkg'), lessThan(shown.indexOf('fakepkg')));
    expect(
      shown.indexOf('Third-party packages'),
      lessThan(shown.indexOf('apkg A')),
    );
  });

  testWidgets('every native and Android library is named, with its license '
      'name and the license text', (tester) async {
    await _open(tester, size: const Size(600, 200000));
    final shown = _shown(tester);
    final built = shown.indexOf('Libraries built into the app');
    expect(built, greaterThan(shown.indexOf('apkg')));
    for (final lib in nativeLibraries) {
      final at = shown.indexOf(_words(lib.name), built);
      expect(at, greaterThan(built), reason: lib.name);
      expect(
        shown.indexOf('License: ${lib.license}', at),
        at + _words(lib.name).length + 1,
        reason: lib.name,
      );
      if (lib.notice != null) expect(shown, contains(_words(lib.notice!)));
    }
    final texts = shown.indexOf('License texts for the libraries above');
    var from = texts;
    for (final (name, assets) in nativeLicenseTexts) {
      final at = shown.indexOf(name, from);
      expect(at, greaterThan(from - 1), reason: name);
      for (final a in assets) {
        final text = _words(_file(a));
        expect(shown.indexOf(text, at), greaterThan(0), reason: a);
      }
      from = at;
    }
    // The three texts and the libraries they cover.
    expect(shown, contains('Apache License Version 2.0, January 2004'));
    expect(shown, contains('Robin Stuart'));
    expect(shown, contains('"CLASSPATH" EXCEPTION TO THE GPL'));
  });

  test('docs/dependencies.md and the License page name the same native '
      'libraries', () {
    final deps = _file('docs/dependencies.md');
    final names = nativeLibraries.map((l) => l.name).join('\n');
    for (final key in [
      'zxing-cpp',
      'libzueci',
      'zint',
      'CameraX',
      'desugar_jdk_libs',
      'androidx.core',
      'androidx.media',
      'Gson',
      'connect-client',
      'androidx.fragment',
      'Glance',
      'WorkManager',
      'DataStore',
      'Room',
      'browser',
    ]) {
      expect(deps.toLowerCase(), contains(key.toLowerCase()), reason: key);
    }
    for (final key in [
      'zxing-cpp',
      'libzueci',
      'zint',
      'CameraX',
      'desugar_jdk_libs',
      'AndroidX Core',
      'AndroidX Media',
      'Gson',
      'Health Connect client',
      'AndroidX Fragment',
      'Glance',
      'WorkManager',
      'DataStore',
      'Room',
      'AndroidX Browser',
      'Kotlin',
    ]) {
      expect(names, contains(key), reason: key);
    }
  });

  testWidgets('the list is built lazily: the end of the GPL and the last '
      'library are not built on the first screen', (tester) async {
    await _open(tester);
    expect(find.textContaining('END OF TERMS AND CONDITIONS'), findsNothing);
    expect(find.textContaining('desugar_jdk_libs'), findsNothing);
    expect(find.byType(Text).evaluate().length, lessThan(60));
  });

  for (final size in [const Size(344, 800), const Size(673, 800)]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('scrolls to the end without a layout error at '
          '${size.width.toInt()} dp, text x$scale', (tester) async {
        await _open(tester, size: size, scale: scale);
        final list = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.textContaining('END OF TERMS AND CONDITIONS'),
          1000,
          scrollable: list,
          maxScrolls: 2000,
        );
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.textContaining('so, delete this exception statement'),
          1000,
          scrollable: list,
          maxScrolls: 2000,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a licenses stream that fails still shows what was read', (
    tester,
  ) async {
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(['okpkg'], 'Fine.');
      throw StateError('broken');
    });
    await _warm(tester);
    tester.view.physicalSize = const Size(600, 200000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: LicenseScreen()));
    for (var i = 0; i < 400 && find.byType(ListView).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(_shown(tester), contains('okpkg Fine.'));
  });
}
