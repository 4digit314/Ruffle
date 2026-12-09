package com.example.ruffle

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.content.Context
import android.os.FileObserver
import android.util.AtomicFile
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.io.File
import java.util.Collections
import java.util.Date
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Present only in the isolated profile-test APK, never in release builds. */
object Wp02TestControl {
    @JvmStatic
    fun install(engine: FlutterEngine, context: Context) {
        check(context.packageName == "com.example.ruffle.wp02test")
        val observers = mutableListOf<FileObserver>()
        val created = Collections.synchronizedList(mutableListOf<String>())
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/wp02_test_control")
            .setMethodCallHandler { call, result ->
                try {
                    val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                    val alias = "ruffle.wp02.envelope.v1"
                    when (call.method) {
                        "packageName" -> result.success(context.packageName)
                        "startFileWatch" -> {
                            check(observers.isEmpty())
                            created.clear()
                            File(context.applicationInfo.dataDir).walkTopDown()
                                .filter { it.isDirectory && !java.nio.file.Files.isSymbolicLink(it.toPath()) }
                                .forEach { directory ->
                                    val observer = object : FileObserver(directory, FileObserver.CREATE or FileObserver.MOVED_TO) {
                                        override fun onEvent(event: Int, path: String?) {
                                            if (path != null) created.add(path)
                                        }
                                    }
                                    observer.startWatching()
                                    observers.add(observer)
                                }
                            check(observers.isNotEmpty())
                            result.success(observers.size)
                        }
                        "stopFileWatch" -> {
                            observers.forEach { it.stopWatching() }
                            observers.clear()
                            result.success(synchronized(created) { created.toList() })
                        }
                        "clearFileWatch" -> {
                            check(observers.isNotEmpty())
                            created.clear()
                            result.success(null)
                        }
                        "fileWatchEvents" -> result.success(synchronized(created) { created.toList() })
                        "resetFixture" -> {
                            observers.forEach { it.stopWatching() }
                            observers.clear()
                            if (store.containsAlias(alias)) store.deleteEntry(alias)
                            AtomicFile(File(context.filesDir, "wp02-key-envelope")).delete()
                            result.success(null)
                        }
                        "expireKey" -> {
                            check(store.containsAlias(alias))
                            store.deleteEntry(alias)
                            val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
                            generator.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                                .setKeySize(256)
                                .setKeyValidityEnd(Date(System.currentTimeMillis() - 1000))
                                .build())
                            generator.generateKey()
                            try {
                                val key = store.getKey(alias, null) as SecretKey
                                Cipher.getInstance("AES/GCM/NoPadding").init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, ByteArray(12)))
                                result.error("NOT_EXPIRED", "Keystore accepted expired test key", null)
                            } catch (error: java.security.InvalidKeyException) {
                                result.success(error.javaClass.simpleName)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("TEST_CONTROL_FAILED", "Isolated test control failed", null)
                }
            }
    }
}
