package com.example.ruffle

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test
import java.io.ByteArrayInputStream

class GifLimitsTest {
    private fun gif(delay: Int = 10, width: Int = 1): ByteArray = byteArrayOf(
        71,73,70,56,57,97, width.toByte(),(width shr 8).toByte(),1,0,0,0,0,
        33,-7,4,0,delay.toByte(),(delay shr 8).toByte(),0,0,
        44,0,0,0,0,1,0,1,0,0,2,2,68,1,0,59)
    @Test fun acceptsBoundedFrame() { assertEquals(100, GifLimits.inspect(ByteArrayInputStream(gif()))) }
    @Test fun rejectsDurationBeyondFifteenSeconds() { assertThrows(IllegalArgumentException::class.java) { GifLimits.inspect(ByteArrayInputStream(gif(1501))) } }
    @Test fun rejectsDimensionsAndTruncation() {
        assertThrows(IllegalArgumentException::class.java) { GifLimits.inspect(ByteArrayInputStream(gif(width = 1025))) }
        assertThrows(IllegalArgumentException::class.java) { GifLimits.inspect(ByteArrayInputStream(gif().dropLast(2).toByteArray())) }
    }
}
