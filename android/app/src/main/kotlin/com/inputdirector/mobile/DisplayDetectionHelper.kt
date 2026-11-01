package com.inputdirector.mobile

import android.content.Context
import android.content.res.Configuration
import android.hardware.display.DisplayManager
import android.os.Build
import android.util.DisplayMetrics
import android.view.Display
import android.view.Surface
import android.view.WindowManager

object DisplayDetectionHelper {

    fun getDisplayInfo(context: Context): Map<String, Any> {
        val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val displayManager = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager

        val defaultDisplay: Display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            context.display ?: displayManager.getDisplay(Display.DEFAULT_DISPLAY)
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }

        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        defaultDisplay.getRealMetrics(metrics)

        val rotation = defaultDisplay.rotation
        val orientationString = when (context.resources.configuration.orientation) {
            Configuration.ORIENTATION_LANDSCAPE -> "landscape"
            Configuration.ORIENTATION_PORTRAIT -> "portrait"
            else -> "unknown"
        }

        val rotationDegrees = when (rotation) {
            Surface.ROTATION_0 -> 0
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }

        val refreshRate = defaultDisplay.refreshRate
        val isWideColorGamut = defaultDisplay.isWideColorGamut
        val isHdr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) defaultDisplay.isHdr else false

        return mapOf(
            "widthPixels" to metrics.widthPixels,
            "heightPixels" to metrics.heightPixels,
            "density" to metrics.density.toDouble(),
            "densityDpi" to metrics.densityDpi,
            "scaledDensity" to metrics.scaledDensity.toDouble(),
            "xdpi" to metrics.xdpi.toDouble(),
            "ydpi" to metrics.ydpi.toDouble(),
            "refreshRate" to refreshRate.toDouble(),
            "rotation" to rotationDegrees,
            "orientation" to orientationString,
            "displayId" to defaultDisplay.displayId,
            "name" to (defaultDisplay.name ?: "Pantalla Principal"),
            "isHdr" to isHdr,
            "isWideColorGamut" to isWideColorGamut,
            "totalDisplays" to displayManager.displays.size
        )
    }

    fun getAllDisplays(context: Context): List<Map<String, Any>> {
        val displayManager = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        val displays = displayManager.displays
        val list = mutableListOf<Map<String, Any>>()

        for (d in displays) {
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            d.getRealMetrics(metrics)

            list.add(
                mapOf(
                    "displayId" to d.displayId,
                    "name" to (d.name ?: "Display #${d.displayId}"),
                    "width" to metrics.widthPixels,
                    "height" to metrics.heightPixels,
                    "refreshRate" to d.refreshRate.toDouble(),
                    "state" to d.state,
                    "isValid" to d.isValid,
                    "flags" to d.flags
                )
            )
        }
        return list
    }
}
