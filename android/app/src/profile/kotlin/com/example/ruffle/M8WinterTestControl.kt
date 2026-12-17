package com.example.ruffle

import android.app.Activity
import android.content.Intent
import android.content.pm.ActivityInfo
import android.os.Debug
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Only installed in the separately identified M8 profile-test application. */
object M8WinterTestControl {
    @JvmStatic fun install(engine: FlutterEngine, activity: Activity, effects: WinterEffects) {
        check(activity.packageName == "com.example.ruffle.m8test")
        val originalOrientation = activity.requestedOrientation
        fun snapshot(): Map<String, Any?> {
            val memory = Debug.MemoryInfo().also { Debug.getMemoryInfo(it) }
            @Suppress("DEPRECATION") val refresh = activity.windowManager.defaultDisplay.refreshRate
            return mapOf("views" to effects.snapshot(), "inMultiWindow" to activity.isInMultiWindowMode,
                "deviceLocked" to activity.getSystemService(android.app.KeyguardManager::class.java).isDeviceLocked, "elapsedMs" to SystemClock.elapsedRealtime(),
                "cpuMs" to Process.getElapsedCpuTime(), "pssKiB" to memory.totalPss,
                "memoryKiB" to memory.memoryStats.mapValues { it.value.toLongOrNull() ?: 0L },
                "nativeHeapAllocatedKiB" to Debug.getNativeHeapAllocatedSize() / 1024,
                "javaHeapUsedKiB" to (Runtime.getRuntime().totalMemory() - Runtime.getRuntime().freeMemory()) / 1024,
                "javaHeapCommittedKiB" to Runtime.getRuntime().totalMemory() / 1024,
                "refreshHz" to refresh, "thermalStatus" to activity.getSystemService(PowerManager::class.java).currentThermalStatus)
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/m8_test").setMethodCallHandler { call, result ->
            when (call.method) {
                "snapshot" -> result.success(snapshot())
                "saveReport" -> {
                    val json = call.arguments as String
                    require(json.length <= 262144)
                    File(activity.getExternalFilesDir(null), "m8-probe-report.json").writeText(json)
                    result.success(null)
                }
                "disposeEffects" -> { effects.dispose(); result.success(null) }
                "orientation" -> {
                    activity.requestedOrientation = when (call.arguments as? String) {
                        "portrait" -> ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
                        "landscape" -> ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
                        else -> originalOrientation
                    }
                    result.success(null)
                }
                "backgroundRoundTrip" -> {
                    val before = snapshot()
                    activity.startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    Handler(Looper.getMainLooper()).postDelayed({
                        val during = snapshot()
                        result.success(mapOf("before" to before, "during" to during))
                    }, 1500)
                }
                else -> result.notImplemented()
            }
        }
    }
}
