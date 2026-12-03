// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/material.dart';

// Health Connect asks every app for a screen that says how the app uses health
// data. This is that screen. It is plain text, so it needs no network. The
// words are here, not in strings.dart, only so that this task stays out of
// that file; task 7.2 may move them.

const healthPrivacyTitle = 'Your health data';

const healthPrivacyText =
    'Health sync is off until you turn it on in Settings. When it is on, '
    'Daybook reads your weigh-ins and workouts from Health Connect and keeps '
    'them on this phone, in Daybook\'s own database.\n\n'
    'Daybook only reads. It never writes anything to Health Connect.\n\n'
    'Nothing is sent anywhere else. Daybook has no accounts, no ads and no '
    'tracking.\n\n'
    'You can turn sync off in Settings at any time. Entries already read stay '
    'in Daybook until you delete them. You can also take away Daybook\'s '
    'access in Health Connect.';

class HealthPrivacyScreen extends StatelessWidget {
  const HealthPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(healthPrivacyTitle)),
      body: const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Text(healthPrivacyText),
        ),
      ),
    );
  }
}
