// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

/// A library that is built into the app but that Flutter's license registry
/// does not know about: native code (through flutter_zxing) and Android
/// (Gradle) libraries pulled in by plugins. docs/dependencies.md lists where
/// each comes from.
class NativeLibrary {
  const NativeLibrary(this.name, this.license, {this.notice});

  final String name;

  /// The license's name. Its text is one of [nativeLicenseTexts].
  final String license;

  /// A copyright line, where the library's own files carry one.
  final String? notice;
}

const apache = 'Apache License 2.0';
const bsd3 = 'BSD 3-Clause License';
const gplClasspath =
    'GNU General Public License v2 with the Classpath Exception';

const nativeLibraries = <NativeLibrary>[
  NativeLibrary(
    'zxing-cpp (barcode reading, through flutter_zxing)',
    apache,
    notice:
        'Copyright Nu-book Inc., the ZXing authors, Axel Waggershauser and '
        'other contributors named in its source files.',
  ),
  NativeLibrary(
    'libzueci (through flutter_zxing)',
    bsd3,
    notice: 'Copyright (C) 2022 gitlost',
  ),
  NativeLibrary('zint (through flutter_zxing)', bsd3),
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
    'Kotlin standard library and kotlinx.coroutines (through several plugins)',
    apache,
  ),
  NativeLibrary(
    'desugar_jdk_libs, com.android.tools (through the notification plugin)',
    gplClasspath,
  ),
];

/// The license texts, in the order they are shown: name and the asset that
/// holds the text. Each asset is a copy of a real file (see
/// docs/dependencies.md for where each came from).
const nativeLicenseTexts = <(String, List<String>)>[
  (apache, ['assets/licenses/apache-2.0.txt']),
  (bsd3, ['assets/licenses/zint-license.txt', 'assets/licenses/zint-bsd.txt']),
  (gplClasspath, ['assets/licenses/gpl-2.0-classpath.txt']),
];
