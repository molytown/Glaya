package com.glaya.app

import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity is required — geolocator (and other plugins that
// request runtime permissions) cannot show the permission dialog under a
// plain FlutterActivity, so "Use Current Location" silently failed.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        capRefreshRate()
    }

    // Requests a ~60Hz display mode on high-refresh-rate panels (e.g. 120Hz
    // phones). Doubles the frame budget from ~8.3ms to ~16.7ms, which makes
    // scrolling noticeably smoother on devices that would otherwise vsync at
    // the panel maximum.
    @Suppress("DEPRECATION")
    private fun capRefreshRate() {
        val display = display ?: return
        val mode = display.supportedModes.firstOrNull {
            it.refreshRate in 55f..65f
        } ?: return
        window.attributes = window.attributes.apply {
            preferredDisplayModeId = mode.modeId
        }
    }
}
