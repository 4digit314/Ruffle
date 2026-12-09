package com.example.ruffle

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.datasource.BaseDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.ui.PlayerView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicBoolean

/** Isolated WP03 prototype: no file/HTTP fallback and no database key in Kotlin. */
object Wp03Player {
    fun install(engine: FlutterEngine, context: Context): () -> Unit {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/wp03_player")
        val ui = Handler(Looper.getMainLooper())
        val generation = AtomicLong()
        val permits = Semaphore(4)
        val metrics = ReadMetrics()
        val testIo = java.util.concurrent.Executors.newSingleThreadExecutor()
        val testState = java.util.concurrent.atomic.AtomicReference("idle")
        var player: ExoPlayer? = null
        var view: PlayerView? = null
        var session: String? = null
        var retired = AtomicBoolean(false)
        fun invalidate() {
            val next = generation.incrementAndGet()
            channel.invokeMethod("generation", mapOf("session" to session, "generation" to next))
        }
        engine.platformViewsController.registry.registerViewFactory("ruffle/wp03_surface", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                val surface = PlayerView(context).apply { useController = false }
                surface.player = player
                view = surface
                return object : PlatformView {
                    override fun getView(): View = surface
                    override fun dispose() { surface.player = null; if (view === surface) view = null }
                }
            }
        })
        channel.setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            try {
                when (call.method) {
                    "play" -> {
                        val length = (call.argument<Number>("length") ?: throw IllegalArgumentException()).toLong()
                        val nextSession = call.argument<String>("session") ?: throw IllegalArgumentException()
                        require(length > 0)
                        retired.set(true)
                        invalidate()
                        player?.release()
                        session = nextSession
                        invalidate()
                        metrics.reset()
                        retired = AtomicBoolean(false)
                        val playerRetired = retired
                        val source = DataSource.Factory { ChunkSource(channel, ui, generation, permits, length, nextSession, metrics, playerRetired) }
                        player = ExoPlayer.Builder(context).build().also {
                            view?.player = it
                            it.setMediaSource(ProgressiveMediaSource.Factory(source).createMediaSource(MediaItem.fromUri("ruffle://fixture/video.mp4")))
                            it.prepare(); it.play()
                        }
                        result.success(null)
                    }
                    "seek" -> { invalidate(); player?.seekTo((call.arguments as Number).toLong()); result.success(null) }
                    "pause" -> { player?.pause(); result.success(null) }
                    "resume" -> { player?.play(); result.success(null) }
                    "testPending" -> {
                        check(context.packageName == "com.example.ruffle.wp03test")
                        val testSession = session ?: throw IllegalStateException()
                        val testRetired = retired
                        val testSize = (call.arguments as Number).toLong()
                        testState.set("pending")
                        testIo.execute {
                            val source = ChunkSource(channel, ui, generation, permits, testSize, testSession, metrics, testRetired, true)
                            try {
                                source.open(DataSpec(Uri.parse("ruffle://fixture/test.mp4")))
                                source.read(ByteArray(1), 0, 1)
                                testState.set("unexpected-response")
                            } catch (_: Exception) { testState.set("cancelled") }
                            finally { source.close() }
                        }
                        result.success(null)
                    }
                    "stop" -> { retired.set(true); invalidate(); player?.release(); player = null; view?.player = null; session = null; result.success(null) }
                    "state" -> result.success(mapOf("position" to (player?.currentPosition ?: 0L), "duration" to (player?.duration ?: 0L), "playing" to (player?.isPlaying ?: false), "error" to player?.playerError?.errorCodeName, "nativeReadCount" to metrics.count(), "nativeReadP95us" to metrics.p95(), "testPending" to testState.get()))
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { result.error("PLAYER_ERROR", "Media player operation failed", null) }
        }
        return {
            retired.set(true)
            generation.incrementAndGet()
            player?.release()
            player = null
            view?.player = null
            channel.setMethodCallHandler(null)
            testIo.shutdownNow()
        }
    }

    private class ChunkSource(
        private val channel: MethodChannel, private val ui: Handler,
        private val generation: AtomicLong, private val permits: Semaphore, private val size: Long,
        private val session: String, private val metrics: ReadMetrics, private val retired: AtomicBoolean,
        private val testProbe: Boolean = false
    ) : BaseDataSource(false) {
        private var position = 0L
        private var remaining = 0L
        private var opened = false
        private var uri: Uri? = null
        override fun getUri(): Uri? = uri
        override fun open(spec: DataSpec): Long {
            require(spec.position >= 0 && spec.position <= size)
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
            if (retired.get()) throw IOException("Media session retired")
            val started = System.nanoTime()
            val requestSize = minOf(length.toLong(), remaining, 256L * 1024).toInt()
            val token = generation.get()
            val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10)
            try {
                while (!permits.tryAcquire(25, TimeUnit.MILLISECONDS)) {
                    if (retired.get() || token != generation.get() || System.nanoTime() >= deadline) throw IOException("Media bridge cancelled or busy")
                }
            } catch (error: InterruptedException) {
                Thread.currentThread().interrupt()
                throw IOException("Media read interrupted", error)
            }
            if (retired.get() || token != generation.get()) { permits.release(); throw IOException("Media read cancelled") }
            val done = CountDownLatch(1)
            val released = AtomicBoolean(false)
            fun releasePermit() { if (released.compareAndSet(false, true)) permits.release() }
            var bytes: ByteArray? = null
            ui.post {
                if (retired.get() || token != generation.get()) { releasePermit(); done.countDown(); return@post }
                channel.invokeMethod("read", mapOf("offset" to position, "length" to requestSize, "generation" to token, "session" to session, "probe" to testProbe), object : MethodChannel.Result {
                    override fun success(result: Any?) { bytes = result as? ByteArray; releasePermit(); done.countDown() }
                    override fun error(code: String, message: String?, details: Any?) { releasePermit(); done.countDown() }
                    override fun notImplemented() { releasePermit(); done.countDown() }
                })
            }
            try {
                while (done.count != 0L) {
                    if (retired.get() || token != generation.get() || System.nanoTime() >= deadline) throw IOException("Media read cancelled or timed out")
                    done.await(25, TimeUnit.MILLISECONDS)
                }
            } catch (error: InterruptedException) {
                Thread.currentThread().interrupt()
                throw IOException("Media read interrupted", error)
            }
            if (retired.get() || token != generation.get()) throw IOException("Media read cancelled")
            val received = bytes ?: throw IOException("Media read failed")
            if (received.isEmpty() || received.size > requestSize) throw IOException("Invalid media response")
            System.arraycopy(received, 0, buffer, offset, received.size)
            position += received.size; remaining -= received.size
            bytesTransferred(received.size)
            metrics.add((System.nanoTime() - started) / 1000)
            return received.size
        }
        override fun close() { if (opened) { opened = false; transferEnded() }; uri = null }
    }

    private class ReadMetrics {
        private val samples = java.util.ArrayDeque<Long>()
        private var count = 0L
        @Synchronized fun reset() { samples.clear(); count = 0 }
        @Synchronized fun add(value: Long) { if (samples.size == 4096) samples.removeFirst(); samples.addLast(value); count++ }
        @Synchronized fun count(): Long = count
        @Synchronized fun p95(): Long { val sorted = samples.sorted(); return if (sorted.isEmpty()) 0 else sorted[((sorted.size - 1) * 95) / 100] }
    }
}
