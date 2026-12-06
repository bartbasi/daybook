// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

/// A library that is built into the app but that Flutter's license registry
/// does not know about: native code (through flutter_zxing) and Android
/// (Gradle) libraries pulled in by plugins. docs/dependencies.md lists where
/// each comes from. Every notice line below was copied from a real file (see
/// docs/dependencies.md), not written from memory, except
/// [desugarSourceOffer], which is Play, Inc.'s own.
class NativeLibrary {
  const NativeLibrary(this.name, this.license, {this.notices = const []});

  final String name;

  /// The license's name. Its text is one of [nativeLicenseTexts].
  final String license;

  /// The copyright and notice lines the library's own files carry, and for
  /// desugar_jdk_libs the written offer of its source.
  final List<String> notices;
}

const apache = 'Apache License 2.0';
const bsd3 = 'BSD 3-Clause License';
const bsd3Zint = 'BSD 3-Clause License, as zint words it';
const bsd3Protobuf =
    'BSD 3-Clause License, as shipped with Protocol Buffers in AndroidX Glance '
    'and the Health Connect client';
const bsd3Libyuv = 'BSD 3-Clause License, as libyuv words it';
const bsd3Jsr310 = 'BSD 3-Clause License (JSR-310)';
const mit = 'MIT License';
const gplClasspath =
    'GNU General Public License v2 with the Classpath Exception';
const gplJsr310 = '$gplClasspath and, for its java.time code, the $bsd3Jsr310';
const jakartaNotice = 'Notices for Jakarta Inject';

/// The written offer GPL version 2 asks for with desugar_jdk_libs. Unlike the
/// notice lines below it is not copied from a file: it is a promise from
/// Play, Inc., in the words Bart approved on 2026-12-05, and it changes only
/// when he says so. docs/dependencies.md carries the same words.
const desugarSourceOffer =
    "Daybook's Android app includes desugar_jdk_libs (version 2.1.4), which is "
    'under the GNU General Public License version 2 with the Classpath '
    'Exception. For three years after each release of Daybook, Play, Inc. will '
    'give anyone who asks a complete machine-readable copy of the source code '
    'for the version of that library in that release, for no more than the '
    'cost of sending it. Write to bartbasi@gmail.com. The same source is at '
    'https://github.com/google/desugar_jdk_libs.';

const nativeLibraries = <NativeLibrary>[
  NativeLibrary(
    'zxing-cpp (barcode reading, through flutter_zxing)',
    apache,
    notices: [
      'Copyright Nu-book Inc., the ZXing authors, Axel Waggershauser and '
          'other contributors named in its source files.',
    ],
  ),
  NativeLibrary(
    'libzueci (through flutter_zxing)',
    bsd3,
    notices: ['Copyright (C) 2022 gitlost'],
  ),
  NativeLibrary(
    'zint (through flutter_zxing)',
    bsd3Zint,
    notices: [
      'Its built-in font (Steve Matteson) and parts of gs1.c are under the '
          'Apache License 2.0.',
      'Copyright (C) 2007-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2008-2023 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2008-2024 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2008-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2009-2022 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2009-2024 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2009-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2010-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2016-2022 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2018-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2019-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2020-2022 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2020-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2021-2022 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2021-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2022 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2023 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2023-2025 Robin Stuart <rstuart114@gmail.com>',
      'Copyright (C) 2024-2025 Antoine Merino <antoine.merino.dev@gmail.com>',
      'Copyright 2013 Steve Matteson',
      'Copyright Matthew Skala (2011); based on code by Norbert Schwarz (1986, 2011)',
      'Portions Copyright (C) 2004 Grandzebu',
      'Copyright (C) 2006 Kentaro Fukuchi <fukuchi@megaui.net>',
    ],
  ),
  NativeLibrary(
    'Parts of zxing-cpp, libzueci and zint',
    mit,
    notices: [
      'Copyright (c) 2008-2009 Bjoern Hoehrmann <bjoern@hoehrmann.de>',
      'Copyright (c) Project Nayuki. (MIT License)',
    ],
  ),
  NativeLibrary('AndroidX CameraX (through the camera plugin)', apache),
  NativeLibrary('AndroidX Core', apache),
  NativeLibrary('AndroidX Media (through the notification plugin)', apache),
  NativeLibrary('Gson (through the notification plugin)', apache),
  NativeLibrary('AndroidX Browser (through the link plugin)', apache),
  NativeLibrary('AndroidX Fragment (through the health plugin)', apache),
  NativeLibrary(
    'Health Connect client, androidx.health.connect (through the health '
    'plugin)',
    apache,
  ),
  NativeLibrary(
    'AndroidX Glance, WorkManager, DataStore and Room (through the widget '
    'plugin)',
    apache,
  ),
  NativeLibrary(
    'Guava, Dagger, Jakarta Inject, Jetpack Compose and the libraries they '
    'use',
    apache,
    notices: ['The notice of Jakarta Inject is shown under "$jakartaNotice".'],
  ),
  NativeLibrary(
    'Kotlin standard library and kotlinx.coroutines (through several plugins)',
    apache,
  ),
  // The AndroidX copy carries no copyright line: this one is the first line
  // of upstream protocolbuffers/protobuf's LICENSE.
  NativeLibrary(
    'Protocol Buffers (inside AndroidX Glance and the Health Connect client)',
    bsd3Protobuf,
    notices: ['Copyright 2008 Google Inc.  All rights reserved.'],
  ),
  // Named in the camera-core POM ("includes code from libyuv"). The notice
  // line is the first line of libyuv's LICENSE.
  NativeLibrary(
    "libyuv (inside CameraX's image code)",
    bsd3Libyuv,
    notices: [
      'Copyright 2011 The LibYuv Project Authors. All rights reserved.',
    ],
  ),
  NativeLibrary(
    'desugar_jdk_libs, com.android.tools (through the notification plugin)',
    gplJsr310,
    notices: [
      'Copyright (c) Oracle and/or its affiliates. All rights reserved.',
      'Copyright (c) 2007-2012, Stephen Colebourne & Michael Nascimento '
          'Santos',
      'Source: https://github.com/google/desugar_jdk_libs (version 2.1.4)',
      desugarSourceOffer,
    ],
  ),
];

/// The license texts, in the order they are shown: name and the assets that
/// hold the text. Each asset is a copy of a real file (see
/// docs/dependencies.md for where each came from).
const nativeLicenseTexts = <(String, List<String>)>[
  (apache, ['assets/licenses/apache-2.0.txt']),
  (bsd3, ['assets/licenses/bsd-3-clause.txt']),
  (
    bsd3Zint,
    ['assets/licenses/zint-license.txt', 'assets/licenses/zint-bsd.txt'],
  ),
  (bsd3Protobuf, ['assets/licenses/protobuf-bsd.txt']),
  (bsd3Libyuv, ['assets/licenses/libyuv-bsd.txt']),
  (bsd3Jsr310, ['assets/licenses/jsr310-bsd.txt']),
  (mit, ['assets/licenses/mit-hoehrmann.txt']),
  (gplClasspath, ['assets/licenses/gpl-2.0-classpath.txt']),
  (jakartaNotice, ['assets/licenses/jakarta-inject-notice.md']),
];
