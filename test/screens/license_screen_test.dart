// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:convert';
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
  bool realRegistry = false,
}) async {
  await _warm(tester);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (realRegistry) {
    LicenseRegistry.reset();
    final entries = await _generatedNotices(tester);
    LicenseRegistry.addLicense(() => Stream.fromIterable(entries));
  } else {
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(
      () => Stream.fromIterable([
        LicenseEntryWithLineBreaks([
          'fakepkg',
          'otherpkg',
        ], 'Fake license text.'),
        LicenseEntryWithLineBreaks(['apkg'], 'A license text.'),
        // Flutter's tool collects the app's own LICENSE under its package
        // name. It is shown once, above, not again as a third-party package.
        LicenseEntryWithLineBreaks(['daybook'], 'THE APP LICENSE AGAIN.'),
      ]),
    );
  }
  await tester.pumpWidget(const MaterialApp(home: LicenseScreen()));
  for (var i = 0; i < 800 && find.byType(ListView).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 1));
  }
}

/// The entries of the NOTICES asset Flutter's tool generates for the app (a
/// test build leaves it in build/unit_test_assets), parsed the way Flutter's
/// own registry parses it.
Future<List<LicenseEntry>> _generatedNotices(WidgetTester tester) async {
  final data = await tester.runAsync(() => rootBundle.load('NOTICES.Z'));
  final text = utf8.decode(gzip.decode(data!.buffer.asUint8List()));
  final separator = '\n${'-' * 80}\n';
  return [
    for (final e in text.split(separator))
      LicenseEntryWithLineBreaks(
        e.substring(0, e.indexOf('\n\n')).split('\n'),
        e.substring(e.indexOf('\n\n') + 2),
      ),
  ];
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
      for (final n in lib.notices) {
        expect(shown, contains(_words(n)), reason: n);
      }
      expect(
        nativeLicenseTexts.any((e) => lib.license.contains(e.$1)),
        isTrue,
        reason: '${lib.name} has its license text',
      );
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
    // The texts and the libraries they cover.
    expect(shown, contains('Apache License Version 2.0, January 2004'));
    expect(shown, contains('Robin Stuart'));
    expect(shown, contains('"CLASSPATH" EXCEPTION TO THE GPL'));
  });

  testWidgets("the app's own package is not listed as a third-party package", (
    tester,
  ) async {
    await _open(tester, size: const Size(600, 200000));
    final shown = _shown(tester);
    expect(shown, isNot(contains('THE APP LICENSE AGAIN')));
    final headings = [
      for (final w in tester.widgetList<Text>(find.byType(Text))) w.data,
    ];
    expect(headings, isNot(contains('daybook')));
    expect(shown, contains('apkg A license text.'));
  });

  testWidgets("the app's real generated notices do not list the app itself", (
    tester,
  ) async {
    // The app's real generated NOTICES, not a fake.
    await _open(tester, size: const Size(600, 200000), realRegistry: true);
    final texts = [
      for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? '',
    ];
    expect(texts, isNot(contains('daybook')));
    final at = texts.indexOf('Third-party packages');
    expect(at, greaterThan(0));
    // The list is lazy and the real one is long, so only its start is built:
    // real packages were read, and 'daybook' (sorted among them) is not one.
    expect(texts.length - at, greaterThan(50));
    // 'flutter' sorts after 'daybook', so the filter was reached.
    expect(texts, contains('flutter'));
  });

  testWidgets('a lettered item starts its own line, and the sample notices '
      'in How to Apply keep their lines', (tester) async {
    await _open(tester, size: const Size(600, 200000));
    final texts = [
      for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? '',
    ];
    final notice = texts.firstWhere((t) => t.contains('(a) in its source'));
    expect(notice, matches(RegExp(r'; and\n\s*\(b\) if the work')));
    final sample = texts.firstWhere(
      (t) => t.contains("<one line to give the program's name"),
    );
    expect(
      sample,
      contains("what it does.>\n    Copyright (C) <year>  <name of author>"),
    );
    final terminal = texts.firstWhere(
      (t) => t.contains('This program comes with ABSOLUTELY NO WARRANTY'),
    );
    expect(terminal, contains('<name of author>\n    This program comes with'));
    // The lettered items of GPL section 5 wrap to the screen too.
    final lettered = texts.firstWhere(
      (t) => t.contains('a) The work must carry'),
    );
    expect(lettered, isNot(contains('\n')));
    // Ordinary running text is still joined to wrap to the screen.
    final running = texts.firstWhere(
      (t) => t.contains('If you develop a new program'),
    );
    expect(running, isNot(contains('\n')));
  });

  testWidgets('every library that ships in the compiled native code carries '
      'its notices', (tester) async {
    await _open(tester, size: const Size(600, 200000));
    final shown = _shown(tester);
    for (final needle in [
      'Parts of zxing-cpp, libzueci and zint',
      'Copyright (c) 2008-2009 Bjoern Hoehrmann',
      'Copyright (c) Project Nayuki. (MIT License)',
      'Copyright (C) 2008-2025 Robin Stuart',
      'Copyright (C) 2006 Kentaro Fukuchi',
      'Portions Copyright (C) 2004 Grandzebu',
      'Copyright (C) 2024-2025 Antoine Merino',
      'Protocol Buffers (inside AndroidX Glance and the Health Connect client)',
      "libyuv (inside CameraX's image code)",
      'Copyright 2011 The LibYuv Project Authors. All rights reserved.',
      'BSD 3-Clause License, as libyuv words it',
      'Copyright (c) Oracle and/or its affiliates. All rights reserved.',
      'Copyright 2008 Google Inc. All rights reserved.',
      'Its built-in font (Steve Matteson) and parts of gs1.c are under the '
          'Apache License 2.0.',
      'for its java.time code, the BSD 3-Clause License (JSR-310)',
      'Copyright (c) 2007-2012, Stephen Colebourne & Michael Nascimento Santos',
      'Source: https://github.com/google/desugar_jdk_libs (version 2.1.4)',
      'Guava, Dagger, Jakarta Inject, Jetpack Compose and the libraries they '
          'use',
      'Notices for Eclipse Jakarta Dependency Injection',
    ]) {
      expect(shown, contains(_words(needle)), reason: needle);
    }
  });

  testWidgets('the written offer for the GPL version 2 library is shown word '
      'for word, and docs/dependencies.md carries the same words', (
    tester,
  ) async {
    // Decision 150. The wording Bart approved on 2026-12-05. It is a promise
    // from Play, Inc., so it changes only when he says so.
    const offer =
        "Daybook's Android app includes desugar_jdk_libs (version 2.1.4), "
        'which is under the GNU General Public License version 2 with the '
        'Classpath Exception. For three years after each release of Daybook, '
        'Play, Inc. will give anyone who asks a complete machine-readable '
        'copy of the source code for the version of that library in that '
        'release, for no more than the cost of sending it. Write to '
        'bartbasi@gmail.com. The same source is at '
        'https://github.com/google/desugar_jdk_libs.';
    await _open(tester, size: const Size(600, 200000));
    expect(_shown(tester), contains(offer));
    expect(_words(_file('docs/dependencies.md')), contains(offer));
    // The version in the offer is the one the Android build links.
    final version = RegExp(r'desugar_jdk_libs:([0-9.]+)"')
        .firstMatch(_file('android/app/build.gradle.kts'))!
        .group(1);
    expect(offer, contains('desugar_jdk_libs (version $version)'));
  });

  testWidgets('the heading says which libraries are in which app', (
    tester,
  ) async {
    await _open(tester, size: const Size(600, 200000));
    final shown = _shown(tester);
    final at = shown.indexOf('Libraries built into the app');
    final note = shown.substring(at, shown.indexOf('Parts of zxing-cpp', at));
    expect(note, contains('Android and iPhone: zxing-cpp, zint, libzueci'));
    expect(note, contains('Android only:'));
    expect(note, contains('CameraX'));
    expect(note, contains('Guava'));
  });

  test('docs/dependencies.md and the License page name the same native '
      'libraries', () {
    final deps = _file('docs/dependencies.md');
    final names = nativeLibraries.map((l) => l.name).join(' ').toLowerCase();
    // The doc is prose, not a table, for the native and Gradle-side libraries.
    // What can be read from it cleanly are the androidx.* group names and the
    // other library names it uses. Each one it names must be named on the
    // page; a new androidx group in the doc with no entry here fails.
    const pageNameOf = {
      'androidx.annotation': 'androidx',
      'androidx.browser': 'androidx browser',
      'androidx.compose': 'jetpack compose',
      'androidx.core': 'androidx core',
      'androidx.datastore': 'datastore',
      'androidx.fragment': 'androidx fragment',
      'androidx.glance': 'glance',
      'androidx.health.connect': 'health connect client',
      'androidx.media': 'androidx media',
      'androidx.room': 'room',
      'androidx.work': 'workmanager',
      'androidx.camera': 'camerax',
    };
    final groups = RegExp(r'androidx\.(?:health\.connect|[a-z]+)')
        .allMatches(deps)
        .map((m) => m.group(0)!)
        .toSet();
    expect(groups, isNotEmpty);
    for (final g in groups) {
      expect(pageNameOf.keys, contains(g), reason: 'the doc names $g');
      expect(names, contains(pageNameOf[g]), reason: g);
    }
    // Names the doc's native, Gradle and bundled-code paragraphs use. This
    // list mirrors those paragraphs of docs/dependencies.md ("flutter_zxing
    // decodes on the phone", "flutter_local_notifications makes", "home_widget
    // adds no other Dart package" and "The License page").
    for (final key in [
      'zxing-cpp',
      'libzueci',
      'zint',
      'desugar_jdk_libs',
      'Gson',
      'Guava',
      'Dagger',
      'Jakarta Inject',
      'Protocol Buffers',
      'kotlin',
    ]) {
      expect(deps.toLowerCase(), contains(key.toLowerCase()), reason: key);
      expect(names, contains(key.toLowerCase()), reason: key);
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
