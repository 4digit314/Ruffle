package com.example.ruffle

import android.content.Context
import android.os.FileObserver
import android.system.Os
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.nio.file.Files
import java.util.Collections
import java.util.concurrent.Executors

/** Synthetic-only observation of app-private named files, never an OS-wide claim. */
object Wp03Inspection {
    fun install(engine: FlutterEngine, context: Context): () -> Unit {
        require(context.packageName == "com.example.ruffle.wp03test")
        val io = Executors.newSingleThreadExecutor()
        val observers = mutableListOf<FileObserver>()
        val events = Collections.synchronizedList(mutableListOf<String>())
        val overflow = java.util.concurrent.atomic.AtomicBoolean(false)
        val root = File(context.applicationInfo.dataDir)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/wp03_inspect")
        fun stop() { observers.forEach { it.stopWatching() }; observers.clear() }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "watch" -> {
                    try {
                    stop(); events.clear(); overflow.set(false)
                    root.walkTopDown().onFail { _, error -> throw error }.filter { it.isDirectory && !Files.isSymbolicLink(it.toPath()) }.forEach { directory ->
                        val observer = object : FileObserver(directory, CREATE or MOVED_TO) {
                            override fun onEvent(event: Int, path: String?) {
                                if (path != null) synchronized(events) { if (events.size < 4096) events.add(path) else overflow.set(true) }
                            }
                        }
                        observer.startWatching(); observers.add(observer)
                    }
                    val probe = File(context.cacheDir, "wp03-watch-control")
                    if (probe.exists()) { stop(); result.error("WATCH_ERROR", "Unexpected existing control file", null) }
                    else {
                        probe.writeText("synthetic")
                        io.execute {
                            val deadline = System.nanoTime() + 2_000_000_000L
                            while (System.nanoTime() < deadline && !events.contains(probe.name)) Thread.sleep(10)
                            val found = events.contains(probe.name)
                            probe.delete()
                            events.clear()
                            android.os.Handler(android.os.Looper.getMainLooper()).post { if (found) result.success(observers.size) else result.error("WATCH_ERROR", "Control event not observed", null) }
                        }
                    }
                    } catch (_: Exception) {
                        stop()
                        result.error("WATCH_ERROR", "Private file watch failed", null)
                    }
                }
                "scan" -> {
                    val needle = call.arguments as? ByteArray
                    if (needle == null || needle.size != 64) { result.error("SCAN_ERROR", "Invalid synthetic marker", null) }
                    else io.execute {
                        try {
                            val matches = mutableListOf<String>()
                            root.walkTopDown().onFail { _, error -> throw error }.filter { it.isFile && !Files.isSymbolicLink(it.toPath()) }.forEach { file ->
                                if (contains(file, needle)) matches.add(file.relativeTo(root).path)
                            }
                            val descriptors = File("/proc/self/fd").listFiles() ?: throw java.io.IOException("Cannot list descriptors")
                            val fds = descriptors.mapNotNull { fd ->
                                try { Os.readlink(fd.path) } catch (error: android.system.ErrnoException) {
                                    if (error.errno == android.system.OsConstants.ENOENT) null else throw error
                                }
                            }.filter { it.contains("etilqs") || it.contains("(deleted)") }
                            val names = synchronized(events) { events.toList() }
                            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(mapOf("matches" to matches, "temporaryFds" to fds, "createdNames" to names, "overflow" to overflow.get(), "watchedDirectories" to observers.size)) }
                        } catch (_: Exception) { android.os.Handler(android.os.Looper.getMainLooper()).post { result.error("SCAN_ERROR", "Private storage inspection failed", null) } }
                    }
                }
                "stop" -> { stop(); result.success(null) }
                else -> result.notImplemented()
            }
        }
        return { stop(); channel.setMethodCallHandler(null); io.shutdownNow() }
    }

    private fun contains(file: File, needle: ByteArray): Boolean {
        FileInputStream(file).use { input ->
            val buffer = ByteArray(64 * 1024 + needle.size - 1)
            var carry = 0
            while (true) {
                val count = input.read(buffer, carry, buffer.size - carry)
                if (count < 0) return false
                val size = carry + count
                for (index in 0..(size - needle.size)) {
                    var match = true
                    for (j in needle.indices) if (buffer[index + j] != needle[j]) { match = false; break }
                    if (match) return true
                }
                carry = minOf(needle.size - 1, size)
                System.arraycopy(buffer, size - carry, buffer, 0, carry)
            }
        }
    }
}
