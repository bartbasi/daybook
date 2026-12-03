// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../strings.dart';

/// Opens [uri] in the phone's browser (or the mail app for a mailto address).
/// If the phone cannot, says so in plain words and shows the address ([shown],
/// or the address itself) as text that can be copied.
Future<void> openLink(BuildContext context, Uri uri, {String? shown}) async {
  final opened = await AppScope.of(context).links.open(uri);
  if (opened || !context.mounted) return;
  final mail = uri.scheme == 'mailto';
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(mail ? S.linkFailedMail : S.linkFailedWeb),
          const SizedBox(height: 12),
          SelectableText(shown ?? (mail ? uri.path : uri.toString())),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.linkOk),
        ),
      ],
    ),
  );
}

/// A line of text that opens a web address when tapped, still showing the
/// address. At least 48 dp tall, and spoken as a link that opens the browser.
class LinkLine extends StatelessWidget {
  const LinkLine({
    super.key,
    required this.text,
    required this.uri,
    this.style,
  });

  final String text;
  final Uri uri;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      hint: S.aboutOpensBrowser,
      child: InkWell(
        onTap: () => openLink(context, uri),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              text,
              style: (style ?? const TextStyle()).copyWith(
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final _address = RegExp(r'https?://[^\s)]+');

/// A paragraph in which each web address is a link that opens the browser.
/// The text is shown exactly as given.
class LinkedText extends StatefulWidget {
  const LinkedText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  final _taps = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final text = widget.text;
    final spans = <InlineSpan>[];
    var from = 0;
    for (final m in _address.allMatches(text)) {
      if (m.start > from) {
        spans.add(TextSpan(text: text.substring(from, m.start)));
      }
      final address = m.group(0)!;
      final tap = TapGestureRecognizer()
        ..onTap = () => openLink(context, Uri.parse(address));
      _taps.add(tap);
      spans.add(
        TextSpan(
          text: address,
          recognizer: tap,
          style: const TextStyle(decoration: TextDecoration.underline),
        ),
      );
      from = m.end;
    }
    if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
    return Text.rich(TextSpan(children: spans), style: widget.style);
  }
}
