# Dependencies

Every package Daybook uses, with its license. Daybook is GPL-3.0 with additional terms (see NOTICE). MIT, BSD and Apache 2.0 are all compatible with GPL-3.0.

Licenses were read from each package's LICENSE file in the pub cache on 2026-11-08. Update this file whenever `pubspec.yaml` changes.

## Shipped in the app

Direct dependencies:

| Package | Version | License | Why |
|---|---|---|---|
| flutter (SDK) | 3.47.7 | BSD-3-Clause | App framework |
| drift | 2.35.3 | MIT | Local database, migrations |
| drift_flutter | 0.3.1 | MIT | Opens the drift database on the device |
| sqlite3 | 3.9.1 | MIT | SQLite bindings; also reads the bundled USDA database |
| path_provider | 2.1.6 | BSD-3-Clause | Finds the app's private folder |
| path | 1.9.1 | BSD-3-Clause | File path joins |
| http | 1.6.0 | BSD-3-Clause | Open Food Facts barcode lookup (the only network call) |
| archive | 4.6.0 | MIT | Zip file for export and import |
| home_widget | 0.10.0 | BSD-3-Clause | Passes the last weight to the home-screen widget and reports a tap on it |
| flutter_zxing | 3.1.1 | MIT | Reads barcodes from the camera, on the phone (the zxing-cpp code is compiled into the app) |
| flutter_local_notifications | 23.0.1 | BSD-3-Clause | The "Rest done" notification, only after the user taps "Alert me when rest ends" |
| timezone | 0.11.2 | BSD-2-Clause | The time of a scheduled notification (UTC only; its time zone database is never loaded) |
| health | 13.3.2 | MIT | Reads weigh-ins and workouts from Health Connect (Android) and Apple Health (iPhone), only when the user turns sync on. It only reads: Daybook never writes to the health store |
| file_picker | 13.3.3 | MIT | The phone's own save dialog for Export and file picker for Import (`lib/platform/backup_files.dart`). No storage permission is added |
| url_launcher | 6.3.3 | BSD-3-Clause | Opens a link in the phone's browser or mail app, only when the user taps one in About or an exercise's credit (`lib/platform/link_opener.dart`). No permission is added |

SQLite itself is public domain.

Pulled in by the packages above:

| Package | License |
|---|---|
| args, async, characters, code_assets, collection, convert, crypto, ffi, file, glob, hooks, http_parser, jni, jni_flutter, jni_util, logging, meta, native_toolchain_c, objective_c, package_config, path_provider_android, path_provider_foundation, path_provider_linux, path_provider_platform_interface, path_provider_windows, platform, plugin_platform_interface, pub_semver, record_use, source_span, stack_trace, stream_channel, string_scanner, term_glyph, typed_data, vector_math, web, xdg_directories | BSD-3-Clause |
| camera 0.12.2, camera_android_camerax 0.7.6+1, camera_avfoundation 0.11.1, camera_platform_interface 2.15.0, camera_web 0.3.6, cross_file 0.3.5+5, file_selector_linux 0.9.4+1, file_selector_macos 0.9.5+2, file_selector_platform_interface 2.7.0, file_selector_windows 0.9.3+6, flutter_plugin_android_lifecycle 2.0.35, flutter_web_plugins (Flutter SDK), image_picker_for_web 3.1.1, image_picker_linux 0.2.2, image_picker_macos 0.2.2+1, image_picker_platform_interface 2.11.2, image_picker_windows 0.2.2 | BSD-3-Clause |
| image_picker 1.2.4, image_picker_android 0.8.13+25, image_picker_ios 0.8.13+15 | BSD-3-Clause and Apache-2.0 (both texts are in their LICENSE files) |
| image 4.12.0 | MIT |
| posix, sqlcipher_flutter_libs, sqlite3_flutter_libs, yaml | MIT |
| material_color_utilities, clock 1.1.3 (pulled in by flutter_local_notifications, which calls it at run time) | Apache-2.0 |
| flutter_local_notifications_platform_interface 13.0.0, flutter_local_notifications_linux 9.0.0, flutter_local_notifications_web 2.0.0, flutter_local_notifications_windows 4.0.1 | BSD-3-Clause |
| carp_serializable 3.0.2, uuid 4.6.0 (pulled in by health) | MIT |
| android_file_picker 2.2.2, file_picker_darwin 2.5.2, file_picker_platform_interface 4.3.0, file_picker_linux 2.0.5, file_picker_web 4.2.2, windows_file_picker 2.0.2 (pulled in by file_picker) | MIT |
| device_info_plus 13.3.0, device_info_plus_platform_interface 8.1.0, intl 0.20.3, ffi_leak_tracker 0.1.2, win32 6.4.0, win32_registry 3.0.3 (pulled in by health) | BSD-3-Clause |
| petitparser 7.1.0, xml 7.1.0 | MIT |
| url_launcher_android 6.3.35, url_launcher_ios 6.4.2, url_launcher_linux 3.2.3, url_launcher_macos 3.2.6, url_launcher_platform_interface 2.3.2, url_launcher_web 2.4.3, url_launcher_windows 3.1.6 (pulled in by url_launcher) | BSD-3-Clause |
| dbus 0.8.0 | MPL-2.0 (compatible with GPL-3.0; used only by flutter_local_notifications_linux, so it is not in the Android or iPhone app) |
| sky_engine (Flutter engine) | BSD-3-Clause for Flutter, plus the permissive licenses of its bundled parts |

