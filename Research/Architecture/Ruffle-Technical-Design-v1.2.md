# Ruffle: technical design and UX specification v1.2

| Item | Value |
|---|---|
| Date | 9 December 2026 |
| Status | Approved with implementation plan by user on 9 December 2026 |
| Approved baseline | [Architecture research v1.1](Ruffle-Architecture-Research-v1.1.md) |
| Companion | [Implementation plan v1.2](Ruffle-Implementation-Plan-v1.2.md) |
| Initial acceptance device | Samsung Galaxy Tab S10+, installed Android/One UI version to be recorded |
| Initial distribution | Locally installed Android test APK |
| Cross-platform scope | Android first for acceptance; iOS/iPad remains a required validation track |

## 1. Scope and decision record

**Approved scope amendment — 16 December 2026:** TalkBack is removed from the
app requirements and Android acceptance gates at the operator's request.
Existing semantic labels, visual winner clarity, scalable text, contrast,
keyboard operation and reduced motion remain useful and required. VoiceOver
remains in the iOS acceptance scope. Historical deferred TalkBack checks are
superseded by this change; no TalkBack pass is claimed.

The user approved the architecture recommendations and then selected Samsung Galaxy Tab S10+ and local test distribution. This design makes that architecture implementable. It does not authorise application implementation or GitHub publishing before the companion plan's approval gate.

The application runs offline on one device. Admin users authenticate using an enrolled device credential. Participants can append guest names before first Play and operate the raffle without admin authentication. Every entered ticket is eligible independently of guest registration. There are no ticket sales, payments, ticket-to-person assignments, cloud accounts, exports, cross-device operations, redraws, result resets or permanent deletion controls in v1.

Android 10/API 29 and iOS/iPadOS 16 remain the product compatibility floors. The first local pilot is accepted on the actual Tab S10+ firmware, not an assumed factory OS version. Android emulators cover the compatibility floor and smaller layouts. iOS requires macOS/Xcode and physical-device verification before declaring iOS complete. Existing Windows tool inspection found Git and GitHub CLI on PATH, but not Flutter or Dart; that is a setup observation, not evidence that no SDK exists elsewhere.

| Decision | Detailed selection |
|---|---|
| Shared UI | Flutter/Dart, Material 3 with platform-aware date/time/auth/media affordances |
| Application state | Riverpod, explicit immutable controller states; no business rules in providers/widgets |
| Routing | go_router with an admin shell and a standalone presentation route |
| Persistence | Drift + sqlite3 FFI + SQLite3 Multiple Ciphers, explicit ChaCha20-Poly1305 configuration |
| Concurrency | One write coordinator; background DB workers; dedicated read-only media worker if validated |
| Native boundary | Typed Pigeon commands/events for controls; bounded binary messages for media bytes |
| Draw | Secure uniform integer sampling, dense remaining pool, transaction before reveal |
| Media | Encrypted DB chunks, Android Media3 / iOS AVPlayer custom sources; bundled assets use a simpler path |
| Device management | Capability-aware ordinary app; manual sound/Bluetooth/Focus guidance where required |

