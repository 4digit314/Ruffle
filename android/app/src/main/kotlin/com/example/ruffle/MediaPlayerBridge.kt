package com.example.ruffle

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.datasource.BaseDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.ui.PlayerView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/** Android production byte-source player. It receives no DB path or key. */
class MediaPlayerBridge(private val engine: FlutterEngine, private val context: Context) : MediaHostApi {
    private val bytes = MediaBytesApi(engine.dartExecutor.binaryMessenger)
    private val main = Handler(Looper.getMainLooper())
    private val permits = Semaphore(4)
    private val generation = AtomicLong()
    private var retired = AtomicBoolean(true)
    private var player: ExoPlayer? = null
    private var surface: PlayerView? = null
    private var handle: String? = null

    init {
        MediaHostApi.setUp(engine.dartExecutor.binaryMessenger, this)
        engine.platformViewsController.registry.registerViewFactory("ruffle/media_surface", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                val view = PlayerView(context).apply { useController = false; player = this@MediaPlayerBridge.player }
                surface = view
                return object : PlatformView {
                    override fun getView(): View = view
                    override fun dispose() { view.player = null; if (surface === view) surface = null }
                }
            }
        })
    }

    override fun available(): Boolean = true

    override fun play(handle: String, length: Long, generation: Long) {
        require(handle.isNotEmpty() && length > 0 && generation >= 0)
        stop()
        this.handle = handle
        this.generation.set(generation)
        retired = AtomicBoolean(false)
        val token = retired
        val source = DataSource.Factory { ChunkSource(bytes, main, permits, this.generation, token, handle, length) }
        player = ExoPlayer.Builder(context).build().also { p ->
            p.volume = 0f
            p.repeatMode = Player.REPEAT_MODE_ONE
            p.addListener(object : Player.Listener {
                override fun onPlaybackStateChanged(state: Int) {
                    if (token.get()) return
                    val event = when (state) { Player.STATE_READY -> "ready"; Player.STATE_ENDED -> "ended"; else -> return }
                    bytes.state(handle, event) { }
                }
                override fun onRenderedFirstFrame() {
                    if (!token.get()) bytes.state(handle, "frame") { }
                }
                override fun onPlayerError(error: PlaybackException) {
                    if (!token.get()) bytes.state(handle, "error") { }
                }
            })
            surface?.player = p
            p.setMediaSource(ProgressiveMediaSource.Factory(source).createMediaSource(MediaItem.fromUri("ruffle://media/video.mp4")))
            p.prepare()
            p.play()
        }
    }

    override fun seek(positionMs: Long, generation: Long) {
        require(positionMs >= 0 && generation > this.generation.get())
        this.generation.set(generation)
        (player ?: throw IllegalStateException()).seekTo(positionMs)
    }
    override fun position(): Long = (player ?: throw IllegalStateException()).currentPosition
    override fun pause() { player?.pause() }
    override fun resume() { (player ?: throw IllegalStateException()).play() }
    override fun stop() {
        retired.set(true)
        generation.incrementAndGet()
        player?.release()
        player = null
        surface?.player = null
        handle = null
    }
    fun dispose() { stop(); MediaHostApi.setUp(engine.dartExecutor.binaryMessenger, null) }

    private class ChunkSource(
        private val bytes: MediaBytesApi,
        private val main: Handler,
        private val permits: Semaphore,
        private val generation: AtomicLong,
        private val retired: AtomicBoolean,
        private val handle: String,
        private val size: Long,
    ) : BaseDataSource(false) {
        private var position = 0L
        private var remaining = 0L
        private var opened = false
        private var uri: Uri? = null
        override fun getUri(): Uri? = uri
        override fun open(spec: DataSpec): Long {
            if (spec.position < 0 || spec.position > size) throw IOException("Invalid range")
            transferInitializing(spec)
            uri = spec.uri
            position = spec.position
            remaining = if (spec.length == C.LENGTH_UNSET.toLong()) size - position else minOf(spec.length, size - position)
            opened = true
            transferStarted(spec)
            return remaining
        }
        override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
            if (length == 0) return 0
            if (remaining == 0L) return C.RESULT_END_OF_INPUT
            val version = generation.get()
            val requestSize = minOf(length.toLong(), remaining, 256L * 1024).toInt()
            val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10)
            try {
                while (!permits.tryAcquire(25, TimeUnit.MILLISECONDS)) {
                    if (retired.get() || version != generation.get() || System.nanoTime() >= deadline) throw IOException("Media request cancelled")
                }
            } catch (e: InterruptedException) { Thread.currentThread().interrupt(); throw IOException("Media request interrupted", e) }
            val done = CountDownLatch(1)
            val released = AtomicBoolean(false)
            fun release() { if (released.compareAndSet(false, true)) permits.release() }
            var result: ByteArray? = null
            main.post {
                if (retired.get() || version != generation.get()) { release(); done.countDown(); return@post }
                bytes.read(handle, version, position, requestSize.toLong()) { reply ->
                    result = reply.getOrNull()
                    release()
                    done.countDown()
                }
            }
            try {
                while (done.count != 0L) {
                    if (retired.get() || version != generation.get() || System.nanoTime() >= deadline) throw IOException("Media request cancelled")
                    done.await(25, TimeUnit.MILLISECONDS)
                }
            } catch (e: InterruptedException) { Thread.currentThread().interrupt(); throw IOException("Media request interrupted", e) }
            if (retired.get() || version != generation.get()) throw IOException("Media request cancelled")
            val data = result ?: throw IOException("Media request failed")
            if (data.isEmpty() || data.size > requestSize) throw IOException("Invalid media response")
            System.arraycopy(data, 0, buffer, offset, data.size)
            position += data.size
            remaining -= data.size
            bytesTransferred(data.size)
            return data.size
        }
        override fun close() { if (opened) { opened = false; transferEnded() }; uri = null }
    }
}
