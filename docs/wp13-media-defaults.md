# Event media defaults

`media_assignments` with owner type `global` and owner id `event-default` provide defaults for future raffle events. Global home assignments use a separate owner and are never inherited by a raffle. Each media role is a playlist ordered by position. If an event has any assignments for a role, its complete playlist replaces the default for that role; otherwise it inherits the complete global playlist for that role.

Preparation resolves the effective references without changing data. First Play copies inherited references into the event in the same transaction that creates the run, freezes the snapshot and locks the event. A rollback removes the copied references too. Once locked, global edits cannot alter the event's playlist or snapshot, and inherited imported assets remain referenced by the locked event.

The administrator-only service reads and atomically replaces versioned default playlists, rejects stale updates and records an audit entry. The settings interface for editing these playlists, licensed bundled catalog, production playback and platform validation remain follow-on work. A bundled key is not proof that its asset exists or is playable. Start and Resume stay disabled until the presentation can safely complete a raffle.
