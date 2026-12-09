# M1 Android encrypted database feasibility

Issue [#2](https://github.com/4digit314/Ruffle/issues/2) tests a synthetic database, not the production schema or event data. The locked dependencies select Drift 2.35.4, sqlite3 3.9.3 and the sqlite3mc native build through the Dart build hook. The prototype explicitly selects ChaCha20-Poly1305, non-legacy profile, authenticated page checks and a 256-bit random key before querying the schema. It rejects a library that does not expose the selected cipher.

The Android prototype wraps the random database secret with an Android Keystore AES-GCM key. It synchronizes the encrypted envelope and its directory before allowing database creation, refuses to overwrite an existing envelope, and fails closed on missing or unreadable key material. This is a feasibility adapter on the platform thread, not the final cross-platform vault. A same-isolate coordinator serializes opens by canonical parent path; cross-isolate and cross-process coordination remain production foundation work.

First creation uses a reserved encrypted staging database. An empty or verified committed stage can resume; unknown content and orphaned database sidecars are preserved and block fresh initialization. The completed stage is closed, checked for sidecars, renamed and directory-synchronized. A failed publication sync is retried before a later open is allowed. The prototype does not claim recovery of every corrupt staging artifact; it blocks for diagnosis.

## Evidence

- Local tests use synthetic fixtures to exercise correct-key reopen, wrong/missing key, failed key read/write, altered authenticated pages, key-only interrupted bootstrap, concurrent opens, empty and committed stages, unknown stage content, orphan WAL/SHM/journal files, failed publication sync and a Drift native executor read/write.
- On Galaxy Tab S10+ SM-X826B, Android 16/API 36, the profile integration test exercised Android Keystore, an encrypted SQLite database, Drift, wrong/missing simulated key, corrupted page rejection, memory temp-store setting, and sentinel checks against database/WAL/SHM bytes. No real guest records or imported media were used.
- A separate release APK built with `tool/wp02_release_probe.dart` displayed `WP02 PASS FIRST` after creating a synthetic encrypted database and `WP02 PASS RESTART` after force-stopping and relaunching the process. The release probe checked wrong/missing simulated keys, an altered page, and absence of the sentinel in the database and active WAL. The tested release APK SHA-256 was `5138bd7ef80334fff5ef3189a38c2c6e071cdf784c72ee374705f2c764d6453f`.
- Adversarial review and defence identified asynchronous secret persistence, concurrent bootstrap, interrupted creation, orphan sidecars and directory-sync retry gaps. The prototype was revised to address these, and the final review found no remaining blocking issue within the same-isolate feasibility scope.

## Remaining work and limits

- Missing/invalidated Keystore behavior is tested by injected missing keys and read failures; actual Android Keystore invalidation and power-loss fault injection were not performed. File/directory sync failure was injected at the Dart boundary, not induced in the native filesystem.
- `temp_store=MEMORY` is asserted and synthetic DB/WAL/SHM bytes are inspected, but exhaustive OS temporary-file and Samsung backup/device-transfer behavior is not established. The prototype has no imported media, so it cannot prove the media-specific plaintext criterion; that belongs to issues #3 and #16/#17.
- Production schema, migrations, database workers and cross-isolate/process serialization are outside this spike. Physical iPad encryption/media feasibility remains pending under #4.
- The release probe is a separate entry point and the app ID/signing remain provisional. No secure hardware level is asserted and no secrets or device identifiers are included in this record.

Relevant upstream references: [Drift encrypted native database](https://drift.simonbinder.eu/platforms/encryption/), [SQLite3MultipleCiphers PRAGMAs](https://utelle.github.io/SQLite3MultipleCiphers/docs/configuration/config_sql_pragmas/), and [Android AtomicFile](https://developer.android.com/reference/android/util/AtomicFile).
