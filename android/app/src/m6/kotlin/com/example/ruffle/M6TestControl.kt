package com.example.ruffle

import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.media.AudioManager
import android.media.AudioFocusRequest
import android.media.AudioAttributes
import android.os.Debug
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import androidx.annotation.Keep

/** Included only by the explicit isolated-release build flag. Never changes device credentials. */
@Keep
object M6TestControl {
    private var limitedKey: SecretKey? = null
    private var competingFocus: AudioFocusRequest? = null

    @JvmStatic
    fun install(engine: FlutterEngine, activity: MainActivity) {
        check(activity.packageName == "com.example.ruffle.m6release")
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/m6_test")
            .setMethodCallHandler { call, result ->
                try {
                    val alias = "ruffle.database.envelope.v1"
                    val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                    when (call.method) {
                        "competeForAudioFocus" -> {
                            check(competingFocus == null)
                            val audio = activity.getSystemService(AudioManager::class.java)
                            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                                .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build())
                                .setOnAudioFocusChangeListener { }.build()
                            check(audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
                            competingFocus = request
                            result.success(true)
                        }
                        "releaseAudioFocus" -> {
                            competingFocus?.let { activity.getSystemService(AudioManager::class.java).abandonAudioFocusRequest(it) }
                            competingFocus = null
                            result.success(null)
                        }
                        "physicalNetworkCount" -> {
                            val connectivity = activity.getSystemService(ConnectivityManager::class.java)
                            @Suppress("DEPRECATION")
                            result.success(connectivity.allNetworks.count { network ->
                                val capabilities = connectivity.getNetworkCapabilities(network)
                                capabilities == null || !capabilities.hasTransport(NetworkCapabilities.TRANSPORT_VPN)
                            })
                        }
                        "memory" -> {
                            val info = Debug.MemoryInfo()
                            Debug.getMemoryInfo(info)
                            result.success(info.memoryStats + mapOf("total_pss_kib" to info.totalPss.toString()))
                        }
                        "prepareLimitedKey" -> {
                            check(android.os.Build.VERSION.SDK_INT >= 31)
                            check(!store.containsAlias(alias))
                            check(!File(activity.filesDir, "database-key-envelope-v1").exists())
                            val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
                            generator.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                                .setKeySize(256).setMaxUsageCount(2).build())
                            limitedKey = generator.generateKey()
                            result.success(true)
                        }
                        "verifyInvalidation" -> {
                            val key = checkNotNull(limitedKey)
                            try {
                                Cipher.getInstance("AES/GCM/NoPadding").init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, ByteArray(12)))
                                result.error("NOT_INVALIDATED", "Limited test key remains usable", null)
                            } catch (error: android.security.keystore.KeyPermanentlyInvalidatedException) {
                                result.success(error.javaClass.simpleName)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("M6_TEST_FAILED", "Isolated release test control failed", null)
                }
            }
    }
}
