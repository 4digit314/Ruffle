package com.example.ruffle

import android.content.Context
import android.view.View
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.ComposeUiFlags
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import kotlin.math.PI
import kotlin.math.sin

/** Distinct snow layer only: Flutter owns scenery, host and all raffle UI. */
@OptIn(ExperimentalComposeUiApi::class)
class WinterEffects(engine: FlutterEngine) {
    private val views = mutableSetOf<SnowView>()
    init {
        // Pinned Compose 1.9 repeatedly submits NaN hints on API35+, causing
        // per-frame platform processing/logging (AndroidX fix 59e21467962f).
        // This app only uses Compose for bounded snow, with no preferred-rate
        // modifiers. Disable that optional app-local heuristic before creating
        // any Compose content; retain the device's chosen display refresh mode.
        ComposeUiFlags.isAdaptiveRefreshRateEnabled = false
        engine.platformViewsController.registry.registerViewFactory("ruffle/winter",
            object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
                override fun create(context: Context, id: Int, args: Any?): PlatformView {
                    val rows = (args as? Map<*, *>)?.get("snow") as? List<*> ?: emptyList<Any>()
                    require(rows.size <= 160)
                    val snow = FloatArray(rows.size * 4)
                    rows.forEachIndexed { index, row ->
                        val values = (row as List<*>).map { (it as Number).toFloat() }
                        require(values.size == 4 && values.all { it.isFinite() })
                        require(values[0] in 0f..1f && values[1] in 0f..1f && values[2] in 1f..3f && values[3] in 2f..4f)
                        values.forEachIndexed { column, value -> snow[index * 4 + column] = value }
                    }
                    val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/winter/$id")
                    return SnowView(context, snow, channel) { views.remove(it) }.also { views.add(it) }
                }
            })
    }
    fun pause() { views.forEach { it.active = false } }
    fun snapshot(): List<Map<String, Any?>> = views.map { it.snapshot() }
    fun dispose() { views.toList().forEach { it.dispose() } }
}

private class SnowView(
    context: Context, private val snow: FloatArray,
    private val channel: MethodChannel, private val removed: (SnowView) -> Unit,
) : PlatformView {
    private val pixelRatio = context.resources.displayMetrics.density
    var active by mutableStateOf(false)
    private var frame by mutableIntStateOf(0)
    private var elapsed = 0L
    private var disposed = false
    private var draws = 0L
    private var width = 0f
    private var height = 0f
    private val view = ComposeView(context).apply {
        setBackgroundColor(android.graphics.Color.TRANSPARENT)
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool)
        setContent {
            LaunchedEffect(active) {
                if (active) {
                    val base = elapsed
                    var origin = 0L
                    while (true) withFrameNanos { now ->
                        if (origin == 0L) origin = now
                        elapsed = (base + (now - origin)) % 60_000_000_000L
                        // State only changes at 30 steps/s, display/UI stays independent.
                        frame = (elapsed / 33_333_333L).toInt()
                    }
                }
            }
            Canvas(Modifier.fillMaxSize()) {
                draws++
                this@SnowView.width = size.width
                this@SnowView.height = size.height
                val phase = frame / 1800.0
                var i = 0
                while (i < snow.size) {
                    val x = ((snow[i] + .012 * sin(phase * PI * 2 + snow[i + 1] * 6) + 1) % 1).toFloat()
                    val y = ((snow[i + 1] + phase * snow[i + 3]) % 1).toFloat()
                    drawCircle(Color(0xcceff7ff), snow[i + 2] * pixelRatio, Offset(x * size.width, y * size.height))
                    i += 4
                }
            }
        }
    }
    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "running" && !disposed) {
                active = call.arguments == true
                result.success(null)
            } else result.notImplemented()
        }
    }
    override fun getView(): View = view
    fun snapshot(): Map<String, Any?> = mapOf(
        "active" to active, "frame" to frame, "draws" to draws,
        "width" to width, "height" to height, "particles" to snow.size / 4,
    )
    override fun dispose() {
        if (disposed) return
        disposed = true
        active = false
        channel.setMethodCallHandler(null)
        view.disposeComposition()
        removed(this)
    }
}
