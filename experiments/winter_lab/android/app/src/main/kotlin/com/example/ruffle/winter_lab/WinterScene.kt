package com.example.ruffle.winter_lab

import android.content.Context
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Picture
import android.graphics.Shader
import org.json.JSONObject

class WinterScene(context: Context) {
    val json = JSONObject(context.assets.open("flutter_assets/assets/winter.json").bufferedReader().use { it.readText() })
    val width = json.getInt("width")
    val height = json.getInt("height")
    val fps = json.getInt("fps")
    val seconds = json.getInt("seconds")
    val snow: List<Snow> = json.getJSONArray("snow").let { array ->
        List(array.length()) { i -> array.getJSONObject(i).let { p ->
            Snow(p.getDouble("x"), p.getDouble("y"), p.getDouble("r"), p.getInt("cycles"), p.getDouble("drift"), p.getDouble("phase"))
        } }
    }
    val lights: List<Triple<Float, Float, Float>> = json.getJSONArray("lights").let { array ->
        List(array.length()) { i -> array.getJSONObject(i).let { p -> Triple(p.getDouble("x").toFloat(), p.getDouble("y").toFloat(), p.getDouble("r").toFloat()) } }
    }
    val scenery = Picture().apply {
        // Picture also exposes width/height; qualify the scene dimensions so
        // the implicit Picture receiver cannot supply its initial zero size.
        val canvas = beginRecording(this@WinterScene.width, this@WinterScene.height)
        check(width == this@WinterScene.width && height == this@WinterScene.height)
        val sky = json.getJSONArray("sky")
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), Paint().apply {
            shader = LinearGradient(0f, 0f, 0f, height.toFloat(), Color.parseColor(sky.getString(0)), Color.parseColor(sky.getString(1)), Shader.TileMode.CLAMP)
        })
        val shapes = json.getJSONArray("shapes")
        for (i in 0 until shapes.length()) {
            val shape = shapes.getJSONObject(i)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor(shape.getString("color")) }
            fun n(key: String) = shape.getDouble(key).toFloat()
            when (shape.getString("kind")) {
                "polygon" -> {
                    val points = shape.getJSONArray("points")
                    val path = Path()
                    for (j in 0 until points.length()) {
                        val point = points.getJSONArray(j)
                        if (j == 0) path.moveTo(point.getDouble(0).toFloat(), point.getDouble(1).toFloat())
                        else path.lineTo(point.getDouble(0).toFloat(), point.getDouble(1).toFloat())
                    }
                    path.close()
                    canvas.drawPath(path, paint)
                }
                "rect" -> canvas.drawRect(n("x"), n("y"), n("x") + n("w"), n("y") + n("h"), paint)
                "circle" -> canvas.drawCircle(n("x"), n("y"), n("r"), paint)
            }
        }
        endRecording()
    }
}
