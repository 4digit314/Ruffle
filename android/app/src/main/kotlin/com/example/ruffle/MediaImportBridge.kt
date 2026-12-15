package com.example.ruffle

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference

/** Local provider streams and bounded in-memory normalization; no plaintext files. */
class MediaImportBridge(private val activity: Activity, engine: FlutterEngine) {
    companion object { const val REQUEST = 9316; const val MAX = 100L * 1024 * 1024 }
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/media_import")
    private val io = Executors.newSingleThreadExecutor()
    private val closer = Executors.newSingleThreadExecutor()
    private val input = AtomicReference<InputStream?>()
    private val pending = AtomicReference<MethodChannel.Result?>()
    private val epoch = AtomicLong()
    private var handle: String? = null
    private var choosing = false

    init { channel.setMethodCallHandler { call, result ->
        when (call.method) {
            "interruptPlayback", "failPlayback" -> {
                if (activity.packageName != "com.example.ruffle.m5test") result.notImplemented()
                else {
                    if (call.method == "interruptPlayback") (activity as MainActivity).testMediaInterruption() else (activity as MainActivity).testMediaFailure()
                    result.success(null)
                }
            }
            "memory" -> {
                if (activity.packageName != "com.example.ruffle.m5test") result.notImplemented()
                else { val memory = android.os.Debug.MemoryInfo(); android.os.Debug.getMemoryInfo(memory); result.success(memory.totalPss) }
            }
            "fixture" -> {
                if (activity.packageName != "com.example.ruffle.m5test") { result.notImplemented(); return@setMethodCallHandler }
                val name = call.arguments as? String
                if (name !in setOf("still", "drift", "aurora", "gif", "unsupported", "oversize", "gif-long", "gif-wide", "hevc")) {
                    result.error("FIXTURE", "Unknown fixture", null)
                } else if (handle != null || !pending.compareAndSet(null, result)) {
                    result.error("BUSY", "Selection already active", null)
                } else activityResult(REQUEST, Activity.RESULT_OK, Intent().setData(Uri.parse("content://${activity.packageName}.fixture/$name")))
            }
            "choose" -> {
                if (choosing || handle != null || !pending.compareAndSet(null, result)) {
                    result.error("BUSY", "Finish or cancel the current import first", null)
                } else {
                    choosing = true
                    try { activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                        .putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png", "image/gif", "video/mp4"))
                        .putExtra(Intent.EXTRA_LOCAL_ONLY, true), REQUEST)
                    } catch (_: Exception) { choosing = false; pending.getAndSet(null)?.error("PICKER", "Local picker unavailable", null) }
                }
            }
            "next" -> {
                if (call.arguments != handle || handle == null) result.error("CANCELLED", "Selection expired", null)
                else if (!pending.compareAndSet(null, result)) result.error("BUSY", "Read already pending", null)
                else {
                    val generation = epoch.get()
                    io.execute {
                        try {
                            val buffer = ByteArray(256 * 1024)
                            val count = (input.get() ?: error("No selection")).read(buffer)
                            activity.runOnUiThread {
                                if (generation == epoch.get() && pending.compareAndSet(result, null))
                                    result.success(if (count < 0) null else buffer.copyOf(count))
                            }
                        } catch (_: Exception) { activity.runOnUiThread { if (pending.compareAndSet(result, null)) result.error("SOURCE", "Cannot read local media", null) } }
                    }
                }
            }
            "verify" -> {
                val arguments = call.arguments as? Map<*, *>
                val length = (arguments?.get("length") as? Number)?.toLong()
                val selected = handle
                if (selected == null || arguments?.get("handle") != selected || length == null || length !in 1..MAX) {
                    result.error("CANCELLED", "Selection unavailable", null)
                } else if (!pending.compareAndSet(null, result)) result.error("BUSY", "Source busy", null)
                else {
                    val generation = epoch.get()
                    io.execute {
                        val stored = StoredMediaSource(channel, selected, length) { generation != epoch.get() }
                        try {
                            val metadata = StoredMediaProbe.inspect(stored)
                            activity.runOnUiThread { if (generation == epoch.get() && pending.compareAndSet(result, null)) result.success(metadata) }
                        } catch (_: Exception) {
                            activity.runOnUiThread { if (pending.compareAndSet(result, null)) result.error("UNSUPPORTED", "Encrypted staged media failed decoder validation", null) }
                        } finally { stored.close() }
                    }
                }
            }
            "close" -> { if (call.arguments == handle) cancel(); result.success(null) }
            "cancel" -> { cancel(); result.success(null) }
            else -> result.notImplemented()
        }
    } }

    fun activityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != REQUEST) return false
        choosing = false
        val result = pending.get() ?: return true
        val uri = data?.data
        if (code != Activity.RESULT_OK || uri == null) { pending.getAndSet(null)?.success(null); return true }
        val generation = epoch.get()
        io.execute {
            var opened: InputStream? = null
            try {
                val prepared = prepare(uri)
                opened = prepared.second
                activity.runOnUiThread {
                    if (generation == epoch.get() && pending.compareAndSet(result, null)) {
                        handle = UUID.randomUUID().toString()
                        input.set(prepared.second)
                        result.success(prepared.first + mapOf("handle" to handle))
                    } else closeLater(prepared.second)
                }
            } catch (_: Exception) {
                opened?.let { closeLater(it) }
                activity.runOnUiThread { if (pending.compareAndSet(result, null)) result.error("UNSUPPORTED", "Choose a local JPEG/PNG, GIF up to 15 s / 1024 pixels, or H.264/AAC MP4 up to 60 s / 1080p / 100 MiB", null) }
            }
        }
        return true
    }

    private fun prepare(uri: Uri): Pair<Map<String, Any>, InputStream> {
        val resolver = activity.contentResolver
        val length = resolver.openAssetFileDescriptor(uri, "r")!!.use { it.length }
        require(length in 1..MAX) { "Unknown or excessive local length" }
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, options) }
        if (options.outMimeType in setOf("image/jpeg", "image/png", "image/gif")) {
            val mime = options.outMimeType ?: error("Unknown image type")
            val gif = mime == "image/gif"
            require(options.outWidth > 0 && options.outHeight > 0 && options.outWidth.toLong() * options.outHeight <= 64_000_000)
            val duration = if (gif) resolver.openInputStream(uri)!!.buffered(64 * 1024).use { GifLimits.inspect(it) } else 0
            if (gif) require(options.outWidth <= 1024 && options.outHeight <= 1024)
            val bound = if (gif) 1024 else 4096
            var sample = 1
            while (options.outWidth / sample > bound || options.outHeight / sample > bound) sample *= 2
            val decoded = resolver.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null,
                BitmapFactory.Options().apply { inSampleSize = sample; inPreferredConfig = Bitmap.Config.ARGB_8888 }) } ?: error("Decode failed")
            val orientation = if (mime == "image/jpeg") resolver.openInputStream(uri)!!.use {
                ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
            } else ExifInterface.ORIENTATION_NORMAL
            val matrix = Matrix().apply {
                when (orientation) {
                    ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> setScale(-1f, 1f)
                    ExifInterface.ORIENTATION_ROTATE_180 -> setRotate(180f)
                    ExifInterface.ORIENTATION_FLIP_VERTICAL -> setScale(1f, -1f)
                    ExifInterface.ORIENTATION_TRANSPOSE -> { setRotate(90f); postScale(-1f, 1f) }
                    ExifInterface.ORIENTATION_ROTATE_90 -> setRotate(90f)
                    ExifInterface.ORIENTATION_TRANSVERSE -> { setRotate(270f); postScale(-1f, 1f) }
                    ExifInterface.ORIENTATION_ROTATE_270 -> setRotate(270f)
                }
            }
            val bitmap = if (matrix.isIdentity) decoded else Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true).also { if (it !== decoded) decoded.recycle() }
            try {
                val thumb = thumbnail(bitmap)
                val normalized = if (sample > 1 || !matrix.isIdentity) ByteArrayOutputStream().use {
                    require(bitmap.compress(if (mime == "image/png") Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG, 90, it))
                    it.toByteArray().also { bytes -> require(bytes.size.toLong() <= MAX) }
                } else null
                val stream = normalized?.let { ByteArrayInputStream(it) } ?: resolver.openInputStream(uri)!!
                return Pair(mapOf("kind" to if (gif) "animation" else "image", "mime" to mime,
                    "byteLength" to (normalized?.size?.toLong() ?: length), "width" to bitmap.width,
                    "height" to bitmap.height, "durationMs" to duration, "thumbnail" to thumb), stream)
            } finally { bitmap.recycle() }
        }
        val extractor = MediaExtractor()
        val retriever = MediaMetadataRetriever()
        try {
            extractor.setDataSource(activity, uri, null)
            var width = 0; var height = 0; var duration = 0L; var videoTracks = 0
            for (index in 0 until extractor.trackCount) {
                val track = extractor.getTrackFormat(index)
                when (track.getString(MediaFormat.KEY_MIME)) {
                    "video/avc" -> {
                        videoTracks++
                        width = track.getInteger(MediaFormat.KEY_WIDTH); height = track.getInteger(MediaFormat.KEY_HEIGHT)
                        duration = track.getLong(MediaFormat.KEY_DURATION) / 1000
                    }
                    "audio/mp4a-latm" -> Unit
                    else -> error("Unsupported codec")
                }
            }
            require(videoTracks == 1 && duration in 1..60000 && width in 1..1920 && height in 1..1920 && minOf(width, height) <= 1080)
            retriever.setDataSource(activity, uri)
            require(retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_MIMETYPE) == "video/mp4")
            val frame = retriever.getScaledFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, 256, 256) ?: error("No decodable frame")
            val thumb = try { thumbnail(frame) } finally { frame.recycle() }
            return Pair(mapOf("kind" to "video", "mime" to "video/mp4", "byteLength" to length,
                "width" to width, "height" to height, "durationMs" to duration, "thumbnail" to thumb), resolver.openInputStream(uri)!!)
        } finally { extractor.release(); retriever.release() }
    }

    private fun thumbnail(bitmap: Bitmap): ByteArray {
        val scale = minOf(1.0, 256.0 / maxOf(bitmap.width, bitmap.height))
        val small = Bitmap.createScaledBitmap(bitmap, maxOf(1, (bitmap.width * scale).toInt()), maxOf(1, (bitmap.height * scale).toInt()), true)
        return try { ByteArrayOutputStream().use { require(small.compress(Bitmap.CompressFormat.JPEG, 75, it)); it.toByteArray().also { bytes -> require(bytes.size <= 256 * 1024) } } }
        finally { if (small !== bitmap) small.recycle() }
    }
    private fun closeLater(stream: InputStream) {
        val close = Runnable { try { stream.close() } catch (_: Exception) {} }
        try { closer.execute(close) } catch (_: java.util.concurrent.RejectedExecutionException) { Thread(close, "ruffle-import-close").start() }
    }
    private fun cancel() { epoch.incrementAndGet(); choosing = false; handle = null; pending.getAndSet(null)?.error("CANCELLED", "Import cancelled", null); input.getAndSet(null)?.let { closeLater(it) } }
    fun dispose() { channel.setMethodCallHandler(null); cancel(); io.shutdownNow(); closer.shutdown() }
}

