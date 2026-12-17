package com.example.ruffle

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.system.Os
import android.system.OsConstants
import android.util.AtomicFile
import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterFragmentActivity() {
    private var winterEffects: WinterEffects? = null
    fun pauseMedia() { mediaPlayerBridge?.pause() }
    fun testMediaInterruption() { mediaPlayerBridge?.testInterruption() }
    fun testMediaFailure() { mediaPlayerBridge?.testFailure() }
    private var wp05: Wp05Probe? = null
    private var mediaPlayerBridge: MediaPlayerBridge? = null
    private var mediaImportBridge: MediaImportBridge? = null
    private var adminCredentialResult: MethodChannel.Result? = null
    private var adminCredentialCancellation: android.os.CancellationSignal? = null

    override fun onResume() {
        super.onResume()
        wp05?.foreground()
    }

    override fun onPause() {
        winterEffects?.pause()
        mediaPlayerBridge?.stop()
        wp05?.pause()
        super.onPause()
    }
    private var wp03Selection: MethodChannel.Result? = null
    private val wp03Input = java.util.concurrent.atomic.AtomicReference<java.io.InputStream?>()
    private val wp03Pending = java.util.concurrent.atomic.AtomicReference<MethodChannel.Result?>()
    private val wp03Epoch = java.util.concurrent.atomic.AtomicLong()
    private val wp03Io = java.util.concurrent.Executors.newSingleThreadExecutor()
    private val wp03Closer = java.util.concurrent.Executors.newSingleThreadExecutor()
    private var wp03Dispose: (() -> Unit)? = null
    private var wp03InspectionDispose: (() -> Unit)? = null

    private fun cancelWp03Input() {
        wp03Epoch.incrementAndGet()
        wp03Pending.getAndSet(null)?.error("CANCELLED", "Media import cancelled", null)
        val stream = wp03Input.getAndSet(null)
        if (stream != null) wp03Closer.execute { try { stream.close() } catch (_: Exception) { } }
    }

    override fun onDestroy() {
        winterEffects?.dispose()
        winterEffects = null
        mediaImportBridge?.dispose()
        mediaImportBridge = null
        mediaPlayerBridge?.dispose()
        mediaPlayerBridge = null
        adminCredentialCancellation?.cancel()
        adminCredentialCancellation = null
        adminCredentialResult?.success("cancelled")
        adminCredentialResult = null
        cancelWp03Input()
        wp03Dispose?.invoke()
        wp03InspectionDispose?.invoke()
        wp03Io.shutdownNow()
        wp03Closer.shutdown()
        super.onDestroy()
    }

    @Deprecated("Android activity result callback used by this feasibility probe")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (mediaImportBridge?.activityResult(requestCode, resultCode, data) == true) return
        if (requestCode == 9303) {
            val result = wp03Selection
            wp03Selection = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) { result?.success(false); return }
            if (result == null) return
            val uri = data.data!!
            val epoch = wp03Epoch.get()
            wp03Pending.set(result)
            wp03Io.execute {
                try {
                    val stream = contentResolver.openInputStream(uri) ?: throw IllegalStateException()
                    runOnUiThread {
                        if (epoch == wp03Epoch.get() && wp03Pending.compareAndSet(result, null)) {
                            wp03Input.set(stream)
                            result.success(true)
                        } else {
                            try { wp03Closer.execute { try { stream.close() } catch (_: Exception) { } } }
                            catch (_: java.util.concurrent.RejectedExecutionException) { Thread { try { stream.close() } catch (_: Exception) { } }.start() }
                        }
                    }
                } catch (_: Exception) {
                    runOnUiThread { if (wp03Pending.compareAndSet(result, null)) result.error("IMPORT_ERROR", "Cannot open selected local media", null) }
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val owners = DatabaseOwnerRegistry.process
        flutterEngine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() { owners.releaseOwner(flutterEngine) }
            override fun onEngineWillDestroy() { owners.releaseOwner(flutterEngine) }
        })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ruffle/database_owner")
            .setMethodCallHandler { call, result ->
                try {
                    val rawPath = if (call.method == "acquire") call.arguments as? String
                        else call.argument<String>("path")
                    val path = File(rawPath ?: throw IllegalArgumentException()).canonicalFile.path
                    val root = File(applicationInfo.dataDir).canonicalFile.path
                    require(path.startsWith(root + File.separator))
                    when (call.method) {
                        "acquire" -> result.success(owners.acquire(path, flutterEngine))
                        "release" -> {
                            val token = call.argument<String>("token") ?: throw IllegalArgumentException()
                            owners.release(path, token, flutterEngine)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("OWNER_UNAVAILABLE", "Database ownership unavailable", null)
                }
            }
        winterEffects = WinterEffects(flutterEngine)
        if (packageName == "com.example.ruffle.m8test") {
            Class.forName("com.example.ruffle.M8WinterTestControl")
                .getMethod("install", FlutterEngine::class.java, Activity::class.java, WinterEffects::class.java)
                .invoke(null, flutterEngine, this, winterEffects)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ruffle/database_space")
            .setMethodCallHandler { call, result ->
                if (call.method != "availableBytes") { result.notImplemented(); return@setMethodCallHandler }
                try {
                    val path = call.arguments as? String ?: throw IllegalArgumentException()
                    result.success(android.os.StatFs(path).availableBytes)
                } catch (_: Exception) { result.error("STORAGE_UNAVAILABLE", "Cannot inspect available storage", null) }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ruffle/admin_credential")
            .setMethodCallHandler { call, result ->
                if (call.method != "authenticate") { result.notImplemented(); return@setMethodCallHandler }
                if (adminCredentialResult != null) { result.success("unavailable"); return@setMethodCallHandler }
                try {
                    val manager = getSystemService(android.app.KeyguardManager::class.java)
                    if (!manager.isDeviceSecure) { result.success("unavailable"); return@setMethodCallHandler }
                    val builder = android.hardware.biometrics.BiometricPrompt.Builder(this).setTitle("Unlock admin")
                    if (android.os.Build.VERSION.SDK_INT >= 30) {
                        builder.setAllowedAuthenticators(android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL)
                    } else {
                        @Suppress("DEPRECATION")
                        builder.setDeviceCredentialAllowed(true)
                    }
                    val cancellation = android.os.CancellationSignal()
                    adminCredentialResult = result
                    adminCredentialCancellation = cancellation
                    builder.build().authenticate(cancellation, mainExecutor, object : android.hardware.biometrics.BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(authResult: android.hardware.biometrics.BiometricPrompt.AuthenticationResult) {
                            val pending = adminCredentialResult; adminCredentialResult = null; adminCredentialCancellation = null
                            pending?.success("success")
                        }
                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                            val pending = adminCredentialResult; adminCredentialResult = null; adminCredentialCancellation = null
                            pending?.success("cancelled")
                        }
                    })
                } catch (_: Exception) { adminCredentialResult = null; adminCredentialCancellation = null; result.success("unavailable") }
            }
        PresentationPlatform(this, flutterEngine)
        mediaPlayerBridge = MediaPlayerBridge(flutterEngine, this)
        mediaImportBridge = MediaImportBridge(this, flutterEngine)
        wp05 = Wp05Probe(this, flutterEngine)
        wp03Dispose = Wp03Player.install(flutterEngine, this)
        if (packageName == "com.example.ruffle.m6release") {
            Class.forName("com.example.ruffle.M6TestControl")
                .getMethod("install", FlutterEngine::class.java, MainActivity::class.java)
                .invoke(null, flutterEngine, this)
        }
        if (packageName == "com.example.ruffle.wp03test") wp03InspectionDispose = Wp03Inspection.install(flutterEngine, this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ruffle/wp03_import")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "choose" -> {
                        if (wp03Selection != null) { result.error("BUSY", "Picker already open", null) }
                        else {
                            wp03Selection = result
                            try {
                                startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("video/mp4").putExtra(Intent.EXTRA_LOCAL_ONLY, true), 9303)
                            } catch (_: Exception) { wp03Selection = null; result.error("PICKER_ERROR", "Picker unavailable", null) }
                        }
                    }
                    "next" -> {
                        if (!wp03Pending.compareAndSet(null, result)) { result.error("BUSY", "Media source busy", null); return@setMethodCallHandler }
                        wp03Io.execute {
                            try {
                                val buffer = ByteArray(256 * 1024)
                                val count = (wp03Input.get() ?: throw IllegalStateException()).read(buffer)
                                runOnUiThread { if (wp03Pending.compareAndSet(result, null)) result.success(if (count < 0) null else buffer.copyOf(count)) }
                            } catch (_: Exception) { runOnUiThread { if (wp03Pending.compareAndSet(result, null)) result.error("IMPORT_ERROR", "Media read failed", null) } }
                        }
                    }
                    "close", "cancel" -> { cancelWp03Input(); result.success(null) }
                    else -> result.notImplemented()
                }
            }
        if (packageName == "com.example.ruffle.wp08vault" || packageName == "com.example.ruffle.wp08invalid") {
            Class.forName("com.example.ruffle.Wp08VaultTestControl")
                .getMethod("install", FlutterEngine::class.java, android.content.Context::class.java)
                .invoke(null, flutterEngine, applicationContext)
        }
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ruffle/database_key")
            .setMethodCallHandler { call, result ->
                try {
                    val envelope = AtomicFile(File(filesDir, "database-key-envelope-v1"))
                    val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                    val alias = "ruffle.database.envelope.v1"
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
