package com.example.ruffle.winter_lab

import android.os.Debug
import android.os.BatteryManager
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import android.content.Intent
import android.content.IntentFilter
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class MainActivity : FlutterFragmentActivity() {
    private var current: WinterView? = null
    private var preferredMode = 0
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        preferredMode = window.attributes.preferredDisplayModeId
        // Window-local 60 Hz request; never changes system display preferences.
        @Suppress("DEPRECATION")
        windowManager.defaultDisplay.supportedModes.firstOrNull { kotlin.math.abs(it.refreshRate - 60f) < 0.1f }?.let { mode ->
            window.attributes = window.attributes.apply { preferredDisplayModeId = mode.modeId }
        }
        val scene by lazy { WinterScene(this) }
        for (kind in listOf("compose", "video")) {
            engine.platformViewsController.registry.registerViewFactory("winter/$kind", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
                override fun create(context: android.content.Context, id: Int, args: Any?): PlatformView {
                    val view = if (kind == "compose") ComposeWinter(context, scene) else VideoWinter(context)
                    current = view
                    return object : PlatformView {
                        override fun getView() = view.view
                        override fun dispose() { if (current === view) current = null; view.dispose() }
                    }
                }
            })
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/winter_lab").setMethodCallHandler { call, result ->
            when (call.method) {
                "control" -> { current?.running(call.argument<Boolean>("running") == true); result.success(null) }
                "window" -> {
                    if (call.argument<Boolean>("running") == true) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                }
                "snapshot" -> {
                    val info = Debug.MemoryInfo()
                    Debug.getMemoryInfo(info)
                    @Suppress("DEPRECATION")
                    val refresh = windowManager.defaultDisplay.refreshRate
                    val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                    result.success(mapOf("pssKiB" to info.totalPss, "refreshHz" to refresh, "view" to current?.snapshot(),
                        "elapsedMs" to SystemClock.elapsedRealtime(), "processCpuMs" to Process.getElapsedCpuTime(),
                        "batteryLevel" to battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1),
                        "batteryTemperatureDeciC" to battery?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, -1),
                        "batteryPlugged" to battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, -1),
                        "thermalStatus" to getSystemService(PowerManager::class.java).currentThermalStatus))
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun onPause() { current?.running(false); window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); super.onPause() }
    override fun onDestroy() { window.attributes = window.attributes.apply { preferredDisplayModeId = preferredMode }; super.onDestroy() }
}
