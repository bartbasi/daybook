// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:url_launcher/url_launcher.dart';

/// Hands a link to the phone: the browser for a web address, the mail app for
/// a mailto address. Opening a link is the user's own act, in their own
/// browser or mail app. Daybook itself makes no network call for it. A test
/// passes a fake.
abstract class LinkOpener {
  const LinkOpener();

  /// True if the phone opened [uri], false if nothing on it could.
  Future<bool> open(Uri uri);
}

/// The real thing, with url_launcher. It calls the launcher straight away and
/// reads the answer, instead of asking first whether the link can be opened,
/// so no query entry is needed in the Android manifest or the iOS Info.plist.
/// Any error counts as "could not open". Nothing is logged.
class PluginLinkOpener extends LinkOpener {
  const PluginLinkOpener();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
