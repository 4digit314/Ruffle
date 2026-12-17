package com.example.ruffle

import android.content.Context
import android.net.Uri
import android.media.MediaPlayer
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.content.BroadcastReceiver
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.plugin.common.MethodChannel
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
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.ui.AspectRatioFrameLayout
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
    private var loop = true
    private var crop = true
    private var cue: MediaPlayer? = null
    private val interruptions = MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/media_interruption")
    private val audio = context.getSystemService(AudioManager::class.java)
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) { interrupt() }
    }
    private val routes = object : AudioDeviceCallback() {
        override fun onAudioDevicesRemoved(devices: Array<out AudioDeviceInfo>) { if (devices.any { it.isSink }) interrupt() }
    }
    private val focus = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) interrupt()
    }
    private fun interrupt() {
        // A presentation can be waiting for acknowledgement after its cue ends.
        // Forward route loss even then; Dart listens only while presenting.
        pause()
        interruptions.invokeMethod("pause", null)
    }
    fun testInterruption() { require(context.packageName == "com.example.ruffle.m5test"); interrupt() }
    fun testFailure() {
        require(context.packageName == "com.example.ruffle.m5test")
        val active = handle ?: return
        bytes.state(active, "error") { }
    }

    init {
        if (Build.VERSION.SDK_INT >= 33) context.registerReceiver(noisy, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY), Context.RECEIVER_NOT_EXPORTED)
        else context.registerReceiver(noisy, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        audio.registerAudioDeviceCallback(routes, main)
        MediaHostApi.setUp(engine.dartExecutor.binaryMessenger, this)
        engine.platformViewsController.registry.registerViewFactory("ruffle/media_surface", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                val view = PlayerView(context).apply {
                    useController = false
                    player = this@MediaPlayerBridge.player
                    resizeMode = if (crop) AspectRatioFrameLayout.RESIZE_MODE_ZOOM else AspectRatioFrameLayout.RESIZE_MODE_FIT
                }
                surface = view
                return object : PlatformView {
                    override fun getView(): View = view
                    override fun dispose() { view.player = null; if (surface === view) surface = null }
                }
            }
        })
    }

    override fun available(): Boolean = true

    override fun command(handle: String, operation: String, value: Long, generation: Long): Long {
        check(this.handle == handle && !retired.get()) { "Media session expired" }
        when (operation) {
            "seek" -> seek(value, generation)
            "pause" -> pause()
            "resume" -> resume()
            "stop" -> { stop(); return 0L }
            "position" -> return position()
            else -> throw IllegalArgumentException("Unknown media command")
        }
        return 0L
    }

    override fun play(handle: String, length: Long, generation: Long) {
        require(handle.isNotEmpty() && length > 0 && generation >= 0)
        stop()
        this.handle = handle
        this.generation.set(generation)
        retired = AtomicBoolean(false)
        val token = retired
        val source = DataSource.Factory { ChunkSource(bytes, main, permits, this.generation, token, handle, length) }
        startPlayer(handle, token, source, "ruffle://media/video.mp4")
    }

    override fun configure(loop: Boolean, crop: Boolean) {
        this.loop = loop
        this.crop = crop
        player?.repeatMode = if (loop) Player.REPEAT_MODE_ONE else Player.REPEAT_MODE_OFF
        surface?.resizeMode = if (crop) AspectRatioFrameLayout.RESIZE_MODE_ZOOM else AspectRatioFrameLayout.RESIZE_MODE_FIT
    }

    override fun playBundled(handle: String, key: String) {
        require(handle.isNotEmpty())
        val file = when (key) { "ruffle.drift" -> "drift.mp4"; "ruffle.aurora" -> "aurora.mp4"; else -> throw IllegalArgumentException("Unknown bundled video") }
        stop()
        this.handle = handle
        generation.set(0)
        retired = AtomicBoolean(false)
        startPlayer(handle, retired, DefaultDataSource.Factory(context), "asset:///flutter_assets/assets/media/$file")
    }

    override fun celebrate(gain: Double) {
        require(gain.isFinite() && gain >= 0 && gain <= 1)
        cue?.release()
        cue = null
        if (gain == 0.0) return
        @Suppress("DEPRECATION")
        val granted = audio.requestAudioFocus(focus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        if (granted != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) throw IllegalStateException("Audio focus unavailable")
        val p = MediaPlayer()
        cue = p
        try {
            p.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            context.assets.openFd("flutter_assets/assets/media/celebration.wav").use { p.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
            p.setVolume(gain.toFloat(), gain.toFloat())
            p.setOnCompletionListener { if (cue === it) cue = null; it.release(); audio.abandonAudioFocus(focus) }
            p.setOnErrorListener { item, _, _ -> if (cue === item) cue = null; item.release(); audio.abandonAudioFocus(focus); true }
            p.setOnPreparedListener { if (cue === it) it.start() }
            p.prepareAsync()
        } catch (e: Exception) { if (cue === p) cue = null; p.release(); audio.abandonAudioFocus(focus); throw e }
    }

    private fun startPlayer(handle: String, token: AtomicBoolean, source: DataSource.Factory, uri: String) {
        player = ExoPlayer.Builder(context).build().also { p ->
            p.volume = 0f
            p.repeatMode = if (loop) Player.REPEAT_MODE_ONE else Player.REPEAT_MODE_OFF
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
            p.setMediaSource(ProgressiveMediaSource.Factory(source).createMediaSource(MediaItem.fromUri(uri)))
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
    override fun pause() { player?.pause(); cue?.release(); cue = null; audio.abandonAudioFocus(focus) }
    override fun resume() { (player ?: throw IllegalStateException()).play() }
    override fun stop() {
        cue?.release()
        cue = null
        audio.abandonAudioFocus(focus)
        retired.set(true)
        generation.incrementAndGet()
        player?.release()
        player = null
        surface?.player = null
        handle = null
    }
    fun dispose() { stop(); context.unregisterReceiver(noisy); audio.unregisterAudioDeviceCallback(routes); MediaHostApi.setUp(engine.dartExecutor.binaryMessenger, null) }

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
