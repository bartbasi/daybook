package io.github.bartbasi.daybook

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity, not FlutterActivity: the health plugin asks for
// Health Connect permission through registerForActivityResult, which needs it.
class MainActivity : FlutterFragmentActivity()
