package com.example.ruffle

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaDataSource
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/** Decoder sees only bytes from this import's encrypted staging rows. */
internal class StoredMediaSource(
    private val channel: MethodChannel, private val handle: String,
    private val length: Long, private val cancelled: () -> Boolean,
) : MediaDataSource() {
    private val main = Handler(Looper.getMainLooper())
    private val closed = AtomicBoolean(false)
    private var cachedAt = -1L
    private var cached = ByteArray(0)
    override fun getSize() = length
    @Synchronized override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
        if (closed.get() || cancelled()) throw IOException("Import cancelled")
        require(position >= 0 && offset >= 0 && size >= 0 && offset <= buffer.size - size)
        if (size == 0) return 0
        if (position >= length) return -1
        val block = position / 262144 * 262144
        if (cachedAt != block) {
            check(Looper.myLooper() != Looper.getMainLooper())
            val count = minOf(262144L, length - block).toInt()
            val done = CountDownLatch(1)
            var resultBytes: ByteArray? = null
            main.post {
                if (closed.get() || cancelled()) { done.countDown(); return@post }
                channel.invokeMethod("readStored", listOf(handle, block, count), object : MethodChannel.Result {
                    override fun success(result: Any?) { resultBytes = result as? ByteArray; done.countDown() }
                    override fun error(code: String, message: String?, details: Any?) { done.countDown() }
                    override fun notImplemented() { done.countDown() }
                })
            }
            if (!done.await(10, TimeUnit.SECONDS) || closed.get() || cancelled()) throw IOException("Encrypted import read unavailable")
            val bytes = resultBytes ?: throw IOException("Encrypted import read failed")
            if (bytes.size != count) throw IOException("Invalid encrypted import range")
            cached = bytes; cachedAt = block
        }
        val start = (position - block).toInt()
        val count = minOf(size, cached.size - start)
        System.arraycopy(cached, start, buffer, offset, count)
        return count
    }
    @Synchronized override fun close() { closed.set(true); cached = ByteArray(0); cachedAt = -1 }
}

internal object StoredMediaProbe {
    private fun stream(source: MediaDataSource) = object : InputStream() {
        var position = 0L
        private val one = ByteArray(1)
        override fun read(): Int { val count = read(one, 0, 1); return if (count < 0) -1 else one[0].toInt() and 255 }
        override fun read(bytes: ByteArray, offset: Int, size: Int): Int {
            val count = source.readAt(position, bytes, offset, size)
            if (count > 0) position += count
            return count
        }
    }
    fun inspect(source: MediaDataSource): Map<String, Any> {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        stream(source).use { BitmapFactory.decodeStream(it, null, bounds) }
        val mime = bounds.outMimeType
        if (mime in setOf("image/jpeg", "image/png", "image/gif")) {
            val gif = mime == "image/gif"
            val bound = if (gif) 1024 else 4096
            require(bounds.outWidth in 1..bound && bounds.outHeight in 1..bound)
            val duration = if (gif) stream(source).buffered(64 * 1024).use { GifLimits.inspect(it) } else 0
            val bitmap = stream(source).use { BitmapFactory.decodeStream(it) } ?: error("Invalid staged image")
            val thumbnail = try { thumbnail(bitmap) } finally { bitmap.recycle() }
            return mapOf("kind" to if (gif) "animation" else "image", "mime" to mime!!,
                "byteLength" to source.size, "width" to bounds.outWidth, "height" to bounds.outHeight,
                "durationMs" to duration, "thumbnail" to thumbnail)
        }
        val extractor = MediaExtractor()
        val retriever = MediaMetadataRetriever()
        try {
            extractor.setDataSource(source)
            var width = 0; var height = 0; var duration = 0L; var count = 0
            for (index in 0 until extractor.trackCount) {
                val track = extractor.getTrackFormat(index)
                when (track.getString(MediaFormat.KEY_MIME)) {
                    "video/avc" -> { count++; width = track.getInteger(MediaFormat.KEY_WIDTH); height = track.getInteger(MediaFormat.KEY_HEIGHT); duration = track.getLong(MediaFormat.KEY_DURATION) / 1000 }
                    "audio/mp4a-latm" -> Unit
                    else -> error("Unsupported staged codec")
                }
            }
            require(count == 1 && width in 1..1920 && height in 1..1920 && minOf(width,height) <= 1080 && duration in 1..60000)
            retriever.setDataSource(source)
            require(retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_MIMETYPE) == "video/mp4")
            val frame = retriever.getScaledFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, 256, 256) ?: error("Staged video cannot decode")
            val thumbnail = try { thumbnail(frame) } finally { frame.recycle() }
            return mapOf("kind" to "video", "mime" to "video/mp4", "byteLength" to source.size,
                "width" to width, "height" to height, "durationMs" to duration, "thumbnail" to thumbnail)
        } finally { extractor.release(); retriever.release() }
    }
    private fun thumbnail(bitmap: Bitmap): ByteArray {
        val scale = minOf(1.0, 256.0 / maxOf(bitmap.width, bitmap.height))
        val small = Bitmap.createScaledBitmap(bitmap, maxOf(1, (bitmap.width*scale).toInt()), maxOf(1, (bitmap.height*scale).toInt()), true)
        return try { ByteArrayOutputStream().use {
            require(small.compress(Bitmap.CompressFormat.JPEG,75,it))
            it.toByteArray().also { bytes -> require(bytes.size in 1..262144) }
        } } finally { if (small !== bitmap) small.recycle() }
    }
}
