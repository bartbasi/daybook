package io.github.bartbasi.daybook

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity, not FlutterActivity: the health plugin asks for
// Health Connect permission through registerForActivityResult, which needs it.
//
// Health Connect opens the app with one of two actions to show how the app
// uses health data. The app answers with its own plain screen (no web page).
// Dart asks here, once, whether it was opened that way.
class MainActivity : FlutterFragmentActivity() {

    private var privacyRequested = false

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        note(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        note(intent)
    }

    private fun note(intent: Intent?) {
        val action = intent?.action
        if (action == "androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" ||
            action == "android.intent.action.VIEW_PERMISSION_USAGE"
        ) {
            privacyRequested = true
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "daybook/launch")
            .setMethodCallHandler { call, result ->
                if (call.method == "healthPrivacyRequested") {
                    val asked = privacyRequested
                    privacyRequested = false
                    result.success(asked)
                } else {
                    result.notImplemented()
                }
            }
    }
}
