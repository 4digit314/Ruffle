package com.example.ruffle.winter_lab

import org.junit.Assert.assertEquals
import org.junit.Test

class WinterMathTest {
    @Test fun particleClosesAcrossBoundary() {
        val particle = Snow(180.0, 270.0, 2.5, 2, 21.0, 0.61803398875)
        val start = particle.position(0.0, 20, 1080)
        val end = particle.position(20.0, 20, 1080)
        assertEquals(start.first, end.first, 1e-8)
        assertEquals(start.second, end.second, 1e-8)
        assertEquals(lightAlpha(0.0), lightAlpha(20.0), 1e-6f)
    }
    @Test fun firstParticleMatchesSharedSceneAtQuarterLoop() {
        val particle = Snow(43.0, 59.0, 1.5, 1, 12.0, 0.0)
        val position = particle.position(5.0, 20, 1080)
        assertEquals(55.0, position.first, 1e-8)
        assertEquals(323.0, position.second, 1e-8)
    }
}
