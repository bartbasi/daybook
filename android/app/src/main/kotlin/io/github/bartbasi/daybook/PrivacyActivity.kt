// Daybook. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.

package io.github.bartbasi.daybook

import android.app.Activity
import android.os.Bundle
import android.widget.ScrollView
import android.widget.TextView

// Health Connect opens this to show how Daybook uses health data. It shows the
// text and nothing else: no Flutter engine, no database, no network. The words
// are in res/values/strings.xml, and a test checks that they match the in-app
// copy in lib/strings.dart.
class PrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        title = getString(R.string.health_privacy_title)
        val pad = (16 * resources.displayMetrics.density).toInt()
        val text = TextView(this)
        text.text = getString(R.string.health_privacy_text)
        text.textSize = 16f
        text.setPadding(pad, pad, pad, pad)
        val scroll = ScrollView(this)
        scroll.fitsSystemWindows = true
        scroll.addView(text)
        setContentView(scroll)
    }
}