home_widget adds no other Dart package (it uses path_provider and path_provider_foundation, listed above). Its Android side uses androidx.glance:glance-appwidget 1.2.0, androidx.core, androidx.work and kotlinx-coroutines-android, all Apache-2.0. androidx.datastore comes in through Glance (home_widget's Kotlin code imports it), also Apache-2.0. androidx.room comes in through WorkManager, also Apache-2.0. Its LICENSE in the pub cache is BSD-3-Clause (Anton Borries), and its own Android manifest declares no permissions. androidx.work (a dependency of home_widget) adds four to the merged manifest: WAKE_LOCK, ACCESS_NETWORK_STATE, RECEIVE_BOOT_COMPLETED and FOREGROUND_SERVICE. The app manifest removes all four with `tools:node="remove"`, because WorkManager is only used by home_widget's background callbacks, which Daybook does not use.

flutter_local_notifications makes the one "Rest done" notification (`lib/platform/rest_alert.dart`). Its Dart packages are listed above; the Linux, web and Windows ones are never built into the Android or iPhone app. Its Android side (its `android/build.gradle.kts`) uses androidx.core 1.19.0 and androidx.media 1.1.0 (Apache-2.0) and Gson 2.12.0 (Apache-2.0; the plugin's README does not state it, it is Gson's published license), and needs core library desugaring, which adds `com.android.tools:desugar_jdk_libs` 2.1.4 to the Android build. License of desugar_jdk_libs: GPL-2.0 with the Classpath Exception, read on 2026-11-17 from its POM on Google's Maven repository ("GNU General Public License, version 2, with the Classpath Exception"). It may be combined with GPL-3.0 code. The License page in About (task 8.3) must carry its notice. The plugin's own Android manifest declares `POST_NOTIFICATIONS` and `VIBRATE`. The app manifest keeps `POST_NOTIFICATIONS`, removes `VIBRATE` with `tools:node="remove"`, declares no exact alarm permission and no boot receiver, and adds the plugin's `ScheduledNotificationReceiver`. On iOS the plugin uses only Apple's UserNotifications framework, and Daybook sets it up with every permission request switched off. `timezone` is used for its `UTC` location only, so its time zone database is not loaded.

flutter_zxing decodes on the phone: zxing-cpp is compiled into the app (Android through CMake and the NDK, iOS from the sources in the package). In the 3.1.1 archive the zxing-cpp files carry Apache-2.0 notices, the bundled libzueci is BSD-3-Clause, and the bundled zint barcode library has its own BSD-style license (its LICENSE file, which asks that the names of its authors are kept). It uses no Google Play services, no ML Kit and no network call in the way Daybook uses it. Its network functions, `readBarcodeImageUrl`, `readBarcodesImageUrl`, `zxingReadBarcodeImageUrl` and `zxingReadBarcodesImageUrl`, are never called, and `test/guards_test.dart` fails if any name with `ImageUrl` in it appears in `lib/`. The camera plugin's Android side uses AndroidX CameraX (Apache-2.0). `camera`, `image` and `image_picker` come in only because flutter_zxing needs them; Daybook uses none of them directly. It never records sound, takes no photo and picks nothing from the gallery. The camera plugin adds `RECORD_AUDIO` and `WRITE_EXTERNAL_STORAGE` (with `maxSdkVersion` 28) to the merged Android manifest. No package declares `READ_EXTERNAL_STORAGE`: the manifest merger adds it as an implied permission because camera_android_camerax declares `WRITE_EXTERNAL_STORAGE`. The app manifest removes all three with `tools:node="remove"`. Only `CAMERA` stays. image_picker also adds a service that asks Google Play services to install a photo picker; the app manifest removes it, because Daybook never picks photos. The camera is asked for when the scan screen first opens.

home_widget's iOS side imports only Apple frameworks (AppIntents, Intents, UIKit, WidgetKit) and Flutter. The iPhone widget itself (`ios/WeightWidget/`) uses only WidgetKit and SwiftUI, which are part of iOS.

health (13.3.2, read from its files in the pub cache) is the only code that talks to Health Connect and Apple Health (`lib/platform/health_sync.dart`). It is never called while sync is off, which is the default. Its Dart code makes no network call and its Android and iOS code uses no network class (no URL, socket or HTTP library). It starts no service. Its own Android manifest declares nothing: no permission, no service, no receiver. The permissions come from Daybook's manifest and are all READ permissions (weight, exercise, distance, total calories burned, and steps, which the plugin counts for every session it reads); no WRITE permission is declared and Daybook never asks for one. On iOS the plugin passes an empty "write" list when only reading, and Daybook never gives it a type to write. On its first query after sync is turned on, the plugin uses `device_info_plus` to read a device id (`Build.ID` on Android, `identifierForVendor` on iPhone). The value is held in memory only and is not attached to any row Daybook stores. `device_info_plus` also reads the device name, system build fields, and disk and memory sizes on Android, and disk sizes on iPhone; all of it is discarded. Nothing leaves the app. On Android the plugin writes the type of data and the time range of each read, and error stack traces, to the system log (logcat); Daybook's own code logs nothing from the health store. Its Android side (its `android/build.gradle`) uses `androidx.health.connect:connect-client` 1.2.0-alpha02 (an alpha library; its license is to be confirmed from its POM at the first build), `androidx.fragment:fragment-ktx` 1.8.9, the `androidx.compose:compose-bom` 2025.09.00 platform (only a version constraint: Compose itself is not pulled in) and `org.jetbrains.kotlin:kotlin-stdlib-jdk7` 2.2.10. All are published by Google or JetBrains under Apache-2.0; the build file itself does not state it, so this is unconfirmed until the first CI build lists them. The `connect-client` manifest was not available to read here, so whether it adds a permission or a query is unconfirmed; the CI check of `tools/allowed_permissions.txt` fails on any difference. The plugin needs Android minSdk 26 and iOS 15. `win32`, `win32_registry` and `ffi_leak_tracker` are for Windows and are not built into the phone apps.

file_picker (13.3.3) and the packages it pulls in were read from their files in the pub cache. The only Android manifest among them is android_file_picker's: it declares four `<queries>` intents (GET_CONTENT, OPEN_DOCUMENT, OPEN_DOCUMENT_TREE, CREATE_DOCUMENT) and no permission, so the built APK's permission list does not change. The Dart, Kotlin and Swift code has no network code and no analytics (searched for HttpClient, package:http, sockets and analytics: none). Saving goes through the system's CREATE_DOCUMENT dialog and picking through the system picker. On Android the plugin copies a picked file into `cacheDir/file_picker` and on iPhone into the temporary folder; `PluginBackupFiles.pick` calls `FilePicker.clearTemporaryFiles()` after every pick, whatever happens, so the backup does not stay there. Its Linux, web and Windows parts are never built into the Android or iPhone app. cross_file stays at 0.3.5+5 (already used by camera and image_picker); the plan expected 0.4.0, which file_picker 13.3.3 does not need.

url_launcher (6.3.3) and the seven packages it pulls in were read from their files in the pub cache on 2026-12-03. Every LICENSE file is BSD-3-Clause (Copyright 2013 The Flutter Authors). Its Dart code makes no network call and collects nothing. Its Android manifest (url_launcher_android) declares one activity, `WebViewActivity` (not exported, used only for an in-app web view that Daybook never asks for) and no permission, so `tools/allowed_permissions.txt` does not change. Its iPhone code only calls the system's `openURL`. The Android side uses androidx.core 1.17.0, androidx.annotation 1.10.0 and androidx.browser:browser 1.9.0 (Apache-2.0; the build file does not state it, so this is unconfirmed until the first CI build lists them). `lib/platform/link_opener.dart` calls `launchUrl` with `LaunchMode.externalApplication` and reads the true or false answer. It never calls `canLaunchUrl`, so neither `<queries>` entries in the Android manifest nor `LSApplicationQueriesSchemes` in Info.plist are needed: on Android `launchUrl` starts the VIEW intent and reports false when no app answers, and on iOS it calls `open` and reports false the same way. url_launcher_web, _linux, _macos and _windows are not built into the phone apps.

Flutter's `LicenseRegistry` collects the notices of the Dart packages and the Flutter engine only. It does not see native code that is compiled into the app.

**The License page (task 8.3)** shows NOTICE and the GPL v3 text from the files LICENSE and NOTICE (shipped as assets), the notices of the Dart packages from Flutter's `LicenseRegistry`, and, by hand, the libraries that registry does not see (`lib/screens/more/native_licenses.dart`): zxing-cpp (Apache-2.0), libzueci and zint (BSD-3-Clause), AndroidX CameraX, core, media, browser, fragment, Glance, WorkManager, DataStore and Room, the Health Connect client, Gson, the Kotlin standard library and kotlinx.coroutines (all Apache-2.0), and desugar_jdk_libs (GPL-2.0 with the Classpath Exception). The license texts in `assets/licenses/` are copies of real files, not written from memory: `apache-2.0.txt` is the LICENSE of the clock package 1.1.3 (the standard Apache-2.0 text); `zint-license.txt` is `src/zxing/zint/LICENSE` of flutter_zxing 3.1.1; `zint-bsd.txt` is the BSD-3-Clause header comment of `src/zxing/zint/backend/common.h` in the same package (the same text heads every zint source file; libzueci's own files say only "SPDX-License-Identifier: BSD-3-Clause" and "Copyright (C) 2022 gitlost", so its text is shown with zint's); `gpl-2.0-classpath.txt` is `legal/java.base/LICENSE` of the OpenJDK 17 (Eclipse Adoptium) on the build machine, the GPL v2 text with the Classpath Exception, because no copy of desugar_jdk_libs's own license text is on this machine (desugar_jdk_libs is built from OpenJDK sources; this is to be confirmed). zxing-cpp has no LICENSE file in the flutter_zxing archive, only Apache-2.0 notices in its source files, so the Apache text and the copyright holders named in those files are shown. The Gradle-side libraries are named from this file; their own license texts are not on this machine, so the standard Apache-2.0 text is shown for them.

## Build and test only (not shipped)

| Package or tool | License | Why |
|---|---|---|
| drift_dev | MIT | Generates database code and schema snapshots |
| build_runner | BSD-3-Clause | Runs code generation |
| flutter_test (SDK) | BSD-3-Clause | Tests |
| integration_test (SDK) | BSD-3-Clause | Part of the Flutter SDK. Runs the app on the Android emulator and iOS simulator in CI |
| flutter_lints | BSD-3-Clause | Lint rules |
| Python 3 standard library | PSF-2.0 | `tools/build_food_db.py` builds the USDA asset; `tools/build_exercise_data.py` and `tools/build_met_table.py` build the exercise and MET assets |
| pdftotext (Xpdf 4.00 as shipped with Git for Windows; poppler-utils on Linux) | GPL (version 2 or later) | Used by `tools/build_met_table.py` to read the Compendium PDF. A build tool only: it is run by hand when the asset is rebuilt and is not part of the app |
| actions/checkout, actions/setup-java, actions/upload-artifact | MIT | GitHub Actions CI |
| subosito/flutter-action | MIT | Installs Flutter in CI |
| flutter_driver (SDK), fuchsia_remote_debug_protocol (SDK), process, sync_http (pulled in by integration_test) | BSD-3-Clause | Dev only |
| webdriver (pulled in by integration_test) | Apache-2.0 | Dev only |
| reactivecircus/android-emulator-runner | Apache-2.0 | Android emulator for the integration test job in CI |
| xcodeproj (Ruby gem, comes with CocoaPods on GitHub's macOS runners) and Ruby | MIT (xcodeproj); Ruby license or BSD-2-Clause (Ruby) | `tools/ios/add_widget_target.rb` adds the iPhone widget target to the Xcode project. Run by hand in CI only |

## Data

Data is not code and keeps its own license. See [data-sources.md](data-sources.md).
