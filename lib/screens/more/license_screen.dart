// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../strings.dart';
import 'native_licenses.dart';

/// NOTICE, the GNU GPL v3 text (both shipped as assets and shown word for
/// word), then the licenses of the libraries inside the app: the Dart
/// packages from Flutter's own license registry, the same data
/// `showLicensePage` uses, and the native and Android libraries the registry
/// does not collect (native_licenses.dart). Everything is read from assets or
/// from the registry: nothing here touches the network. The list is built
/// lazily, one paragraph at a time, because the texts are long.
class LicenseScreen extends StatefulWidget {
  const LicenseScreen({super.key});

  @override
  State<LicenseScreen> createState() => _LicenseScreenState();
}

/// The app's own package name (`name:` in pubspec.yaml).
const _ownPackage = 'daybook';

enum _Kind { heading, subheading, text }

class _Item {
  const _Item(this.kind, this.text, {this.indent = 0, this.centered = false});

  final _Kind kind;
  final String text;
  final int indent;
  final bool centered;
}

/// A paragraph with its hard line breaks removed where the line is full, so
/// it wraps to the screen. Only line breaks and the spaces around them change:
/// the words are the file's words. A lettered item such as "(b)" always starts
/// its own line, and an indented block (the sample notices in the GPL's "How
/// to Apply") keeps its lines.
String _reflow(String paragraph) {
  final lines = paragraph.split('\n');
  final block =
      lines.first.startsWith('    ') &&
      !RegExp(r'^\s+[a-z]\) ').hasMatch(lines.first);
  final out = StringBuffer(lines.first.trimRight());
  for (var i = 1; i < lines.length; i++) {
    final item = RegExp(r'^\([a-zA-Z0-9]\)').hasMatch(lines[i].trim());
    if (!block && !item && lines[i - 1].trim().length >= 55) {
      out.write(' ${lines[i].trim()}');
    } else {
      out.write('\n${lines[i].trimRight()}');
    }
  }
  return out.toString();
}

List<_Item> _paragraphs(String text) => [
  for (final p in text.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n')))
    if (p.trim().isNotEmpty) _Item(_Kind.text, _reflow(p)),
];

class _LicenseScreenState extends State<LicenseScreen> {
  late final Future<List<_Item>> _items = _load();

  static Future<String> _asset(String path) => rootBundle.loadString(path);

  Future<List<_Item>> _load() async {
    final notice = await _asset('NOTICE');
    final gpl = await _asset('LICENSE');
    final items = <_Item>[
      ..._paragraphs(notice),
      const _Item(_Kind.heading, S.licenseGpl),
      ..._paragraphs(gpl),
      const _Item(_Kind.heading, S.licensePackages),
    ];
    final entries = <LicenseEntry>[];
    try {
      await for (final e in LicenseRegistry.licenses) {
        entries.add(e);
      }
    } catch (_) {
      // Show what was read.
    }
    // Flutter's tool also collects the app's own LICENSE under its package
    // name; it is shown above, once.
    entries.removeWhere((e) => e.packages.contains(_ownPackage));
    String key(LicenseEntry e) => e.packages.join(', ').toLowerCase();
    entries.sort((a, b) => key(a).compareTo(key(b)));
    var done = 0;
    for (final e in entries) {
      // The registry holds well over a megabyte of text: let the spinner
      // move between entries.
      if (++done % 24 == 0) await Future<void>.delayed(Duration.zero);
      items.add(_Item(_Kind.subheading, e.packages.join(', ')));
      for (final p in e.paragraphs) {
        items.add(
          _Item(
            _Kind.text,
            p.text,
            indent: p.indent < 0 ? 0 : p.indent,
            centered: p.indent == LicenseParagraph.centeredIndent,
          ),
        );
      }
    }
    items.add(const _Item(_Kind.heading, S.licenseBuiltIn));
    items.add(const _Item(_Kind.text, S.licenseBuiltInNote));
    for (final lib in nativeLibraries) {
      items.add(_Item(_Kind.subheading, lib.name));
      items.add(_Item(_Kind.text, S.licenseOf(lib.license)));
      for (final n in lib.notices) {
        items.add(_Item(_Kind.text, n));
      }
    }
    items.add(const _Item(_Kind.heading, S.licenseTexts));
    for (final (name, assets) in nativeLicenseTexts) {
      items.add(_Item(_Kind.subheading, name));
      for (final a in assets) {
        items.addAll(_paragraphs(await _asset(a)));
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.licenseTitle)),
      body: ContentWidth(
        child: FutureBuilder<List<_Item>>(
          future: _items,
          builder: (context, snap) {
            if (snap.hasError) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text(S.licenseFailed),
              );
            }
            final items = snap.data;
            if (items == null) {
              return Center(
                child: Semantics(
                  label: S.licenseLoading,
                  child: const CircularProgressIndicator(),
                ),
              );
            }
            final theme = Theme.of(context);
            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                switch (item.kind) {
                  case _Kind.heading:
                    return Padding(
                      padding: const EdgeInsets.only(top: 28, bottom: 8),
                      child: Semantics(
                        header: true,
                        child: Text(
                          item.text,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                    );
                  case _Kind.subheading:
                    return Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 4),
                      child: Semantics(
                        header: true,
                        child: Text(
                          item.text,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    );
                  case _Kind.text:
                    return Padding(
                      padding: EdgeInsetsDirectional.only(
                        top: 6,
                        start: item.indent * 8.0,
                      ),
                      child: Text(
                        item.text,
                        textAlign: item.centered ? TextAlign.center : null,
                        style: theme.textTheme.bodySmall,
                      ),
                    );
                }
              },
            );
          },
        ),
      ),
    );
  }
}
