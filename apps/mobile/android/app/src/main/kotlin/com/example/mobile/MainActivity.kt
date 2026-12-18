package com.example.mobile

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Bundle
import android.util.DisplayMetrics
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    @Suppress("DEPRECATION")
    private fun applyPhoneOrientation() {
        // Real display dimensions keep a tablet's narrow multi-window free.
        val metrics = DisplayMetrics()
        windowManager.defaultDisplay.getRealMetrics(metrics)
        val shortestDp = minOf(metrics.widthPixels, metrics.heightPixels) / metrics.density
        val orientation = if (shortestDp < 600) {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        } else {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
        if (requestedOrientation != orientation) requestedOrientation = orientation
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        applyPhoneOrientation()
        super.onCreate(savedInstanceState)
    }

    override fun onResume() {
        super.onResume()
        applyPhoneOrientation()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        applyPhoneOrientation()
    }
}
