// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Daybook's own channel to MainActivity.kt (Android only).
const _channel = MethodChannel('daybook/launch');

/// True once, if Android opened the app to show how it uses health data (the
/// "privacy" link in Health Connect's permission screen). Any error, and any
/// phone but Android, says false.
Future<bool> healthPrivacyRequested() async {
  if (defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _channel.invokeMethod<bool>('healthPrivacyRequested') ??
        false;
  } catch (_) {
    return false;
  }
}
