// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../strings.dart';

// Health Connect asks every app for a screen that says how the app uses health
// data. On Android that screen is a small native activity (PrivacyActivity.kt)
// that says the same words. This is the in-app copy, for the Settings row. It
// is plain text, so it needs no network.

class HealthPrivacyScreen extends StatelessWidget {
  const HealthPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(S.healthPrivacyTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Text(
            defaultTargetPlatform == TargetPlatform.iOS
                ? S.healthPrivacyTextApple
                : S.healthPrivacyText,
          ),
        ),
      ),
    );
  }
}