/** Streaming GIF structure/duration check. Never buffers compressed frames. */
internal object GifLimits {
    fun inspect(input: InputStream): Int {
        var consumed = 0L
        fun byte(): Int { require(++consumed <= MediaImportBridge.MAX); return input.read().also { require(it >= 0) } }
        fun word(): Int = byte() or (byte() shl 8)
        fun skip(count: Int) { repeat(count) { byte() } }
        fun blocks() { while (true) { val count = byte(); if (count == 0) break; skip(count) } }
        val signature = ByteArray(6) { byte().toByte() }.toString(Charsets.US_ASCII)
        require(signature == "GIF87a" || signature == "GIF89a")
        val width = word(); val height = word(); require(width in 1..1024 && height in 1..1024)
        val packed = byte(); skip(2)
        if (packed and 128 != 0) skip(3 * (1 shl ((packed and 7) + 1)))
        var delay = 10; var total = 0; var frames = 0
        while (true) {
            when (byte()) {
                0x3b -> { require(frames > 0); return total }
                0x21 -> {
                    if (byte() == 0xf9) {
                        require(byte() == 4); byte(); delay = maxOf(10, word() * 10); byte(); require(byte() == 0)
                    } else blocks()
                }
                0x2c -> {
                    val left = word(); val top = word(); val w = word(); val h = word()
                    require(w > 0 && h > 0 && left + w <= width && top + h <= height)
                    val flags = byte(); if (flags and 128 != 0) skip(3 * (1 shl ((flags and 7) + 1)))
                    require(byte() in 2..8); blocks(); total += delay; frames++; delay = 10
                    require(total <= 15000 && frames <= 1500)
                }
                else -> error("Invalid GIF structure")
            }
        }
    }
}
