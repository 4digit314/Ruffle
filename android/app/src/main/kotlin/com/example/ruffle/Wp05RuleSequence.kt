package com.example.ruffle

/** Ordering for the disposable probe's owned-rule journal. */
object Wp05RuleSequence {
    fun apply(token: String, saveToken: (String) -> Unit, create: () -> String,
              saveId: (String) -> Unit, activate: (String) -> Unit) {
        saveToken(token)
        val id = create()
        saveId(id)
        activate(id)
    }

    fun recover(token: String?, access: Boolean, matching: (String) -> List<String>,
                remove: (String) -> Unit, clear: () -> Unit): Boolean {
        if (token == null) return true
        if (!access) return false
        for (id in matching(token)) remove(id)
        clear()
        return true
    }
}
