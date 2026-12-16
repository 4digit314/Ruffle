package com.example.ruffle.winter_lab

import android.content.Context
import android.os.SystemClock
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import io.flutter.plugin.platform.PlatformView
import kotlin.math.max

interface WinterView : PlatformView {
    fun running(value: Boolean)
    fun snapshot(): Map<String, Any?>
}

class ComposeWinter(context: Context, private val scene: WinterScene) : WinterView {
    private var active by mutableStateOf(false)
    private var frame by mutableIntStateOf(0)
    private var absoluteFrame = 0L
    private var draws = 0L
    private val created = SystemClock.elapsedRealtime()
    private var firstDrawMs: Long? = null
    private val view = ComposeView(context).apply {
        setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool)
        setContent {
            LaunchedEffect(active) {
                if (active) {
                    val base = absoluteFrame
                    var origin = 0L
                    while (true) {
                        withFrameNanos { now ->
                            if (origin == 0L) origin = now
                            absoluteFrame = base + (now - origin) * scene.fps / 1_000_000_000L
                            frame = (absoluteFrame % (scene.fps * scene.seconds)).toInt()
                        }
                    }
                }
            }
            Canvas(Modifier.fillMaxSize()) {
                val seconds = frame.toDouble() / scene.fps
                draws++
                if (firstDrawMs == null) firstDrawMs = SystemClock.elapsedRealtime() - created
                val scale = max(size.width / scene.width, size.height / scene.height)
                clipRect {
                    withTransform({
                        translate((size.width - scene.width * scale) / 2, (size.height - scene.height * scale) / 2)
                        scale(scale, scale, pivot = Offset.Zero)
                    }) {
                        drawIntoCanvas { it.nativeCanvas.drawPicture(scene.scenery) }
                        val light = Color(0xffffdb8c).copy(alpha = lightAlpha(seconds))
                        scene.lights.forEach { (x, y, r) -> drawCircle(light, r, Offset(x, y)) }
                        val snow = Color(0xfff3f8fc).copy(alpha = 0.82f)
                        scene.snow.forEach { p ->
                            val (x, y) = p.position(seconds, scene.seconds, scene.height)
                            drawCircle(snow, p.radius.toFloat(), Offset(x.toFloat(), y.toFloat()))
                        }
                    }
                }
            }
        }
    }
    override fun getView(): View = view
    override fun running(value: Boolean) { active = value }
    override fun snapshot(): Map<String, Any?> = mapOf("renderer" to "compose", "running" to active, "frame" to frame, "absoluteFrame" to absoluteFrame, "draws" to draws, "firstDrawMs" to firstDrawMs,
        "sceneryWidth" to scene.scenery.width, "sceneryHeight" to scene.scenery.height)
    override fun dispose() { active = false; view.disposeComposition() }
}

class VideoWinter(context: Context) : WinterView {
    private var failure: String? = null
    private var firstFrameMs: Long? = null
    private var loops = 0
    private val created = SystemClock.elapsedRealtime()
    private val player = ExoPlayer.Builder(context).build().apply {
        volume = 0f
        repeatMode = Player.REPEAT_MODE_ONE
        addListener(object : Player.Listener {
            override fun onRenderedFirstFrame() { if (firstFrameMs == null) firstFrameMs = SystemClock.elapsedRealtime() - created }
            override fun onPlayerError(error: PlaybackException) { failure = error.errorCodeName }
            override fun onMediaItemTransition(item: MediaItem?, reason: Int) { if (reason == Player.MEDIA_ITEM_TRANSITION_REASON_REPEAT) loops++ }
        })
        setMediaItem(MediaItem.fromUri("asset:///flutter_assets/assets/winter.mp4"))
        prepare()
    }
    private val view = PlayerView(context).apply {
        useController = false
        resizeMode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM
        player = this@VideoWinter.player
    }
    override fun getView(): View = view
    override fun running(value: Boolean) { player.playWhenReady = value }
    override fun snapshot(): Map<String, Any?> {
        val counters = player.videoDecoderCounters
        counters?.ensureUpdated()
        return mapOf("renderer" to "video", "running" to player.isPlaying, "positionMs" to player.currentPosition,
            "firstFrameMs" to firstFrameMs, "loops" to loops, "error" to failure,
            "renderedVideoFrames" to counters?.renderedOutputBufferCount,
            "droppedVideoFrames" to counters?.droppedBufferCount, "codec" to player.videoFormat?.codecs)
    }
    override fun dispose() { view.player = null; player.release() }
}
