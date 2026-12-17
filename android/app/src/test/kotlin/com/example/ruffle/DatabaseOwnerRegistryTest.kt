package com.example.ruffle

import org.junit.Assert.*
import org.junit.Test

class DatabaseOwnerRegistryTest {
    @Test fun liveOwnerBlocksOtherEnginesAndDuplicateOpens() {
        val registry = DatabaseOwnerRegistry()
        val engine = Any()
        assertNotNull(registry.acquire("db", engine))
        assertNull(registry.acquire("db", engine))
        assertNull(registry.acquire("db", Any()))
    }
    @Test fun matchingCloseAllowsReopen() {
        val registry = DatabaseOwnerRegistry()
        val engine = Any()
        val token = registry.acquire("db", engine)!!
        registry.release("db", token, engine)
        assertNotNull(registry.acquire("db", engine))
    }
    @Test fun staleOrForeignReleaseCannotRemoveLiveOwner() {
        val registry = DatabaseOwnerRegistry()
        val engine = Any()
        val token = registry.acquire("db", engine)!!
        registry.release("db", "wrong", engine)
        registry.release("db", token, Any())
        assertNull(registry.acquire("db", Any()))
    }
    @Test fun engineTerminationReleasesOnlyItsLeases() {
        val registry = DatabaseOwnerRegistry()
        val old = Any()
        val other = Any()
        registry.acquire("db", old)
        registry.acquire("other", other)
        registry.releaseOwner(old)
        assertNotNull(registry.acquire("db", Any()))
        assertNull(registry.acquire("other", Any()))
    }
    @Test fun lateReleaseFromOldEngineCannotEvictReplacement() {
        val registry = DatabaseOwnerRegistry()
        val old = Any()
        val token = registry.acquire("db", old)!!
        registry.releaseOwner(old)
        val replacement = Any()
        assertNotNull(registry.acquire("db", replacement))
        registry.release("db", token, old)
        registry.releaseOwner(old)
        assertNull(registry.acquire("db", Any()))
    }
}
