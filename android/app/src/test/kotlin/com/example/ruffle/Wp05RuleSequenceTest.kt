package com.example.ruffle

import org.junit.Assert.*
import org.junit.Test

class Wp05RuleSequenceTest {
    @Test fun journalIsWrittenBeforeCreationAndActivation() {
        val events = mutableListOf<String>()
        Wp05RuleSequence.apply("token", { events += "token:$it" },
            { events += "create"; "rule" }, { events += "id:$it" }, { events += "activate:$it" })
        assertEquals(listOf("token:token", "create", "id:rule", "activate:rule"), events)
    }

    @Test fun failedIdSaveLeavesTokenForRuleDiscovery() {
        var token: String? = null
        var exists = false
        try {
            Wp05RuleSequence.apply("token", { token = it }, { exists = true; "rule" },
                { throw IllegalStateException("interrupted") }, { fail("must not activate") })
            fail("expected failure")
        } catch (_: IllegalStateException) { }
        assertEquals("token", token)
        assertTrue(Wp05RuleSequence.recover(token, true, { if (exists) listOf("rule") else emptyList() },
            { exists = false }, { token = null }))
        assertFalse(exists)
        assertNull(token)
    }

    @Test fun deniedOrFailedCleanupKeepsTokenAndRepeatedStopIsSafe() {
        var token: String? = "token"
        assertFalse(Wp05RuleSequence.recover(token, false, { fail("must not inspect"); emptyList() },
            { fail("must not remove") }, { token = null }))
        assertEquals("token", token)
        try {
            Wp05RuleSequence.recover(token, true, { listOf("rule") }, { throw IllegalStateException() }, { token = null })
            fail("expected failure")
        } catch (_: IllegalStateException) { }
        assertEquals("token", token)
        assertTrue(Wp05RuleSequence.recover(token, true, { listOf("rule") }, { }, { token = null }))
        assertTrue(Wp05RuleSequence.recover(token, false, { fail("unexpected inspection"); emptyList() },
            { fail("unexpected removal") }, { fail("unexpected clear") }))
    }
}
