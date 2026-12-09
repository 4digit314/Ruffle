package com.example.ruffle

import android.app.NotificationManager
import android.app.AutomaticZenRule
import android.content.Context
import android.content.Intent
import android.content.ComponentName
import android.net.Uri
import android.os.Build
import android.service.notification.Condition
import android.media.AudioManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.ToneGenerator
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Disposable device probe. Global device settings remain under operator control. */
class Wp05Probe(private val activity: MainActivity, engine: FlutterEngine) {
    private var active = false
    private var foreground = false
    private var windowStatus = "Unknown"
    private var soundStatus = "Unknown"
    private var dndStatus = "Unknown"
    private var originalBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
    private var originalFlags = 0
    private var originalUi = 0
    private var sessionBrightness: Float? = null
    private var restoration = "not attempted"
    private var tone: ToneGenerator? = null
    private val audio = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var focus: AudioFocusRequest? = null
    private val handler = android.os.Handler(android.os.Looper.getMainLooper())
    private val stopSound = Runnable { releaseSound() }
    private val notifications = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val prefs = activity.getSharedPreferences("wp05-probe", Context.MODE_PRIVATE)

    init {
        recoverRule()
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/wp05").setMethodCallHandler { call, result ->
            try {
                check(Wp05RestorePolicy.allowed(foreground, call.method)) { "Probe is not in the foreground" }
                when (call.method) {
                    "inspect" -> result.success(inspect())
                    "enter" -> { enter(); result.success(inspect()) }
                    "stop" -> { background(); sessionBrightness = null; result.success(inspect()) }
                    "sound" -> {
                        releaseSound()
                        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build())
                            .setOnAudioFocusChangeListener { if (it <= 0) releaseSound() }.build()
                        check(audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) { "Audio focus denied" }
                        focus = request
                        tone = ToneGenerator(AudioManager.STREAM_MUSIC, 75)
                        check(tone!!.startTone(ToneGenerator.TONE_PROP_BEEP, 400)) { "Sound request rejected" }
                        handler.postDelayed(stopSound, 500)
                        soundStatus = "Supported"
                        result.success(true)
                    }
                    "settings" -> {
                        activity.startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                        result.success(null)
                    }
                    "dndApply" -> {
                        if (!notifications.isNotificationPolicyAccessGranted) {
                            dndStatus = "Denied"
                            result.error("DND_DENIED", "DND access is not granted; use manual preparation", null)
                        } else {
                            applyRule()
                            dndStatus = "Supported"
                            result.success(inspect())
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                if (call.method == "sound") releaseSound()
                when (call.method) {
                    "sound" -> soundStatus = "Failed"
                    "enter" -> windowStatus = "Failed"
                    "dndApply" -> dndStatus = "Failed"
                }
                result.error("PROBE_FAILED", error.javaClass.simpleName, null)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun enter() {
        if (active) return
        val window = activity.window
        originalBrightness = window.attributes.screenBrightness
        if (sessionBrightness == null) {
            sessionBrightness = originalBrightness
        } else if (sessionBrightness != originalBrightness) {
            restoration = "window baseline changed while paused; preserve newer value on restore"
        }
        originalFlags = window.attributes.flags
        originalUi = window.decorView.systemUiVisibility
        active = true
        try {
            window.attributes = window.attributes.apply { screenBrightness = 0.75f }
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            window.decorView.systemUiVisibility = originalUi or
                android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                android.view.View.SYSTEM_UI_FLAG_FULLSCREEN or
                android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
            windowStatus = "Supported"
        } catch (error: Exception) {
            background()
            throw error
        }
    }

    @Suppress("DEPRECATION")
    fun background() {
        recoverRule()
        releaseSound()
        if (!active) return
        val window = activity.window
        // Only the window override and flags captured by this probe are restored.
        val restoreBrightness = Wp05RestorePolicy.brightness(window.attributes.screenBrightness, 0.75f, originalBrightness)
        val brightnessRestoration = if (restoreBrightness != null) {
            window.attributes = window.attributes.apply { screenBrightness = restoreBrightness }
            "brightness restored"
        } else "brightness ownership lost"
        restoration += "; $brightnessRestoration"
        if (originalFlags and WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON == 0)
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val mask = android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
            android.view.View.SYSTEM_UI_FLAG_FULLSCREEN or android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
            android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE or android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
            android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
        val current = window.decorView.systemUiVisibility
        val restoredUi = Wp05RestorePolicy.flags(current, mask, originalUi)
        if (restoredUi != null) window.decorView.systemUiVisibility = restoredUi
        else restoration += "; UI ownership uncertain"
        active = false
    }

    fun foreground() { foreground = true }
    fun pause() { foreground = false; background() }

    private fun releaseSound() {
        handler.removeCallbacks(stopSound)
        tone?.release()
        tone = null
        focus?.let { audio.abandonAudioFocusRequest(it) }
        focus = null
    }

    private fun applyRule() {
        check(Build.VERSION.SDK_INT >= 35) { "DND rule probe requires Android 15" }
        check(notifications.isNotificationPolicyAccessGranted) { "DND access not granted" }
        check(prefs.getString("token", null) == null) { "Previous rule needs cleanup" }
        val token = java.util.UUID.randomUUID().toString()
        val uri = Uri.parse("condition://${activity.packageName}/wp05/$token")
        try {
            Wp05RuleSequence.apply(token,
                { check(prefs.edit().putString("token", it).commit()) },
                {
                    val rule = AutomaticZenRule("Ruffle WP05 probe", null, uri, NotificationManager.INTERRUPTION_FILTER_PRIORITY, true)
                    rule.configurationActivity = ComponentName(activity, MainActivity::class.java)
                    notifications.addAutomaticZenRule(rule) ?: throw IllegalStateException("Rule creation failed")
                },
                { check(prefs.edit().putString("id", it).commit()) },
                { notifications.setAutomaticZenRuleState(it, Condition(uri, "Ruffle probe", Condition.STATE_TRUE)) })
        } catch (error: Exception) {
            recoverRule()
            throw error
        }
    }

    private fun recoverRule() {
        val token = prefs.getString("token", null) ?: return
        try {
            val recovered = Wp05RuleSequence.recover(token, notifications.isNotificationPolicyAccessGranted,
                { value ->
                    val uri = Uri.parse("condition://${activity.packageName}/wp05/$value")
                    val rules = notifications.automaticZenRules.mapValues { it.value.conditionId.toString() }
                    Wp05RestorePolicy.ownedRules(true, uri.toString(), rules) ?: emptyList()
                },
                { check(notifications.removeAutomaticZenRule(it)) },
                { check(prefs.edit().remove("token").remove("id").commit()) })
            restoration = if (recovered) "owned DND rule removed" else "DND cleanup needs access"
        } catch (_: Exception) { restoration = "DND cleanup failed; retry with access" }
    }

    private fun inspect(): Map<String, Any> = mapOf(
        "active" to active,
        "brightness" to activity.window.attributes.screenBrightness.toDouble(),
        "dndAccess" to notifications.isNotificationPolicyAccessGranted,
        "dndFilter" to notifications.currentInterruptionFilter,
        "multiWindow" to activity.isInMultiWindowMode,
        "orientation" to activity.resources.configuration.orientation,
        "restoration" to restoration,
        "dndCleanupPending" to (prefs.getString("token", null) != null),
        "sessionBaseline" to (sessionBrightness?.toDouble() ?: -1.0),
        "windowStatus" to windowStatus,
        "soundStatus" to soundStatus,
        "dndStatus" to if (!notifications.isNotificationPolicyAccessGranted) "Denied" else dndStatus,
        "orientationStatus" to "Manual",
        "systemSoundStatus" to "Manual",
    )
}
