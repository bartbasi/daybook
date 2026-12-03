// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker/file_picker.dart';

/// How a save ended.
enum SaveOutcome { saved, cancelled, failed }

/// The result of [BackupFiles.save]. [where] is the plain name of the file the
/// phone saved, or null when it did not give one (never a path or an address).
class SaveResult {
  const SaveResult(this.outcome, [this.where]);

  final SaveOutcome outcome;
  final String? where;
}

/// The result of [BackupFiles.pick].
sealed class PickResult {
  const PickResult();
}

class Picked extends PickResult {
  const Picked(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

class PickCancelled extends PickResult {
  const PickCancelled();
}

/// The file is bigger than the cap. Its bytes were not read.
class PickTooLarge extends PickResult {
  const PickTooLarge();
}

class PickFailed extends PickResult {
  const PickFailed();
}

/// The phone's own save dialog and file picker, for Export and Import. No
/// storage permission is involved: the system shows the dialogs and hands back
/// only what the user chose. Nothing here touches the network. A test passes a
/// fake.
abstract class BackupFiles {
  const BackupFiles();

  /// Asks the phone to save [bytes] as a file, suggesting [name].
  Future<SaveResult> save(String name, Uint8List bytes);

  /// Lets the user pick a file. The size the phone reports is checked against
  /// [maxBytes] before any bytes are read.
  Future<PickResult> pick(int maxBytes);

  /// Throws away what an earlier pick left on the phone (see
  /// [PluginBackupFiles.tidy]). Never throws.
  Future<void> tidy();
}

/// The real thing, with file_picker. Errors never carry text from the file.
class PluginBackupFiles extends BackupFiles {
  const PluginBackupFiles();

  @override
  Future<SaveResult> save(String name, Uint8List bytes) async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'application/zip',
      );
      if (uri == null) return const SaveResult(SaveOutcome.cancelled);
      // Only the file name: a full path is long and tells the user nothing.
      return SaveResult(
        SaveOutcome.saved,
        uri.scheme == 'file' && uri.pathSegments.isNotEmpty
            ? uri.pathSegments.last
            : null,
      );
    } catch (_) {
      return const SaveResult(SaveOutcome.failed);
    }
  }

  /// A pick that was cut off (the activity or the app was killed while the
  /// picker was open) leaves a copy of the file in the app's cache and a record
  /// of its name and place until [FilePickerAndroid.retrieveLostData] is
  /// called. Asking for it and throwing the answer away, then clearing the
  /// temporary files, leaves nothing of a backup on the phone. Only Android
  /// has a lost pick, so the others only clear. Errors are swallowed: this is
  /// housekeeping.
  @override
  Future<void> tidy() async {
    try {
      final platform = FilePickerPlatform.instance;
      if (platform is FilePickerAndroid) await platform.retrieveLostData();
    } catch (_) {}
    try {
      await FilePicker.clearTemporaryFiles();
    } catch (_) {}
  }

  @override
  Future<PickResult> pick(int maxBytes) async {
    await tidy();
    try {
      final file = await FilePicker.pickFile();
      if (file == null) return const PickCancelled();
      final size = await file.length();
      if (size == null) return const PickFailed();
      if (size > maxBytes) return const PickTooLarge();
      return Picked(file.name, await file.readAsBytes());
    } catch (_) {
      return const PickFailed();
    } finally {
      // The plugin copies a picked file into the app's cache folder (Android)
      // or temporary folder (iPhone). The backup must not stay there.
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (_) {}
    }
  }
}
