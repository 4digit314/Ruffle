package com.example.ruffle

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.assertFalse
import org.junit.Test

class Wp05RestorePolicyTest {
    @Test fun pausedCommandsCannotReapplyButCleanupRemainsAvailable() {
        for (method in listOf("enter", "sound", "dndApply")) {
            assertTrue(Wp05RestorePolicy.allowed(true, method))
            assertFalse(Wp05RestorePolicy.allowed(false, method))
        }
        assertTrue(Wp05RestorePolicy.allowed(false, "stop"))
    }

    @Test fun restoresOwnedBrightnessOnly() {
        assertEquals(-1f, Wp05RestorePolicy.brightness(.75f, .75f, -1f)!!, 0f)
        assertNull(Wp05RestorePolicy.brightness(.4f, .75f, -1f))
    }

    @Test fun preservesUnrelatedFlagsAndReportsLostOwnership() {
        assertEquals(0b10100, Wp05RestorePolicy.flags(0b11111, 0b01011, 0)!!)
        assertEquals(0b11101, Wp05RestorePolicy.flags(0b11111, 0b01011, 0b01001)!!)
        assertNull(Wp05RestorePolicy.flags(0b10111, 0b01011, 0))
    }

    @Test fun matchesOnlyThePersistedRuleAndRetainsRecoveryWhenDenied() {
        val rules = mapOf("owned" to "condition://probe/token", "other" to "condition://other/token")
        assertEquals(listOf("owned"), Wp05RestorePolicy.ownedRules(true, "condition://probe/token", rules))
        assertEquals(emptyList<String>(), Wp05RestorePolicy.ownedRules(true, "condition://probe/missing", rules))
        assertNull(Wp05RestorePolicy.ownedRules(false, "condition://probe/token", rules))
    }
}
