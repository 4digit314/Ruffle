package com.example.ruffle

import android.view.View
import android.view.WindowManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Window-scoped presentation settings. No global system settings are changed. */
class PresentationPlatform(private val activity: MainActivity, engine: FlutterEngine) {
    private val owned = mutableMapOf<String, String>()
    private val mask = View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or View.SYSTEM_UI_FLAG_FULLSCREEN or
        View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
        View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION

    @Suppress("DEPRECATION")
    private fun capture(capability: String): String? = when (capability) {
        "brightness" -> activity.window.attributes.screenBrightness.toString()
        "keepAwake" -> ((activity.window.attributes.flags and WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) != 0).toString()
        // Target API 36 uses enforced edge-to-edge on Android 16+. Legacy
        // visibility flags are also rewritten by Flutter's platform-view/style
        // updates and cannot serve as an owned restorable immersive setting.
        "immersive" -> if (Build.VERSION.SDK_INT >= 36) null else
            (activity.window.decorView.systemUiVisibility and mask).toString()
        "orientation" -> activity.requestedOrientation.toString()
        else -> throw IllegalArgumentException("Unsupported capability")
    }

    @Suppress("DEPRECATION")
    private fun set(capability: String, value: String) {
        when (capability) {
            "brightness" -> {
                val brightness = value.toFloat()
                require(brightness == -1f || brightness in 0f..1f)
                require(brightness.toString() == value)
                activity.window.attributes = activity.window.attributes.apply { screenBrightness = brightness }
            }
            "keepAwake" -> when (value) {
                "true" -> activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                "false" -> activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                else -> throw IllegalArgumentException("Invalid keep-awake value")
            }
            "immersive" -> {
                require(Build.VERSION.SDK_INT < 36)
                val requested = value.toInt()
                require(requested and mask == requested)
                val current = activity.window.decorView.systemUiVisibility
                activity.window.decorView.systemUiVisibility = (current and mask.inv()) or requested
            }
            "orientation" -> activity.requestedOrientation = value.toInt()
            else -> throw IllegalArgumentException("Unsupported capability")
        }
    }

    init {
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/presentation").setMethodCallHandler { call, result ->
            try {
                val capability = call.argument<String>("capability")
                when (call.method) {
                    "capture" -> result.success(capture(requireNotNull(capability)))
                    "apply" -> {
                        val kind = requireNotNull(capability)
                        val token = requireNotNull(call.argument<String>("token"))
                        val requested = requireNotNull(call.argument<String>("value"))
                        val actual = if (kind == "immersive") (requireNotNull(capture(kind)).toInt() or mask).toString() else requested
                        // Only allow a requested value that exactly identifies the applied state.
                        require(kind != "immersive" || requested == actual)
                        owned[kind] = token
                        set(kind, actual)
                        result.success("applied")
                    }
                    "restore" -> {
                        val kind = requireNotNull(capability)
                        val token = requireNotNull(call.argument<String>("token"))
                        val original = requireNotNull(call.argument<String>("original"))
                        val applied = requireNotNull(call.argument<String>("applied"))
                        // A new Activity has a new window; old window state died with it.
                        if (kind == "immersive" && Build.VERSION.SDK_INT >= 36) {
                            owned.remove(kind)
                            result.success("unchanged")
                        }
                        else if (owned[kind] == null) result.success("unchanged")
                        else if (owned[kind] != token) result.success("ownership_conflict")
                        else if (capture(kind) != applied) { owned.remove(kind); result.success("unchanged") }
                        else { set(kind, original); owned.remove(kind); result.success("restored") }
                    }
                    "release" -> { activity.pauseMedia(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { result.error("PRESENTATION_UNAVAILABLE", "Presentation control unavailable", null) }
        }
    }
}
