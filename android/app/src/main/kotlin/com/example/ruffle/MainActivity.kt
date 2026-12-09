package com.example.ruffle

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.system.Os
import android.system.OsConstants
import android.util.AtomicFile
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The optional control exists only in the isolated profile-test source set.
        if (applicationContext.packageName.endsWith(".wp02test")) {
            Class.forName("com.example.ruffle.Wp02TestControl")
                .getMethod("install", FlutterEngine::class.java, android.content.Context::class.java)
                .invoke(null, flutterEngine, applicationContext)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ruffle/wp02_keystore")
            .setMethodCallHandler { call, result ->
                try {
                    val envelope = AtomicFile(File(filesDir, "wp02-key-envelope"))
                    val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                    val alias = "ruffle.wp02.envelope.v1"
                    when (call.method) {
                        "syncDirectory" -> {
                            val directory = File(call.arguments as? String ?: throw IllegalArgumentException()).canonicalFile
                            val appRoot = applicationInfo.dataDir.let { File(it).canonicalFile }
                            require(directory.path.startsWith(appRoot.path + File.separator))
                            val fd = Os.open(directory.path, OsConstants.O_RDONLY, 0)
                            try { Os.fsync(fd) } finally { Os.close(fd) }
                            result.success(null)
                        }
                        "read" -> {
                            val bytes = try { envelope.openRead().use { it.fd.sync(); it.readBytes() } }
                                catch (_: java.io.FileNotFoundException) { null }
                            if (bytes == null) {
                                result.success(null)
                            } else {
                                val directoryFd = Os.open(filesDir.absolutePath, OsConstants.O_RDONLY, 0)
                                try { Os.fsync(directoryFd) } finally { Os.close(directoryFd) }
                                require(bytes.size >= 30 && bytes[0] == 1.toByte())
                                val key = keyStore.getKey(alias, null) as? SecretKey
                                    ?: throw IllegalStateException("Keystore key unavailable")
                                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                                cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, bytes.copyOfRange(1, 13)))
                                result.success(String(cipher.doFinal(bytes.copyOfRange(13, bytes.size)), Charsets.UTF_8))
                            }
                        }
                        "write" -> {
                            val secret = call.arguments as? String ?: throw IllegalArgumentException()
                            require(secret.matches(Regex("[0-9a-f]{64}")))
                            try {
                                envelope.openRead().use { }
                                throw IllegalStateException("Envelope already exists")
                            } catch (_: java.io.FileNotFoundException) { }
                            val key = (keyStore.getKey(alias, null) as? SecretKey) ?: run {
                                val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
                                generator.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                                    .setKeySize(256).build())
                                generator.generateKey()
                            }
                            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                            cipher.init(Cipher.ENCRYPT_MODE, key)
                            require(cipher.iv.size == 12)
                            val bytes = byteArrayOf(1) + cipher.iv + cipher.doFinal(secret.toByteArray(Charsets.UTF_8))
                            val output = envelope.startWrite()
                            try {
                                output.write(bytes)
                                output.fd.sync()
                                envelope.finishWrite(output)
                            } catch (error: Exception) {
                                envelope.failWrite(output)
                                throw error
                            }
                            check(envelope.openRead().use { it.readBytes() }.contentEquals(bytes))
                            val directoryFd = Os.open(filesDir.absolutePath, OsConstants.O_RDONLY, 0)
                            try { Os.fsync(directoryFd) } finally { Os.close(directoryFd) }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("KEY_UNAVAILABLE", "Secure key is unavailable", null)
                }
            }
    }
}
