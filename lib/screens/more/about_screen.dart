// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../app_info.dart';
import '../../strings.dart';
import '../links.dart';
import 'license_screen.dart';

// The credit texts below are copied exactly from the "About screen text"
// blocks in docs/data-sources.md. test/screens/about_screen_test.dart reads
// that file and fails if any of them differs by even one character.

const creditUsda =
    'Food data from USDA FoodData Central (U.S. Department of '
    'Agriculture, Agricultural Research Service, fdc.nal.usda.gov). '
    'Public domain (CC0 1.0).';

const creditOpenFoodFacts =
    'Barcode product data from Open Food Facts '
    '(https://openfoodfacts.org), made available under the Open '
    'Database License (ODbL) v1.0 '
    '(https://opendatacommons.org/licenses/odbl/1-0/). Individual '
    'contents under the Database Contents License (DbCL) v1.0.';

const creditWger =
    'Exercise data from the wger project (https://wger.de), by wger.de '
    'contributors, licensed under Creative Commons (CC BY-SA 4.0, CC '
    'BY-SA 3.0 and CC0; see each exercise for author and license). '
    'Descriptions were changed from HTML to plain text.';

const creditCompendium =
    'MET values from the 2024 Adult Compendium of Physical Activities '
    '(https://pacompendium.com). Herrmann SD, Willis EA, Ainsworth BE, '
    'Barreira TV, Hastert M, Kracht CL, Schuna JM Jr, Cai Z, Quan M, '
    'Tudor-Locke C, Whitt-Glover MC, Jacobs DR Jr. 2024 Adult '
    'Compendium of Physical Activities: A third update of the energy '
    'costs of human activities. J Sport Health Sci. 2024;13(1):6-12. '
    'doi:10.1016/j.jshs.2023.10.010.';

/// The only place the app mentions Buy Me a Coffee (a test checks).
const _coffeeUrl = 'https://buymeacoffee.com/playinc';

/// The one email the feedback row opens: the address and the subject, and
/// nothing else. No body, no device details, no data.
Uri feedbackUri() => Uri.parse(
  'mailto:$feedbackEmail?subject='
  '${Uri.encodeComponent(S.aboutFeedbackSubject(appName, appVersion))}',
);

/// The two lines of the author notice, read from the NOTICE file so they
/// are the file's words. Null for a line that is not there.
({String? designed, String? copyright}) noticeLines(String notice) {
  String? find(String start) {
    for (final line in notice.replaceAll('\r\n', '\n').split('\n')) {
      if (line.startsWith(start)) return line;
    }
    return null;
  }

  return (
    designed: find('Designed and written by'),
    copyright: find('Copyright '),
  );
}

/// Version, feedback, source, license, data credits and the Buy Me a Coffee
/// row (about.html frames 1 and 2). Opening a link is the user's own act in
/// their browser or mail app: this screen makes no network call.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<String> _notice = rootBundle.loadString('NOTICE');

  Widget _row(
    BuildContext context, {
    required String title,
    required String sub,
    required String spoken,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return Semantics(
      hint: spoken,
      child: ListTile(
        minTileHeight: 56,
        title: Text(title),
        subtitle: Text(sub),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    ),
  );

  Widget _credit(BuildContext context, String label, String text) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(context, label),
      LinkedText(text, style: Theme.of(context).textTheme.bodyMedium),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text(S.aboutTitle)),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(appName, style: theme.textTheme.headlineSmall),
                  ),
                  Text(S.aboutVersion(appVersion)),
                  FutureBuilder<String>(
                    future: _notice,
                    builder: (context, snap) {
                      final lines = noticeLines(snap.data ?? '');
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (lines.designed != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(lines.designed!),
                            ),
                          if (lines.copyright != null) Text(lines.copyright!),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            _row(
              context,
              title: S.aboutFeedback,
              sub: S.aboutFeedbackSub(feedbackEmail),
              spoken: S.aboutOpensEmail,
              onTap: () =>
                  openLink(context, feedbackUri(), shown: feedbackEmail),
            ),
            _row(
              context,
              title: S.aboutSource,
              sub: sourceUrl.replaceFirst('https://', ''),
              spoken: S.aboutOpensBrowser,
              onTap: () => openLink(context, Uri.parse(sourceUrl)),
            ),
            _row(
              context,
              title: S.aboutLicense,
              sub: S.aboutLicenseSub,
              spoken: S.aboutOpensLicense,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const LicenseScreen()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(S.aboutNoData, style: theme.textTheme.titleSmall),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(S.aboutNoDataMore),
            ),
            _label(context, S.aboutCredits),
            _credit(context, S.aboutFood, creditUsda),
            _credit(context, S.aboutBarcode, creditOpenFoodFacts),
            _credit(context, S.aboutExercise, creditWger),
            _credit(context, S.aboutCalories, creditCompendium),
            const SizedBox(height: 16),
            _row(
              context,
              title: S.aboutCoffee,
              sub: S.aboutCoffeeSub,
              spoken: S.aboutOpensBrowser,
              onTap: () => openLink(context, Uri.parse(_coffeeUrl)),
            ),
          ],
        ),
      ),
    );
  }
}
