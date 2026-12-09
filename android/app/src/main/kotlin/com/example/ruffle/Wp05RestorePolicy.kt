package com.example.ruffle

/** Restore only values whose current value still matches the applied value. */
object Wp05RestorePolicy {
    fun allowed(foreground: Boolean, method: String): Boolean =
        foreground || method !in setOf("enter", "sound", "dndApply")

    fun brightness(current: Float, applied: Float, baseline: Float): Float? =
        if (current == applied) baseline else null

    fun flags(current: Int, appliedMask: Int, baseline: Int): Int? =
        if (current and appliedMask == appliedMask)
            (current and appliedMask.inv()) or (baseline and appliedMask)
        else null

    fun ownedRules(accessGranted: Boolean, tokenUri: String, rules: Map<String, String>): List<String>? =
        if (!accessGranted) null else rules.filterValues { it == tokenUri }.keys.toList()
}
