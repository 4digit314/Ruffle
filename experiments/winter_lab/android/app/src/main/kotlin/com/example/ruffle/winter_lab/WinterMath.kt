package com.example.ruffle.winter_lab

import kotlin.math.PI
import kotlin.math.sin

data class Snow(val x: Double, val y: Double, val radius: Double, val cycles: Int, val drift: Double, val phase: Double) {
    fun position(seconds: Double, duration: Int, height: Int): Pair<Double, Double> = Pair(
        x + drift * sin(2 * PI * (seconds / duration + phase)),
        (y + seconds / duration * cycles * (height + 24)) % (height + 24) - 12,
    )
}

fun lightAlpha(seconds: Double): Float {
    val value = sin(PI * seconds / 5)
    return (0.55 + 0.45 * value * value).toFloat()
}