Riverpod and go_router are selected from the architecture candidates for asynchronous view state and route handling, respectively. Neither substitutes for service-layer authorisation. Pin the Flutter SDK and a tested dependency lockfile after feasibility; newly published versions are not automatically adopted. [Riverpod package](https://pub.dev/packages/flutter_riverpod), [go_router package](https://pub.dev/packages/go_router).

## 2. Source layout and dependency rules

Use one Flutter app at repository root once implementation begins. Keep the existing Research folder intact.

```text
lib/
  app/                 bootstrap, router, lifecycle coordinator, themes
  core/                IDs, clock, result/error types, authorisation contracts
  features/
    events/            domain, application, data, presentation
    registration/      domain, application, data, presentation
    raffle/            domain, application, data, presentation
    media/             domain, application, data, presentation
    settings/          domain, application, data, presentation
  infrastructure/
    database/          Drift schema, repositories, migrations, worker protocol
    security/          credential and key-vault implementations
    platform/          Pigeon clients, presentation/native media adapters
packages/ruffle_platform/   Dart contract, generated bindings, Kotlin/Swift plugin
assets/                licensed bundled media and versioned offline catalogues
test/                  domain, application, widget and encrypted DB tests
integration_test/      workflow, recovery, native and performance scenarios
docs/                  ADRs, device matrix, build/pilot runbooks
Research/Architecture/ research, this design and implementation plan
```

Dependencies point from presentation → application → domain. Repository and platform interfaces are defined at the application boundary; infrastructure implements them. Domain code imports no Flutter, database or platform library. Native code does not select winners or modify event business data. One composition root wires dependencies; tests replace interfaces rather than injecting test switches into production paths.

Only the database coordinator can write application tables. Views use bounded paged projections rather than loading all rows/media into widget state. Prefer named commands over exposing general CRUD to widgets. Authorisation, event version and lock status are checked immediately before mutation in the write coordinator.

## 3. Domain rules and value types

IDs are UUID strings, independent of creation order. UTC timestamps are integer milliseconds; local dates are ISO `YYYY-MM-DD`, local times `HH:mm`, with a separate IANA zone. Use an injected Clock for date/zone tests and a monotonic timer for the admin inactivity timeout. Event eligibility never compares formatted device-local strings.

| Input | Rule |
|---|---|
| Event name / organiser | Required, trimmed, 1–128 grapheme clusters |
| Description | Optional, trimmed, at most 128 grapheme clusters |
| Event date/time/zone | Required on saved event; calendar picker and 24-hour time dropdown in 30-minute steps supplement manual entry; start time informational; timezone selected explicitly |
| Location | Optional country/city metadata; excluded from form/domain validation; offline search with manual city fallback |
| Guest capacity | Integer 0–1,000; count cannot drop below current roster |
| Guest name | Trimmed 1–128 grapheme clusters; duplicates allowed; append token prevents retry duplicates |
| Prizes | Integer 1–1,000 and no greater than eligible tickets |
| Ticket number | Integer 1–999,999,999; optional consistent display padding |
| Count / ranges | At most 100,000 eligible tickets; at most 1,000 inclusive ranges; reject overlap |
| Media | Images after downsampling ≤4096×4096; GIF ≤15 s/1024×1024; video ≤60 s/1080p/100 MiB; total imports ≤1 GiB |

The bounds above implement the approved architecture defaults; they are application limits, not claims about OS limits. Use checked arithmetic before expanding ranges. Sort ranges; merge adjacency only after showing the resulting normalised preview. Switching count/range mode preserves equivalence or asks the user to discard the incompatible draft. Do not silently fill gaps.

For a nonexistent DST local start time, ask for another time; for an ambiguous time, display both offsets and store the chosen occurrence. Since eligibility is date-only, ambiguity never changes the permitted day. Store the catalogue/tzdb versions used. No GPS/network permissions are needed for location entry.

## 4. Persistent schema and invariants

All tables below live in one app-private encrypted database. IDs and audit fields are omitted from some rows for brevity. Foreign keys are enabled on every connection. Use CHECK constraints for scalar bounds and enum values, unique constraints for identity rules, and transaction validation for cross-table invariants. Constraint failures map to typed application errors.

| Table | Columns and keys | Important rules |
|---|---|---|
| `database_meta` | schema_version, cipher_profile_version, format_id, app_created_version | Distinguish schema from cipher changes; key is never stored here |
| `events` | id PK, name, organiser, description, event_date, start_time, zone_id, selected_offset, country_code, city, guest_capacity, prize_count, lifecycle, archived, locked_at, version, created_at, updated_at | Lifecycle Open/Closed; lock is monotonic; core fields immutable after lock |
| `ticket_ranges` | event_id FK, ordinal, start_number, end_number; PK(event_id,ordinal) | Positive ordered endpoints; overlap checked transactionally; immutable after event lock |
| `guests` | id PK, event_id FK, name, registration_token UNIQUE, created_at, updated_at | Token reuse must match original event and content; capacity/lock checked in same write transaction |
| `raffle_runs` | id PK, event_id UNIQUE FK, eligible_count, prize_count, draw_count, pending_draw_id nullable, algorithm_version, eligibility_hash, snapshot_json, version, started_at | One run per event; immutable snapshot; 0 ≤ draw_count ≤ prize_count ≤ eligible_count |
| `remaining_tickets` | run_id FK, position, ticket_number; PK(run_id,position); UNIQUE(run_id,ticket_number) | Positions dense 0 through remaining_count−1; remaining_count = eligible_count−draw_count |
| `draws` | id PK, run_id FK, ordinal, ticket_number, request_id UNIQUE, committed_at, reveal_ack_at nullable | UNIQUE(run_id,ordinal), UNIQUE(run_id,ticket_number); winner/ordinal/request immutable |
| `presentation_sessions` | id PK, run_id FK, mode, recovery_required, updated_at | At most one active foreground session for the app; not authoritative for draw selection |
| `presentation_restore` | session_id FK, capability, original_value, applied_value, phase, ownership_token, result_code | PK(session_id,capability); persist intent before applying change |
| `media_assets` | id PK, hash, kind, byte_length, mime, width, height, duration_ms, state, created_at | Importing/Ready/Failed; only Ready visible to assignments; hash used for dedup after complete validation |
| `media_chunks` | asset_id FK, chunk_index, bytes; PK(asset_id,chunk_index) | ≤256 KiB per chunk; final chunk may be smaller; contiguous indices verified at completion |
| `media_thumbnails` | asset_id FK, variant, bytes | Small bounded blobs; encrypted along with DB |
| `media_assignments` | owner_type, owner_id, role, position, asset_id or bundled_asset_key, dwell_ms | Exactly one source; unique owner/role/position; immutable if owner event locked |
| `settings` | scope, scope_id, version, validated_json | Global defaults and per-event overrides; no credentials; effective settings snapshotted at first Play |
| `audit_entries` | sequence PK, event_id nullable, action, actor_mode, utc_ms, payload_json | Append-only; no named identity inferred from OS authentication |

Add an event/date/archive/status index for listing; indexes on guest event ID, run draw ordinals and asset references; chunk PK serves byte lookup. Nullable pending-draw link is set only to a draw from that run. Snapshot JSON is schema-versioned and contains normalised ranges, prize count, effective event presentation settings and asset references; it must not include guest names merely to display numbers. Guest rows freeze on first Play, with their pre-lock retention independent of the public presentation projection.

Enforce immutable fields using repository restrictions plus targeted database triggers against updates/deletes after event lock. Lifecycle/archive/audit/reveal acknowledgement have narrowly allowed mutation paths. Do not implement a trigger that prevents all updates to a locked event, since Re-open/Archive remain supported. Use a one-way `locked_at` trigger. SQLite constraints cannot alone enforce contiguous pool positions, overlap or count conservation; the transaction algorithm and integrity tests cover these.

Run integrity checks before entering/resuming presentation: draw count agrees with rows, ordinals contiguous, remaining count correct, pending draw belongs to the run and no selected winner remains in the pool. A detected inconsistency blocks further Spin and presents a support diagnostic code; do not attempt an automatic reset or invent replacement winners.

## 5. Application contracts

The following are language-neutral signatures, not production API code. Every mutating command takes a stable request ID. Event writes take an expected version to reject stale editors. An authenticated actor context is resolved inside the application boundary, never trusted from a boolean supplied by a widget.

| Service | Commands / results |
|---|---|
| AdminAccess | `authenticate(reason) → session`; `requireAdmin(action)`; `lock()`; activity timeout events |
| EventService | `create(draft, requestId)`; `update(id, expectedVersion, draft)`; `cloneDraft(id)`; `close(ids, versions)`; `reopen(ids, versions)`; `archive/unarchive(ids, versions)` |
| GuestService | `append(eventId, name, requestId)`; authenticated `edit/remove` only while editable |
| RaffleService | `start(eventId, expectedVersion, requestId)`; `draw(runId, expectedVersion, requestId)`; `acknowledgeReveal(drawId)`; `loadRecovery()` |
| PresentationController | `prepare(run/event)`; `enter()`; `pause()`; `resume()`; `stop()`; lifecycle/interruption callbacks |
| SettingsService | `loadEffective(eventId)`; `updateGlobal/override(validatedSettings, version)` |
| MediaLibrary | `beginImport(source)`; `appendChunk` internal; `completeImport`; `cancelImport`; `assign`; `readRange(assetHandle, offset, length, generation)` |
| PlatformPresentation | `inspectCapabilities()`; `capture()`; `apply(sessionId, settings)`; `restore(sessionId)`; interruption events |
| KeyVault | `initialiseOrOpenExisting()`; `getDatabaseSecret()`; `release()`; typed unavailable/invalidated result |

Error vocabulary: `AuthenticationRequired`, `AuthenticationUnavailable`, `EventClosed`, `EventLocked`, `ArchivedEvent`, `StaleVersion`, `DateIneligible`, `CapacityExceeded`, `InvalidRange`, `RunComplete`, `Busy`, `StorageFull`, `KeyUnavailable`, `DatabaseCorrupt`, `UnsupportedMedia`, `PermissionDenied`, `CapabilityManual`, `ImportCancelled`. Use actionable UI messages, preserve draft/progress and never show raw SQL or plugin exceptions to participants.

Command deduplication must compare request payload identity. Reusing a request token for a different event/name is an error, not a successful replay. Lifecycle batch actions prevalidate every selected event, then commit together; stale/conflicting selection means no partial batch is applied.

## 6. Event and draw transactions

### First Play

Preparation previews do not lock the event. “Start raffle” explicitly warns that event details, guests, tickets and prizes will freeze. Preparation checks media/device readiness first without consuming eligibility. The write transaction then rechecks Open, unarchived, editable, expected event version and event-local date. If a run already exists for the same event, return its saved progress under the resume rules rather than creating another.

In one transaction: validate canonical ranges and counts; snapshot effective settings; create the run; bulk-insert the bounded remaining pool in the worker; set event lock and version; append audit. Show a cancellable preparation screen before the transaction and a non-cancellable short “Starting…” state once accepted. Measure the 100,000-ticket initialisation separately from individual draw latency. If the transaction fails, no partial lock/run/pool survives. If presentation setup fails after successful commit, retain the locked run and offer Resume; never unlock it silently.

### Draw

```text
draw(runId, expectedVersion, requestId):
  serialise through write coordinator
  if Draw with requestId exists:
    verify same run and request intent; return saved result
  begin transaction
    require event Open and unarchived; valid active presentation lease
    require no pending reveal; expected run version matches
    require draw_count < prize_count and remaining_count > 0
    i = secureRandom.nextInt(remaining_count)
    selected = pool[i]; last = pool[remaining_count - 1]
    if i != remaining_count - 1:
      delete pool[last_position]        // avoid transient UNIQUE conflict
      replace pool[i].ticket with last.ticket
    else:
      delete pool[i]
    insert Draw(next ordinal, selected.ticket, requestId)
    increment draw_count/version; set pending_draw_id
    append audit
  commit
  return committed result to presentation
```

The order of swap-delete matters: deleting the final row before assigning its ticket to position `i` avoids an intermediate unique-ticket violation. `remaining_count` can be derived from eligible_count minus draw_count; verify against pool count on recovery. A monotonic draw ordinal and request ID remain stable if a response is lost. Two different requests arriving together cannot bypass the pending-reveal check. A cancelled UI future does not cancel a transaction already accepted by the writer.

Reveal acknowledgement clears pending_draw_id only if it matches the same draw; repeated acknowledgement is harmless. Final acknowledgement makes the run completed by derived counts. Commit time is not independently trusted wall-clock evidence. A transaction does not include animation, audio, platform APIs or media decoding.

### Recovery semantics

If a result committed before a crash but was never acknowledged, show the same winner labelled “Recovered result — Draw n of p”. Require operator acknowledgement before enabling the next Spin. Even a previously seen result can be replayed after an uncertain crash; it never consumes another prize. On an unknown transaction outcome, reload by request ID rather than issuing a replacement request.

Stop never clears pending_draw_id or count. Re-open permits resuming a locked event, not editing it. An existing run may resume after midnight or after an interruption on a later date, but only when Open and unarchived. Explain that exception in a separate Resume section; do not present past unstarted events as playable. A completed run only opens results. Only one presentation lease exists across the app; selection of another event requires Stop first.

## 7. Presentation state and device controls

Keep durable draw facts separate from transient presentation state. The architecture's Ready/Drawing/Revealing language is refined into two coordinated state machines:

| Layer | States | Authority |
|---|---|---|
| Run | NotStarted; Ready; PendingReveal; Completed | Database rows, counts and pending_draw_id |
| Presentation | Preparing; Running; Paused; Stopping; Stopped; Recovery | Controller plus persisted session/restoration intent |

Drawing is an in-flight application command, not a durable winner state before commit. While it is accepted, pause/stop requests set intent and block additional draws; they await or recover its outcome before exiting. Backgrounding may prevent callbacks, so startup always inspects pending draws and restoration records. Resume cannot skip a pending reveal or bypass lifecycle checks.

```mermaid
sequenceDiagram
    participant O as Operator
    participant P as Presentation
    participant R as Raffle service
    participant D as Encrypted database
    O->>P: Spin
    P->>P: Disable Spin, allocate request ID
    P->>R: Draw(request ID, run version)
    R->>D: Validate, sample, remove, record atomically
    D-->>R: Commit
    R-->>P: Committed winner
    P->>O: Wheel reveal, number, optional sound
    P->>R: Acknowledge same draw
    R->>D: Clear pending reveal
    P->>P: Enable next Spin or show completion
```

Capability responses carry `Supported`, `Manual`, `Denied`, `Unsupported` or `Failed`, a user explanation and a settings action where available. Preflight distinguishes invalid event data (blocking) from presentation limitations (acknowledge and continue). A settings link never assumes permission was granted; re-inspect on return.

| Control | Implementation |
|---|---|
| Full screen | Android immersive app presentation; iOS hide app chrome where supported; allow system gestures |
| Keep awake | Foreground presentation only; release on background/Stop |
| Brightness | 75% default, Android window override; iOS supported screen API, recorded baseline |
| Audio | App gain 75%; background videos muted by default; user system sound check; no hidden iOS volume workaround |
| DND | Android optional user-granted app rule where supported; manual preparation otherwise; remove only app-owned rule |
| Bluetooth | Manual speaker pairing/routing; no direct adapter toggling and no unnecessary scan permission |
| Orientation | Landscape preference; adapt to actual window in portrait, split-screen, Samsung windowing/DeX if used |

“Enable Bluetooth” and “auto-rotate” settings from the original requirement are represented as preparation preferences/reminders rather than false automation switches. Explain the supported behaviour inline. System volume override on Android is optional and off by default for the pilot; this uses the architecture's permitted optional path and avoids unexpected loud playback.

Restoration uses a persisted saga per setting: capture → intent saved → native apply → result saved → restore pending → native restore → complete. A crash between apply and result save is handled as uncertain ownership; inspect current state and restore only when safe. Keep a single original baseline across Pause/Resume. Backgrounding releases transient resources and restores safe overrides; explicit Resume reapplies them from the same session baseline. iOS brightness can outlive app closure until device lock, so this must be covered in Stop/background tests. [Apple brightness behaviour](https://developer.apple.com/documentation/uikit/uiscreen/brightness).

Before closing the DB on background, stop new requests, finish accepted durable writes if time permits and dispose media reads. No assumption is made that the OS grants enough cleanup time. On foreground re-open keys/DB, invalidate admin access, inspect restore/run records and require explicit Resume. Never auto-spin or auto-play loud audio on resume.

## 8. Security and database bootstrap

Admin sessions last until explicit lock, backgrounding, entering Play or two minutes of inactivity, whichever occurs first. Use monotonic elapsed time; screen refresh/media activity does not count as admin activity. Require fresh authentication for Re-open and sensitive lifecycle batch operations. Device lock setup is required for event creation. Authentication callbacks are generation-tagged so a late success cannot reopen an admin session after cancellation/backgrounding.

First setup uses an idempotent bootstrap protocol: detect existing DB/secure-store state; generate a random secret; durably save its protected secure-store envelope; then create the encrypted DB. A key saved without a DB is safe to reuse for the interrupted bootstrap. A nonempty DB without a usable key is blocked for recovery diagnosis, not overwritten. A pre-existing DB with unknown format must never be opened as plaintext or silently migrated from a guessed cipher.

Use one explicit versioned cipher profile and configure it before any schema/query. Verify the loaded SQLite implementation exposes the expected encryption features in release builds; a key pragma ignored by plaintext SQLite is not success. Confirm DB read using the correct key, rejection with wrong keys and authenticated-page corruption tests. Retain the cipher profile independently from schema version and reject unsupported newer formats. Drift's current NativeDatabase encryption path uses SQLite3 Multiple Ciphers rather than the old sqlcipher_flutter_libs setup. [Drift encryption](https://drift.simonbinder.eu/platforms/encryption/).

The random database secret is protected by Keychain/Keystore; admin authorisation is separate so permitted participant drawing does not prompt for credentials on every read. No hardware security claim is made without detecting the actual protection level. Keys are never passed through ordinary restoration JSON, diagnostic logs, source files or general settings. Closing references is best effort; do not promise managed-runtime zeroisation.

All connections use the same cipher/profile/key setup. After successful key verification, apply foreign_keys, FULL synchronous, bounded busy timeout, WAL if validated, and memory temp storage. The single writer avoids in-app competing writes. Limit reader transaction duration and checkpoint only at safe times; a media read must not pin an old WAL snapshot for an entire video. Pin engine build and test sidecars/temp files on the real device.

Android database ownership is a process-wide, canonical-path lease tied to the hosting Flutter engine. Normal close releases its matching opaque token; engine teardown/restart releases only that engine's leases. Another live engine remains blocked. Never reclaim a live lease using a timeout or replace keys/data to recover from a stale owner. Host adapters retain the cross-isolate guard.

Migrations are versioned and transactional where possible. Preflight free space; use only encrypted local recovery copies if a format migration needs one, excluded from backups and cleaned after verified success. Do not introduce a plaintext dump step. Refuse downgrade writes to a newer schema; report app update required. Cipher/key rotation and portable recovery exports are outside v1; an upgrade must not rotate keys implicitly.

Exclude app data and key wrappers from Android backup/device extraction rules and iOS backup, as defined in the approved research. Test the Tab S10+ backup/transfer paths rather than assuming manifest settings cover every OEM behaviour. User originals selected through a picker may already exist in external/cloud photo storage; Ruffle does not fetch remote-only originals or promise to control their retention. No network permission is needed for its own release runtime; debug tooling is a separate build configuration.

## 9. Encrypted media pipeline and native protocol

### Import

Use a system picker to obtain a readable local stream without broad gallery access. If the provider exposes only a remote item, ask the user to make it available locally; do not implement a network download path. Reject unsupported input with a format/limit explanation. For the pilot, accept validated JPEG/PNG/GIF and MP4 H.264/AAC; HEIC/HEVC conversion is deferred rather than adding untested codecs.

Validate type using content and decoder probes, dimensions/duration, byte budget and storage reserve. Process image downsampling in a worker. Feed bounded chunks into short, low-priority DB transactions; an Importing asset cannot be assigned or played. On completion verify length/hash/contiguous chunks and promote to Ready atomically. Duplicate Ready content can reuse the existing asset after metadata verification. On cancellation/failure remove only unreferenced staging rows; interrupted staging is cleaned at startup.

The 1 GiB quota counts staging and ready media bytes, with a separate free-space guard for DB/WAL overhead. Show logical imported bytes and measured DB footprint separately. Propose a minimum reserve of max(256 MiB, twice the input byte length plus 64 MiB); the feasibility measurements may increase it. Low storage means no new import/start and no winner announcement without a successful durable commit.

### Seekable playback

Media worker opens a read-only connection to the same encrypted DB through the same compiled encryption library. It does not receive broad write capability. Independent readers cannot rely on synchronised Drift watch streams; asset immutability and an explicit revision/invalidation protocol provide correctness. Drift supports background database isolates and explains the distinction between shared and independent connections. [Drift isolates](https://drift.simonbinder.eu/isolates/).

Use an opaque short-lived asset handle pinned for a playback session, never an arbitrary filesystem path or native SQL. A native request contains handle, request ID, offset, length and generation. The Dart read service returns bytes/end-of-file or typed error. Validate nonnegative offsets, overflow and declared length. Limit a request to 256 KiB, at most four outstanding requests and an initial 8 MiB byte cache; measure and tune within a documented memory budget. Decoded frames have a separate platform memory budget.

Kotlin Media3 DataSource runs blocking reads on its media I/O thread, waiting only on cancellable worker results, never the Android UI thread. Swift AVAssetResourceLoaderDelegate responds on its dedicated queue and handles cancellation/content information/range requests. Seek/Stop increments a generation and drops stale callbacks. Flutter's native bridge uses typed Pigeon messages for control and a binary data path for chunks; no base64 or complete video transfer through JSON. Platform channel threading/background-isolate constraints must be proved in the spike. [Flutter native messaging](https://docs.flutter.dev/platform-integration/platform-channels).

Expose a texture or supported platform-view surface to Flutter; validate clipping, overlays, resizing, lifecycle and accessibility on both platforms. The video plugin's asset/file support is not proof of encrypted byte-source support. Prototype this integration before committing to a fork or a new maintained plugin. Do not copy the database secret into a second native database implementation merely to bypass channel latency without a reviewed design update.

No app-owned persistent plaintext media cache is permitted. Streaming buffers are transient. Inspect picker/codec/plugin behaviour for temporary files and clean owned staging buffers. If a supported picker/decoder unavoidably requires a plaintext app-owned temp file, reject that path until the storage requirement is amended. No hidden loopback HTTP server or remote service is planned.

### Orchestration

Implement Single, Ordered loop and Random without immediate repeat. Default still-image dwell is 10 seconds, editable between 3 and 60 seconds; videos advance on completion; GIF dwell is explicit. Only prebuffer the next asset. Freeze media transitions during winner reveal and fall back to bundled still media on errors. Background selection randomness uses a separate non-fairness RNG. One background track is audible at most, normally muted; winner sound ducks it. Pause freezes media and reveal progress; recovery may restart a clip while keeping the committed result.

Ship one built-in still, one code animation, two short background videos and one celebration sound with documented redistribution licences. Imported user media remains private in the DB. Global home background has its own assignment; event media is snapshotted at first Play and remains referenced even when global defaults change. An asset referenced by a locked event cannot be removed. Automatic cleanup is limited to failed/cancelled import staging and transient caches; permanent library/event/result deletion controls remain absent in v1. Report quota exhaustion clearly rather than silently deleting retained content.

## 10. UX screen specification

### Layout and navigation options

Choose the approved adaptive option: burger drawer below 840 logical pixels of app-window width; persistent side panel at 840+; no navigation panel in Play. Below 600 use one-column forms/cards, 600–839 use wider single-pane layouts, 840+ permits table/detail and two-column forms. These thresholds are design tokens, validated with text scaling and actual window sizes rather than device model checks. Alternative fixed landscape-only layouts are rejected because the OS/window manager may resize or rotate the app.

Use large clear typography, stable buttons, 48 logical-pixel minimum target boxes, non-colour-only status indicators and 200% text-scale checks. Dialogs must fit short/landscape windows; tall content scrolls without hiding primary actions. All icon actions have labels/tooltips and accessible names. Reduced motion removes wheel acceleration/flashes while preserving winner visibility and operator control.

| Screen / route | Content and states | Main actions |
|---|---|---|
| Startup `/` | Short skippable animation; secure storage loading; recovery-first path | Skip; retry key access; device setup guidance |
| Home `/home` | Home media, today's events, interrupted-run card, Admin lock indicator | Play; Register guests; Unlock Admin |
| Events `/events` | Admin list, search/filter/sort, table/cards, selection toolbar | Create, Edit, Clone, Close, Re-open, Archive/Unarchive |
| Editor `/events/new`, `/events/:id/edit` | Details; date/location; tickets/prizes; media/review | Back/Next, preview, Save, discard confirmation |
| Detail `/events/:id` | Metadata, roster for admin, ranges, lifecycle/lock/progress | Edit if allowed, Clone, Results |
| Register `/register/:id` | Event name, own entry field, remaining capacity; no roster exposure | Add guest, Done; retry same token on unknown outcome |
| Play list `/play` | Today's eligible events plus separate interrupted sessions | Prepare/Resume; completed runs link to Results |
| Prepare `/play/:id/prepare` | Eligibility summary, capabilities, screen/audio preview, lock warning | Sound check, open manual settings, Start raffle |
| Presentation `/presentation/:runId` | Background, winner region, half-wheel, counter, Controls | Spin, Pause/Resume, Stop confirmed |
| Results `/results/:runId` | Ordered draw ordinal/ticket list, remaining prizes, recovery labels | Resume if allowed, Back; no export/reset/redraw |
| Settings `/settings` | Global/event defaults, presentation, media, storage, about/licences | Admin changes; public-safe preparation view |

Admin routes challenge authentication and preserve only a safe intended destination. A direct route to a closed/locked editor still fails service-level mutation checks. Authentication return must not resubmit Save automatically.

### Event management details

Wide table columns: select, Name, Date/timezone, Organiser, Status, Configuration lock, Draw progress. Location/description/guest/prize/ticket metadata live in row detail to avoid horizontal overload. Search by event name/organiser; default sort most relevant date then name. Filters: Open/Closed, Upcoming/Today/Past, include Archived. List loading uses bounded pages (initially 50); maintain selection by event ID and clear/revalidate it when filters or versions change.

Create is always an enabled toolbar destination but requires Admin. Clone and Edit require exactly one selected row; Edit also requires Open/unlocked. Close accepts only Open events with no active presentation. Re-open is visible only when every selected event is Closed and requires fresh authentication. Archive/Unarchive does not alter lifecycle or draw lock. Batch confirmations name count and affected event names; failed validation applies no partial changes.

Clone opens an unsaved draft: append “copy” while retaining the 128-character bound; date/time blank, lifecycle Open, unarchived, no guests/run/draws. Shared media references remain immutable. Save is disabled until required fields are supplied. Unsaved draft exists in memory only; rotation preserves it, process death does not promise draft recovery. Discard prompts state that clearly.

Ticket editing provides Count + Start and Ranges tabs, inline overlap errors and a normalised summary such as “101–200, 301–350 · 150 eligible tickets · 10 prizes”. Validate on field exit and before Save; focus the first invalid field and preserve all valid draft data. Optional leading-zero display is previewed consistently.

### Presentation wireframes

Logical structure only; final visual styling is part of UI implementation. Layout uses safe areas and contrast surfaces over media.

```text
Tablet / wide window
+------------------------------------------------------------+
| Event name                    Prizes remaining: 9  Controls |
|                                                            |
|                      WINNING TICKET                        |
|                            127                             |
|                       Draw 1 of 10                         |
|                                                            |
|                 [ half-wheel presentation ]                |
|                          [ SPIN ]                          |
+------------------------------------------------------------+

Compact / portrait window
+------------------------------+
| Event name        [Controls] |
| Prizes remaining: 9          |
|                              |
|         TICKET 127           |
|        Draw 1 of 10          |
|                              |
|       [ half-wheel ]        |
|          [ SPIN ]            |
+------------------------------+
```

Corner selection controls the counter's position within protected layout slots, not arbitrary overlapping coordinates. Reveal text scales down only within a minimum readable range; wrap supporting labels before shrinking ticket digits. Draw 1 changes remaining prizes from 10 to 9 at commit. A final committed reveal shows 0 remaining and Complete after acknowledgement.

Controls is always reachable; an in-app top pull handle offers the original gesture as an additional path. Toolbar automatically hides after idle only when safe, and remains open while paused. Stop dialog: “Stop presentation? Draw results are saved. You can resume this raffle later.” Confirmed Stop returns to results; Cancel resumes the prior mode. Back/Escape follows the same path; keyboard Space triggers Spin only when focus/state permits and key repeat cannot draw twice.

Pause during an accepted draw waits for its outcome and displays the pending result when resumed; it does not discard the selected ticket. Sound failure shows a discreet operator notice and a visible winner. Screen-reader announcements are keyed by draw identity; a recovered repeated presentation is labelled accordingly. No guest names appear in the public winner region.

### Empty, failure and completion states

No events → explain creation and offer Admin unlock/Create. No playable events → show current event-local date reasoning and Manage link for admin. Full guest capacity → stop submissions, do not reveal roster. Unsupported media → explain accepted types and keep prior background. Storage full/key unavailable/database inconsistency → block draw, retain prior results and show an actionable diagnostic. Never present a success animation for an uncommitted draw.

Settings show 75% brightness/app audio defaults, media mode/dwell, counter corner, reduced-motion preference, landscape preference and preparation reminders. Admin settings are versioned; event overrides are read-only after first Play. Global changes apply to home and future/unlocked events, never silently alter a locked event snapshot. Privacy/storage shows no automatic backup, retained-data size, and that archive is not deletion.

## 11. Acceptance contract and evidence

The companion plan defines work sequencing. This design is accepted only when implementation demonstrates:

- No unauthenticated event/settings mutation; registration cannot alter tickets/prizes; capacity enforced against retries and concurrent routes.
- Count/range inputs produce the same canonical eligibility, reject overlaps/overflow and respect all bounds.
- First Play creates one run and locks configuration atomically; Stop/Re-open/Archive/Clone preserve their distinct semantics.
- Every committed draw is unique, persisted before reveal, recoverable under failure, and conserves eligible/remaining/drawn counts.
- Samsung Tab S10+ local APK works offline, including manual media import, sound check, rotation/window resize, interruptions and Stop restoration.
- Encrypted DB and media paths pass wrong-key/tamper/sidecar/plaintext-cache inspection in release builds; no hidden plaintext engine fallback.
- iOS equivalence is demonstrated separately before cross-platform completion; Android pilot acceptance never implies iOS validation.

Performance targets retained from research: Spin feedback ≤100 ms; draw commit p95 ≤250 ms under media read load; warm list ≤500 ms; cold interactive home ≤3 s excluding OS launch delay. Add first-run 100,000-ticket preparation target ≤5 s on the Tab S10+ with visible progress. Profile at 60 Hz, record p95/p99 frame times, missed-frame rate, peak memory and thermal trend for at least 30 minutes. Initial media read-cache budget is 8 MiB; decoded-frame memory is measured separately. These are targets, not measurements. Failure triggers optimisation or an explicit target/design review, not an unsupported performance claim.

## 12. Deferred decisions and change control

Hardware firmware, a physical iPad/macOS build environment, final app identifiers/signing custody and paid-ticket/prize use are not yet established. They are tracked as setup or distribution dependencies in the plan. They do not block drafting or the local Android route. No store publication is planned for the initial pilot.

Any change to database-only media, key/backup policy, guest privileges, redraw behaviour, permanent lock or eligibility fairness requires a decision record and user approval. Implementation details such as tuned chunk/cache sizes may change within the accepted security/data contract, with measurements recorded. No implementation milestone may silently claim cross-platform completion while iOS gates remain untested.
