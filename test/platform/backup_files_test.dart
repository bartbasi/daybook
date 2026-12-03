// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:daybook/platform/backup_files.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

// The real picker class over a fake file_picker platform: what it asks of the
// plugin, in which order, and what it makes of each answer. No dialog, no
// channel, no file.

/// A file the test controls. It records every read of its bytes.
final class _FakeFile extends PlatformFile {
  _FakeFile(this.calls, {this.size = 10});

  final List<String> calls;
  final int? size;

  @override
  String get name => 'daybook.zip';

  @override
  Uri get uri => Uri.parse('content://fake/$name');

  @override
  get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => size;

  @override
  Future<int?> length() async {
    calls.add('length');
    return size;
  }

  @override
  Future<Uint8List> readAsBytes() async {
    calls.add('bytes');
    return Uint8List(size ?? 0);
  }

  @override
  Stream<Uint8List> readAsByteStream() => throw UnimplementedError();
}

/// Records each call of the plugin in order. Extends the Android class because
/// that is the one with `retrieveLostData`.
class _FakePicker extends FilePickerAndroid {
  final calls = <String>[];
  PlatformFile? file;
  Object? pickError;
  Object? lostError;
  Object? clearError;
  Uri? saved;
  Object? saveError;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    calls.add('save');
    if (saveError != null) throw saveError!;
    return saved;
  }

  @override
  Future<LostFilePickerResult?> retrieveLostData() async {
    calls.add('lost');
    if (lostError != null) throw lostError!;
    return null;
  }

  @override
  Future<void> clearTemporaryFiles() async {
    calls.add('clear');
    if (clearError != null) throw clearError!;
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    calls.add('pick');
    if (pickError != null) throw pickError!;
    return file;
  }
}

void main() {
  late FilePickerPlatform before;
  late _FakePicker fake;
  const files = PluginBackupFiles();

  setUp(() {
    before = FilePickerPlatform.instance;
    fake = _FakePicker();
    FilePickerPlatform.instance = fake;
  });
  tearDown(() => FilePickerPlatform.instance = before);

  group('tidy', () {
    test('asks for a lost pick, throws it away, then clears the temporary '
        'files', () async {
      await files.tidy();
      expect(fake.calls, ['lost', 'clear']);
    });

    test('an error from either step does not stop the other or reach the '
        'caller', () async {
      fake.lostError = StateError('lost');
      await files.tidy();
      expect(fake.calls, ['lost', 'clear']);
      fake.calls.clear();
      fake.lostError = null;
      fake.clearError = StateError('clear');
      await files.tidy();
      expect(fake.calls, ['lost', 'clear']);
    });
  });

  group('pick', () {
    test('tidies before it asks for a file', () async {
      fake.file = null;
      await files.pick(100);
      expect(fake.calls.take(3), ['lost', 'clear', 'pick']);
    });

    test('a picked file: the size is checked first, then the bytes are read, '
        'and the cache is cleared at the end', () async {
      final calls = fake.calls;
      fake.file = _FakeFile(calls, size: 50);
      final r = await files.pick(100);
      expect(r, isA<Picked>());
      expect((r as Picked).name, 'daybook.zip');
      expect(r.bytes, hasLength(50));
      expect(calls.sublist(calls.indexOf('pick')), [
        'pick',
        'length',
        'bytes',
        'clear',
      ]);
    });

    test('a file over the cap is refused without its bytes being read, and '
        'the cache is cleared', () async {
      final calls = fake.calls;
      fake.file = _FakeFile(calls, size: 101);
      expect(await files.pick(100), isA<PickTooLarge>());
      expect(calls, isNot(contains('bytes')));
      expect(calls.last, 'clear');
    });

    test('a file of exactly the cap is read', () async {
      fake.file = _FakeFile(fake.calls, size: 100);
      expect(await files.pick(100), isA<Picked>());
    });

    test('a cancelled pick is a cancel, and the cache is cleared', () async {
      fake.file = null;
      expect(await files.pick(100), isA<PickCancelled>());
      // The clear after the dialog, not only the one before it.
      expect(fake.calls.where((c) => c == 'clear'), hasLength(2));
      expect(fake.calls.last, 'clear');
    });

    test(
      'a size the phone cannot tell is a failure, nothing is read',
      () async {
        fake.file = _FakeFile(fake.calls, size: null);
        expect(await files.pick(100), isA<PickFailed>());
        expect(fake.calls, isNot(contains('bytes')));
        expect(fake.calls.last, 'clear');
      },
    );

    test(
      'an error from the plugin is a failure, and the cache is cleared',
      () async {
        fake.pickError = StateError('boom');
        expect(await files.pick(100), isA<PickFailed>());
        expect(fake.calls.last, 'clear');
      },
    );

    test('an error while clearing does not change the answer', () async {
      fake.file = _FakeFile(fake.calls, size: 5);
      fake.clearError = StateError('clear');
      expect(await files.pick(100), isA<Picked>());
    });
  });

  group('save', () {
    final bytes = Uint8List(3);

    test(
      'a saved file is named by its plain file name, never a path',
      () async {
        fake.saved = Uri.parse('file:///storage/emulated/0/Download/a.zip');
        final r = await files.save('a.zip', bytes);
        expect(r.outcome, SaveOutcome.saved);
        expect(r.where, 'a.zip');
      },
    );

    test(
      'an address the phone gives that is not a file name says nothing',
      () async {
        fake.saved = Uri.parse('content://com.android.providers/document/12');
        final r = await files.save('a.zip', bytes);
        expect(r.outcome, SaveOutcome.saved);
        expect(r.where, isNull);
      },
    );

    test('a cancelled dialog is a cancel and a failure is a failure', () async {
      fake.saved = null;
      expect((await files.save('a.zip', bytes)).outcome, SaveOutcome.cancelled);
      fake.saveError = StateError('boom');
      expect((await files.save('a.zip', bytes)).outcome, SaveOutcome.failed);
    });
  });
}
