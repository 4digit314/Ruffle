package com.example.ruffle

import android.content.ContentProvider
import android.content.ContentValues
import android.content.res.AssetFileDescriptor
import android.database.Cursor
import android.net.Uri

/** APK-backed synthetic local provider; excluded from release, never a temp file. */
class M5FixtureProvider : ContentProvider() {
    override fun onCreate() = true
    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor {
        require(context!!.packageName == "com.example.ruffle.m5test" && mode == "r")
        val path = when (uri.lastPathSegment) {
            "still" -> "flutter_assets/assets/media/still.png"
            "drift" -> "flutter_assets/assets/media/drift.mp4"
            "aurora" -> "flutter_assets/assets/media/aurora.mp4"
            "gif" -> "testmedia/tiny.gif"
            "unsupported" -> "testmedia/unsupported.png"
            "oversize" -> "flutter_assets/assets/media/drift.mp4"
            "gif-long" -> "testmedia/long.gif"
            "gif-wide" -> "testmedia/wide.gif"
            "hevc" -> "testmedia/hevc.mp4"
            else -> error("Unknown synthetic asset")
        }
        val descriptor = context!!.assets.openFd(path)
        return if (uri.lastPathSegment == "oversize") AssetFileDescriptor(descriptor.parcelFileDescriptor, descriptor.startOffset, 100L * 1024 * 1024 + 1) else descriptor
    }
    override fun getType(uri: Uri): String = "application/octet-stream"
    override fun query(uri: Uri, projection: Array<out String>?, selection: String?, selectionArgs: Array<out String>?, sortOrder: String?): Cursor? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?) = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?) = 0
}
