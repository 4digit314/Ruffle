package com.example.ruffle

import java.util.UUID

/** One live writer per path, with leases tied to Flutter engine lifetime. */
internal class DatabaseOwnerRegistry {
    private data class Lease(val owner: Any, val token: String)
    private val leases = mutableMapOf<String, Lease>()

    @Synchronized fun acquire(path: String, owner: Any): String? {
        if (leases.containsKey(path)) return null
        val token = UUID.randomUUID().toString()
        leases[path] = Lease(owner, token)
        return token
    }

    @Synchronized fun release(path: String, token: String, owner: Any) {
        val current = leases[path] ?: return
        if (current.owner === owner && current.token == token) leases.remove(path)
    }

    @Synchronized fun releaseOwner(owner: Any) {
        leases.entries.removeAll { it.value.owner === owner }
    }

    companion object { val process = DatabaseOwnerRegistry() }
}
