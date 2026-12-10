package com.example.ruffle

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.util.Date
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Compiled only in profile APKs; changes only the isolated test package's key. */
object Wp08VaultTestControl {
    private var limitedKey: SecretKey? = null

    @JvmStatic
    fun install(engine: FlutterEngine, context: Context) {
        check(context.packageName == "com.example.ruffle.wp08vault" || context.packageName == "com.example.ruffle.wp08invalid")
        MethodChannel(engine.dartExecutor.binaryMessenger, "ruffle/wp08_vault_test")
            .setMethodCallHandler { call, result ->
                if (call.method == "packageName") { result.success(context.packageName); return@setMethodCallHandler }
                if (context.packageName == "com.example.ruffle.wp08invalid") {
                    try {
                        val alias = "ruffle.database.envelope.v1"
                        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                        when (call.method) {
                            "prepareLimitedKey" -> {
                                check(android.os.Build.VERSION.SDK_INT >= 31)
                                check(!store.containsAlias(alias))
                                check(!java.io.File(context.filesDir, "database-key-envelope-v1").exists())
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
                                    result.error("NOT_INVALIDATED", "Limited key remains usable", null)
                                } catch (error: android.security.keystore.KeyPermanentlyInvalidatedException) {
                                    result.success(error.javaClass.simpleName)
                                }
                            }
                            else -> result.notImplemented()
                        }
                    } catch (_: Exception) {
                        result.error("TEST_CONTROL_FAILED", "Isolated invalidation test failed", null)
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "expireKey") { result.notImplemented(); return@setMethodCallHandler }
                try {
                    val alias = "ruffle.database.envelope.v1"
                    val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                    check(store.containsAlias(alias))
                    store.deleteEntry(alias)
                    val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
                    generator.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                        .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                        .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                        .setKeySize(256)
                        .setKeyValidityEnd(Date(System.currentTimeMillis() - 1000)).build())
                    generator.generateKey()
                    try {
                        val key = store.getKey(alias, null) as SecretKey
                        Cipher.getInstance("AES/GCM/NoPadding").init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, ByteArray(12)))
                        result.error("NOT_EXPIRED", "Keystore accepted expired test key", null)
                    } catch (error: java.security.InvalidKeyException) {
                        result.success(error.javaClass.simpleName)
                    }
                } catch (_: Exception) {
                    result.error("TEST_CONTROL_FAILED", "Isolated key test failed", null)
                }
            }
    }
}
