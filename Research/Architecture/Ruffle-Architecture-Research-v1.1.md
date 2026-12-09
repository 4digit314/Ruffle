# Ruffle: architecture and design research

| Item | Value |
|---|---|
| Application | Ruffle |
| Requirements author | Bappa Dey |
| Input | Ruffle App Requirement v1 supplied in this chat |
| Task | Task-v1.1: architecture and design research |
| Research date | 9 December 2026 |
| Status | Architecture and subsequent implementation plan approved by user on 9 December 2026 |
| Target | Android tablets and iPad, with usable phone layouts |

## 1. Recommendation and approval boundary

**Approval record (9 December 2026):** The user replied “Plan approved” to the architecture research handover. This approves progression to Task-v1.2. The original proposal text below is retained as the research record; its pending-approval wording is historical. During planning the user selected Samsung Galaxy Tab S10+ as the initial Android acceptance device and local distribution for testing. The implementation plan has its own approval gate before GitHub project/repository/work-item creation.

Build an entirely offline Flutter application in Dart, with a shared adaptive UI and domain model, a transactional encrypted SQLite database accessed through Drift, and small Kotlin/Swift adapters for authentication, presentation controls and media playback. Use an explicit raffle state machine and cryptographically secure integer sampling without replacement. Persist each winning ticket before revealing it.

Recommended database integration: Drift NativeDatabase with SQLite3 Multiple Ciphers, using an explicitly configured, authenticated ChaCha20-Poly1305 cipher. Keep user media as chunked BLOBs in the encrypted database to honour the literal database-only requirement. This adds native media integration and must pass a physical-device feasibility check before the stack is finalised. SQLCipher remains a credible alternative if support or independent security assurance outweigh integration simplicity; do not confuse its implementation with SQLite3 Multiple Ciphers' compatibility mode.

Approve the following package of decisions before Task-v1.2:

1. **Shared app:** Flutter, modular local architecture, no backend, accounts, telemetry or runtime cloud dependencies.
2. **Platform contract:** full-screen presentation with best-effort supported controls and a preparation checklist; ordinary consumer devices cannot guarantee suppression of every interruption or automatic restoration of every global setting.
3. **Fairness and recovery:** integer tickets, unbiased selection without replacement, committed results before animation, immutable draw history, no restart that resets previous winners.
4. **Event rules:** event-local calendar dates, permanent draw configuration lock after first Play, and separate closure, archival and session states.
5. **Permissions:** device authentication grants a short admin session; unauthenticated participants can only append defined guest registration data before the event locks and operate Play.
6. **Storage:** encrypted database including imported media; secure keys kept in platform Keychain/Keystore, bundled assets kept in the app package, no automatic app-data cloud backup. These two necessary storage exceptions are explicit.
7. **Product defaults:** the proposed bounds, clone rules, midnight policy and completion/Stop semantics below.

These are recommendations, not recorded approvals. This document is the research deliverable, not an implementation plan. No application code, GitHub repository, project, milestone or issue is created by this task. After architecture approval, prepare the detailed technical design and implementation plan for a second approval. Only then create the milestone-based GitHub plan, personal project `Ruffle-Project`, public repository `Ruffle`, milestones `RUFLE-Mx`, and work items following `RUFFLE-XY-Mn-mm`. Define the `XY` module codes and exact numbering during planning; retain the requested spelling of both identifier formats.

## 2. Context, evidence and assumptions

The local workspace was empty at inspection and is not presently a Git repository. No existing implementation, dependency constraints or AGENTS.md instructions were found in the workspace or inspected ancestor paths. Framework rankings therefore assume a small team with no declared preference for Dart, TypeScript, Kotlin or C#.

Official platform and framework documentation and package maintainer documentation were consulted. Links appear beside factual claims. Design decisions, limits, scores and targets are engineering proposals rather than vendor guarantees. Documentation changes over time; select and lock a mutually compatible stable SDK/plugin set during planning. No proof-of-concept, device benchmark, security audit or store review has been performed.

Assume one device hosts an event, physical tickets exist outside the app, and the app selects winners rather than selling tickets or handling payments. Each entered eligible ticket has equal probability, including tickets whose holder has not entered a guest name. There is no cross-device synchronisation, remote participant registration, online licensing check or external randomness service. Guest count does not determine ticket count: one guest may hold multiple tickets.

## 3. Requirement corrections and proposed interpretations

The input repeats some requirement IDs. Traceability below uses the original IDs with descriptive qualifiers instead of silently assigning new IDs.

| Gap or conflict | Proposed resolution and rationale |
|---|---|
| “Random number (a real number)” searched in an integer ticket list | Select a uniform integer index into remaining tickets. Floating-point matching is unsuitable and retrying across gaps is inefficient. |
| Non-admin can “add data”, but admin alone modifies event data | Allow append-only guest registration before first Play. Event metadata, ticket eligibility, prizes, settings and media remain admin-only. Guest edits/removals require admin. This interpretation needs approval. |
| First Play freezes event; Re-open otherwise permits changes | First Play permanently freezes event configuration and roster. Re-open removes administrative closure only; it never unfreezes a started raffle or restores winning tickets. Clone to create a fresh raffle. |
| Open status when date is in the past is undefined | Store Open/Closed explicitly; show date eligibility separately as Upcoming/Today/Past. An Open past event is labelled “Open · Past” and cannot start a new session. |
| Archive wording contradicts itself | Archive hides an event from default lists without deleting it. Provide Archived filter and admin Unarchive. Archive does not mean Close. |
| Clone omits date but not start time/guest/history behaviour | Copy name with “copy” suffix, organiser, description, ticket configuration, prize/guest capacities and presentation configuration. Clear date and start time, guest records, session, winners, closure and archive state. Reuse immutable local media references. |
| Stop versus Pause versus Close | Pause retains the active presentation. Stop exits presentation and retains draw progress. Close is an admin lifecycle operation. Completing all prizes ends drawing but does not silently Close the event. |
| Winner absent, wrong ticket, redraw, undo unspecified | No undo, reset, automatic redraw or substitute winner in v1. Any future forfeiture/replacement must be a separate auditable feature with explicit prize rules. |
| Ticket ranges may overlap or be huge | Validate inclusive integer ranges; reject overlaps and duplicate tickets with precise errors. Sort ranges and optionally coalesce adjacency. Enforce a proposed total eligibility bound. |
| Event timezone and current date unspecified | Store calendar date, local start time and IANA timezone. Compare “today” in the event timezone; start time is informational. Handle DST ambiguity explicitly in event creation. |
| Crossing midnight or changing device clock | A session started on its event date may continue across midnight, including recovery/resumption of that same session. No new session for an expired event. Record clock changes; offline operation cannot attest correct wall-clock time. |
| Guest count and prize count lower limits unspecified | Guest capacity 0–1000; prize count 1–1000 and no larger than eligible ticket count. Zero guests does not prevent a ticket-only raffle. |
| All data only in database versus OS secrets/assets | Persist application records and imported media in the encrypted DB; use the OS secure store for keys and app package for bundled public assets. Runtime decoded buffers are temporary memory, not a second persistent store. |

### Proposed input bounds

Use trimmed Unicode text, measured as user-perceived characters: event name and organiser required, description optional, each at most 128 characters. Guest display names: 1–128 characters, guest capacity enforced on registration. Country required; allow offline city search and a manual city entry for missing places. No GPS permission is needed.

Propose ticket numbers 1–999,999,999, total eligible tickets at most 100,000, and at most 1,000 entered ranges. Leading zeros may be a display width, not a different ticket identity. Count-plus-start computes inclusive end as `start + count - 1`, checks overflow/bounds, and displays a confirmation summary. Store normalised ranges for both input methods; allow the user to switch input style only when equivalence is clear. These bounds are not in the source and require approval.

Date selection may include past events for recordkeeping, with a clear non-playable warning. Default timezone to the device zone but show and persist it explicitly. Pin bundled timezone data and an offline country/city catalogue with version and licence; update them through app releases. Do not assume that a country uniquely determines a timezone.

## 4. Technology comparison

### Selection criteria

Weights reflect this application's needs: shared animated presentation 25%, tablet/phone UI 15%, native device/media integration 20%, encrypted local data 15%, delivery/maintenance effort 15%, testing/tooling 10%. Scores are judgement calls from 1 (poor fit) to 5 (strong fit), assuming equal team familiarity; they are not measured performance results.

| Option | Animation | Adaptive UI | Native integration | Local data | Effort | Testing | Weighted / 5 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Flutter + native adapters | 5 | 5 | 4 | 4 | 4 | 4 | **4.40** |
| Kotlin Multiplatform + Compose UI | 4 | 4 | 4 | 4 | 3 | 4 | 3.85 |
| React Native + native modules | 4 | 4 | 4 | 4 | 3 | 4 | 3.85 |
| .NET MAUI | 3 | 4 | 4 | 4 | 3 | 4 | 3.60 |
| Separate SwiftUI/UIKit and Compose apps | 5 | 5 | 5 | 5 | 1 | 3 | 4.20 |
| PWA / WebView-first app | 3 | 4 | 1 | 2 | 4 | 4 | 2.85 |

**Flutter — recommended.** Shared rendering suits a distinctive wheel, large winner numerals and coordinated backgrounds. Flutter supports Android/iOS and native interop; iOS builds require macOS. Its Impeller renderer is designed for predictable rendering, but actual video-plus-animation performance still requires device profiling. Adaptive layouts should respond to available window size. [Platform integration](https://docs.flutter.dev/platform-integration), [Impeller](https://docs.flutter.dev/perf/impeller), [adaptive UI guidance](https://docs.flutter.dev/ui/adaptive-responsive/general).

**Kotlin Multiplatform — strong alternative for a Kotlin team.** It can share business logic or UI through Compose while retaining native code. It remains a credible choice; the recommendation is not based on treating iOS support as experimental. It introduces Kotlin/Swift boundaries and a different library/build ecosystem that the team must support. [Kotlin Multiplatform FAQ](https://kotlinlang.org/docs/multiplatform/faq.html).

**React Native — strong alternative for a React/TypeScript team.** Its current architecture supports modern rendering capabilities; avoid comparisons based solely on the legacy JavaScript bridge. The wheel and encrypted media would still need careful animation and native integration choices. Existing React expertise could reverse the effort ranking. [React Native architecture](https://reactnative.dev/architecture/landing-page).

**.NET MAUI — viable if C# expertise dominates.** It shares code and UI across mobile platforms and allows platform-specific code. It offers no exemption from iOS device restrictions; custom animated presentation and encrypted media need their own validation. [Microsoft MAUI overview](https://learn.microsoft.com/en-us/dotnet/maui/what-is-maui?view=net-maui-10.0).

**Separate native apps** give direct control over supported APIs and strong platform conventions, but duplicate UI and integration work. The table shows their technical strength; Flutter wins on the project's likely maintenance needs. Choose native if the encrypted media spike shows unacceptable integration complexity or the team already has both native skill sets.

**PWA/WebView-first** is a weaker fit for durable encrypted local storage, controlled device presentation and native media access. A game engine could render the wheel but adds complexity to forms, accessibility and local administration; a simple wheel does not justify that runtime.

### Recommended components and ownership

| Concern | Proposal | Reason / limitation |
|---|---|---|
| UI / wheel | Flutter widgets, CustomPainter, animation controllers | One rendering model; draw only a readable wheel segment. No game engine required. |
| State / dependencies | Riverpod as a candidate, explicit immutable session states | Keep domain invariants outside widgets; validate package/version in planning. |
| Routing | go_router candidate; route guards call application authorisation | Hiding a menu is not sufficient permission enforcement. |
| Persistence | Drift NativeDatabase in background worker + SQLite3 Multiple Ciphers | Typed queries, transactions, schema migration; encryption must be configured explicitly. |
| Admin authentication | local_auth, native credential fallback | Uses OS authentication; does not identify a unique person. |
| Key storage | flutter_secure_storage candidate behind KeyVault interface | Inspect actual options and fail-closed behaviour; do not rely on defaults alone. |
| Media | Native Media3 / AVPlayer behind MediaPlayback interface | Custom byte-range access to encrypted DB media; bundled assets can use standard player support. |
| Device controls | Kotlin/Swift PresentationDevice adapter | Return supported/denied/manual/failed per capability. |
| Dates / locations | Bundled IANA timezone data + offline place catalogue | Entire flow works without a connection; data licences and sizes need review. |

Drift's current documentation recommends NativeDatabase with SQLite3 Multiple Ciphers; older `sqlcipher_flutter_libs` setup is no longer the straightforward supported route. This is a material dependency change to verify when versions are pinned. [Drift encryption guide](https://drift.simonbinder.eu/platforms/encryption/).

The currently published Flutter support matrix includes Android API 24+ and iOS 15+ at its lower end. Recommend an initial **product** floor of Android 10/API 29 and iOS/iPadOS 16, subject to the actual event devices and final plugin set. This is a scope choice, not a claim that those old OS versions still receive security updates. Target current store-required SDKs and test current released OS versions before distribution. [Flutter supported platforms](https://docs.flutter.dev/reference/supported-platforms).

## 5. Device capabilities and required amendments

The baseline is an ordinary app on a personal device. A separate managed-device deployment is optional and out of v1 scope unless explicitly approved.

| Requirement | Android ordinary app | iPhone / iPad ordinary app | Recommended contract |
|---|---|---|---|
| Full screen | Immersive system bar handling; user/system may reveal bars | Hide app chrome and request supported system UI presentation | Best effort; OS gestures and critical system UI retain priority. |
| Suppress all notifications/pop-ups | DND requires user-granted policy access; not absolute | No general public API to disable all other apps' notifications/Focus | Preparation checklist; never promise interruption-free operation. |
| Set system volume/unmute to 75% | Media stream adjustments are possible within OS/policy limits | System output volume is read-only to apps; user adjusts via system volume control | App playback gain defaults to 75%; show user system-volume control and sound check. Android system override optional, explicit and tested. |
| Brightness 75% | Prefer window brightness override, not global settings permission | Screen brightness API available; lifecycle restoration needs testing | Apply supported override, snapshot and restore when possible. |
| Enable Bluetooth | Modern apps cannot silently toggle adapter | No general public radio-toggle API | Ask user to connect speaker in system settings; do not add BLE scanning just for audio output. |
| Enable global auto-rotate | Global setting changes require additional privileges/permission | No general global auto-rotate toggle | App supports rotation; request landscape where allowed and adapt if ignored. |
| Force landscape | Requests can be ignored on large screens in current Android | App/window/orientation policies constrain requests | Prefer landscape, make portrait and multi-window fully usable. |
| Restore everything on Stop | Only changes actually owned/permitted can be undone | Same limitation; some settings are user-controlled | Restore app-owned changes; do not claim universal crash-safe restoration. |

Android 13+ restricts Bluetooth enable/disable for ordinary apps; user consent can be requested with the supported enable intent. [Android Bluetooth changes](https://developer.android.com/about/versions/13/behavior-changes-13), [BluetoothAdapter reference](https://developer.android.com/reference/android/bluetooth/BluetoothAdapter). Core Bluetooth is an accessory API, not a solution for managing system audio pairing; keep this app's Bluetooth flow manual. [Apple Core Bluetooth](https://developer.apple.com/documentation/corebluetooth).

For apps targeting Android 15+, DND changes contribute app rules rather than replacing global policy. Remove/deactivate only Ruffle's own rule when leaving Play; preserve other rules. Android 16/API 36 introduced large-screen orientation changes, and its documentation states the temporary opt-out does not apply at target API 37. Do not depend on landscape locking for a tablet UI. [Android DND behaviour](https://developer.android.com/about/versions/15/behavior-changes-15#dnd-changes), [large-screen orientation](https://developer.android.com/about/versions/16/behavior-changes-16).

Apple directs apps to offer user volume controls rather than programmatically setting system output volume. Android window brightness is preferable to a global change. [Apple outputVolume](https://developer.apple.com/documentation/avfaudio/avaudiosession/outputvolume), [Android screenBrightness](https://developer.android.com/reference/android/view/WindowManager.LayoutParams), [Apple brightness](https://developer.apple.com/documentation/uikit/uiscreen/brightness).

For a stronger kiosk deployment, Android lock task mode requires DPC allowlisting. Apple's autonomous Single App mode requires supervised MDM configuration; ordinary Guided Access is user-operated. These deployment models add provisioning/support responsibilities and do not justify an unconditional promise about every system interruption. [Android lock task](https://developer.android.com/work/dpc/dedicated-devices/lock-task-mode), [Apple Single App API](https://developer.apple.com/documentation/uikit/uiaccessibility/requestguidedaccesssession(enabled:completionhandler:)), [Guided Access](https://support.apple.com/en-gb/111795).

### Enter, pause, stop and recover

Before Play, display event identity, ticket eligibility summary, prizes remaining, screen/sound preview and capability results. Block invalid raffle data. Let the operator acknowledge manual presentation steps separately; lack of Bluetooth or DND permission must not corrupt or reset a raffle.

Capture a restoration record before changing a supported setting: original value, requested value, applied result and ownership. Undo partial changes if entry fails. Pause retains presentation overrides while foregrounded. Stop removes overrides, releases audio focus and restores supported settings; it never discards draw progress. Backgrounding is a separate safety transition: pause media/drawing, release transient resources and clear admin access. Reapply supported presentation overrides on explicit resume without replacing the original restoration baseline.

After a crash, reopen in recovery/paused mode. Restore any outstanding owned settings where possible, disclose manual steps and recover the last committed result. Avoid overwriting a newer user setting: restore a global value only when it is still the value Ruffle applied, where comparison is reliable. Prefer window-scoped changes. A force kill or power loss can prevent cleanup; exact restoration in every failure case is infeasible.

## 6. Application architecture

Use a modular monolith inside one app, with no server or microservices. The few platform-specific integrations sit behind interfaces so domain behaviour can be tested without a device.

```mermaid
flowchart TB
    UI[Adaptive admin and operator UI] --> APP[Application commands and authorisation]
    APP --> DOMAIN[Event rules and raffle state machine]
    APP --> REPO[Repositories and unit of work]
    REPO --> DB[(Encrypted local SQLite database)]
    APP --> AUTH[Device authentication and key vault]
    APP --> DEVICE[Presentation capabilities and restoration]
    APP --> MEDIA[Background and audio orchestration]
    MEDIA --> STREAM[Native media byte-range adapter]
    STREAM --> REPO
    AUTH --> OS[Android and iOS APIs]
    DEVICE --> OS
    STREAM --> OS
```

Suggested feature boundaries: Events, Registration, Raffle, Media, Presentation, Security and Settings. Share value types for TicketNumber, TicketRange, EventLocalDate and EventId. Application commands coordinate transactions; widgets never mutate database rows directly. Repositories expose intent such as `startEvent`, `commitDraw` and `closeEvent`, rather than unrestricted CRUD.

Only one draw command may execute at a time. Use a single database writer and transactional invariants; media reads run in a separate bounded path. Add optimistic version checks for stale screens, even on one device, because multiple routes and async callbacks can race. Platform callbacks must return to the session controller rather than directly selecting numbers.

### Conceptual data model

This is an architectural model; exact SQL, migrations and API signatures belong to Task-v1.2.

| Entity | Main fields / relationships |
|---|---|
| Event | UUID, text fields, local date/time, IANA zone, location, guest capacity, prize count, Open/Closed, archived flag, configurationLockedAt, version |
| TicketRange | Event FK, inclusive start/end, normalised order; total count validated without expanding first |
| Guest | Event FK, display name, creation time and append audit; optional ticket mapping only if separately approved |
| RaffleRun | One persistent run per event, immutable ticket/prize snapshot, algorithm version, eligibility hash, progress, lifecycle state |
| RemainingTicket | Run FK, dense position, ticket number; unique run/position and run/ticket |
| Draw | Run FK, ordinal, ticket number, request UUID, committed time, reveal acknowledgement; unique run/ordinal, run/ticket and request UUID |
| MediaAsset / MediaChunk | Type, content hash, length, codec/dimensions/duration, ordered encrypted-database chunks, import completion status |
| MediaAssignment | Asset FK, home/event background role, playlist order, mode, duration and crop preferences |
| Settings | Versioned global defaults and event overrides; effective event settings snapshotted at first Play |
| AuditEntry | Sequence, action, event/run reference, timestamp, reason, admin/operator mode; no claim of named personal identity |
| PresentationRestoration | Original/applied settings, capability outcomes, pending cleanup; survives abnormal exit |

Use foreign keys and transactions for consistency. Index event date/status/archive filters, draw ordinals, remaining positions, and media chunk lookups. Reference-count or trace media assignments before garbage collection; cloning must not duplicate large videos. Separate media import staging from completed assets so interrupted imports can be removed safely. Never delete a media asset referenced by a locked event.

### State and authorisation rules

Keep three axes separate:

- **Administrative lifecycle:** Open or Closed, plus independent archive flag. Closing prevents further domain changes until authenticated Re-open. Active presentation must be stopped first.
- **Configuration:** Editable before first Play; permanently Locked after successful initialisation of the run, including if the operator stops without spinning.
- **Presentation/run:** NotStarted → Ready → Drawing → Revealing → Ready, then Completed; Paused and Stopped retain progress. Recovery enters Paused with any pending committed reveal.

Draw commit moves the durable run to Revealing. Reveal acknowledgement returns it to Ready or Completed. Presentation animation state can be ephemeral; committed winner identity cannot be. Pause during a draw blocks subsequent requests and pauses presentation; resuming reveals the already committed ticket. Stop during a reveal retains that ticket for recovery.

| Operation | Participant/operator without admin | Authenticated admin |
|---|---|---|
| View home / playable events | Yes, public-safe details | Yes |
| Append guest registration | Only Open, unarchived, unlocked event within capacity | Yes under same event rules |
| View guest roster / sensitive metadata | No by default | Yes |
| Create/edit metadata, tickets, prizes, media | No | Open and unlocked only |
| Start, spin, pause, resume, Stop | Yes, subject to date/state rules; Stop confirmed | Same rules |
| Close/Re-open, archive/unarchive | No | Yes; no active presentation; audit action |
| Clone / settings | No | Yes; clone does not copy private roster/history |
| Delete/reset results | No | No reset; permanent deletion deferred pending retention policy |

Enforce these rules in application services and repository write paths, not just route visibility. Recheck current authorisation and event version immediately before mutations. A non-admin cannot exploit guest registration to change eligible ticket numbers or prize limits.

## 7. Fair draw algorithm and durability

### Selection

At first Play, normalise and validate all ticket ranges, check `1 <= prizeCount <= eligibleCount`, and initialise the run and remaining-ticket pool atomically. A 100,000-ticket cap makes an explicit pool practical and easy to verify. Preserve the snapshot even if source presentation screens change later.

For each Spin:

1. Reject unless Ready with prizes and tickets remaining. Disable the Spin control immediately and serialise commands.
2. Start a write transaction and recheck run version/state. If the request UUID already has a committed Draw, return that same Draw.
3. Let `N` be remaining count. Generate `i = Random.secure().nextInt(N)`.
4. Read ticket at dense position `i`. Replace that position with the final remaining ticket and delete the final position (or just delete when `i` is final).
5. Insert the immutable Draw with next ordinal and request UUID, update the count and run state to Revealing, and commit.
6. Only after commit, animate the wheel toward the selected ticket and play the winner cue. Acknowledge presentation separately; acknowledgement does not change winner eligibility.

Dart documents `Random.secure` as cryptographically secure and `nextInt` as uniform over its integer interval. Fail safely if a secure generator is unavailable; never fall back to a clock seed or predictable PRNG. The proposed cap is well inside the documented integer range. [Secure RNG](https://api.dart.dev/dart-math/Random/Random.secure.html), [uniform integer API](https://api.dart.dev/dart-math/Random/nextInt.html).

All remaining tickets occupy exactly one position. Every position is chosen with probability `1/N`, hence every ticket has probability `1/N`; swap-delete preserves that invariant. This avoids modulo bias from hand-written random-byte reduction and avoids retrying across sparse ticket gaps. Winner uniqueness is also enforced in the database.

Selection does not depend on animation frame rate, gesture velocity, background media, guest name or wheel segment layout. The wheel illustrates a committed draw; it is not a physics-based random source. Show this simply in About/Rules. Use a visual sample of segments for readability rather than pretending that thousands of tickets fit on a physical half-wheel.

### Failure cases

| Failure | Required outcome |
|---|---|
| Repeated tap / callback retry | One logical draw; same request UUID returns same committed result. |
| Crash before commit | Transaction rolls back; no winner is announced. |
| Commit succeeds but reply/animation fails | Reload committed draw; show “Recovered draw 4: ticket 127”. Never select a replacement. |
| Crash after reveal before acknowledgement | Same result may be shown again, explicitly labelled; ordinal/prize count unchanged. |
| Storage full or encrypted DB cannot be written | Refuse to announce a winner; retain previous valid progress. |
| Pause/Stop / rotation / audio interruption | Preserve winner, count and next draw eligibility. |
| No prizes or no eligible tickets left | Disable Spin and show completion or consistency error as appropriate. |

Use durable SQLite transaction settings appropriate to power-loss safety, provisionally WAL plus FULL synchronous, and verify the encrypted build's journal/WAL handling. Avoid maintaining an authoritative in-memory pool that can diverge from committed state. Rebuild UI state from the database after restart.

Hash the immutable eligibility snapshot and retain algorithm version and ordered draw history for local explanation. A local hash chain can detect accidental corruption but is not independent evidence against a device owner who controls the app and storage. Encryption and secure randomness do not certify a regulated raffle or prevent all intentional manipulation on a compromised device.

## 8. Security, encryption and local-only storage

### Threat model and admin access

Protect guest information, media, configuration and results at rest, and prevent casual unauthorised event modification when the tablet is handed around. Device authentication proves that the OS accepted an enrolled credential; it cannot distinguish the owner from another person who knows the device passcode or has enrolled biometrics.

Use the OS authentication prompt with credential fallback (PIN/passcode/pattern/biometric as supported). Never collect, store or compare the device passcode. Require secure device lock setup before event creation; deny admin operations when authentication is unavailable, cancelled or locked out. Provide setup guidance, not an unauthenticated fallback. The maintained Flutter `local_auth` plugin supports these flows. [local_auth documentation](https://pub.dev/packages/local_auth).

Propose a two-minute admin inactivity timeout, explicit Lock Admin, and immediate lock on backgrounding and entering Play. Reauthenticate for Re-open and other significant lifecycle changes. A Play session runs without repeated biometric prompts: operator authorisation is an application policy, distinct from database key availability. Limit participant views to necessary event details and avoid showing guest names in public winner animations by default.

### Encryption and keys

Generate a high-entropy 256-bit database secret at first setup. Store it through a KeyVault backed by iOS Keychain and an Android Keystore-protected wrapping key. Keep wrapped material separate from the encrypted DB. Only unwrap while the device/app is in an allowed foreground state. Do not embed the key in source, derive it from device ID, log it, or place it in ordinary preferences.

Android Keystore supports non-exportable keys and hardware binding where available; hardware protection must be detected rather than promised for every tablet. iOS Keychain accessibility should be device-only, non-synchronising and as restrictive as operation permits; `WhenPasscodeSetThisDeviceOnly` is the preferred candidate for foreground-only use. Removing the passcode deletes items in that class, so recovery implications must be communicated. [Android Keystore](https://developer.android.com/privacy-and-security/keystore), [Apple Keychain accessibility](https://developer.apple.com/documentation/security/restricting-keychain-item-accessibility).

The DB key must be available during permitted participant use without authenticating on every draw. It therefore cannot be tied solely to an admin biometric prompt for every access. Separate OS key protection from admin write authorisation. Close the DB and release key references on lock/background where feasible; decrypted data and keys necessarily exist in process memory while running. Dart garbage collection does not guarantee immediate secret zeroisation.

The secure-storage plugin is an integration candidate, not a security proof: its current Android implementation and migration behaviour differ from older examples. Explicitly configure and test required protection; reject silent insecure fallback. [flutter_secure_storage documentation](https://pub.dev/packages/flutter_secure_storage).

### Cipher options

| Option | Assessment |
|---|---|
| Platform filesystem protection alone | Useful additional layer; insufficient as the only explicit application database encryption decision. |
| Drift + SQLite3 Multiple Ciphers, ChaCha20-Poly1305 | Recommended integration starting point: authenticated page encryption and current Drift guidance. Validate exact build, configuration and sidecar behaviour. |
| SQLCipher Community / supported commercial build | Established encrypted SQLite alternative with page encryption/authentication; commercial support may justify additional integration/build cost. |
| Hand-written field encryption | Avoid as primary storage: leaks schema/query metadata and multiplies key, index and migration complexity. |

SQLite3 Multiple Ciphers documents ChaCha20-Poly1305 with per-page authentication and a salted KDF. Explicitly choose cipher/version parameters before opening the DB; do not depend on a mutable default. “Optimal” here means authenticated encryption, safe key handling and measured tablet performance, not a claim that one algorithm universally wins. [Cipher documentation](https://utelle.github.io/SQLite3MultipleCiphers/docs/ciphers/cipher_chacha20/).

SQLCipher documents AES-256 page encryption; its Community edition has attribution obligations and commercial editions have separate terms. Treat the encryption engine as a deliberate dependency, not an interchangeable filename. [SQLCipher design](https://www.zetetic.net/sqlcipher/design/), [licensing](https://www.zetetic.net/sqlcipher/license/).

Before acceptance, test correct-key reopen, wrong-key rejection, altered-page rejection, encrypted WAL/journal/temp handling, migration, interrupted writes and installed release builds on both platforms. Set temp operations to memory where supported and verify behaviour. Do not print encryption pragmas containing secrets. Secure store invalidation must produce a clear locked/unrecoverable state, never silently replace a populated DB with a new empty one.

### Local-only contract and data lifecycle

Persist event records, guest data, draw history, imported media and settings in app-private encrypted databases. Bundled public images/animations/sound/video remain packaged assets. Keys live in platform secure storage. No analytics, advertising, remote crash upload, network location lookup or cloud sync. Audit logs containing application data belong inside the encrypted DB; ordinary diagnostic logs must omit names, tickets, media paths and keys.

Disable app-data automatic backup and exclude DB, sidecars, key wrappers and media from backup/device transfer rules as applicable. Android backup behaviour varies with OS and device-transfer paths, so use explicit extraction rules and test actual target devices. On iOS mark application data as excluded from backup and select non-synchronising key attributes. This is a best-effort application contract, not control over every forensic/device-management copy. [Android backup](https://developer.android.com/identity/data/autobackup), [Apple backup exclusion](https://developer.apple.com/documentation/foundation/urlresourcekey/isexcludedfrombackupkey).

Do not automatically export anything. A future user-triggered encrypted local archive could improve recoverability but needs separate approval for storage destination, password/KDF and key portability. Under the proposed v1 policy, uninstall, device loss or key invalidation can permanently lose the data; archive only hides it within the app. Source photos/videos remain in their original provider or photo library and are outside Ruffle's storage control; the app must not claim to remove or encrypt those originals.

Archive is reversible visibility management, not erasure. Permanent event deletion, guest retention duration and whole-app reset need a product policy before implementation planning is finalised. Proposed default: no permanent-delete UI in v1; provide storage usage and a clear retention limitation. A future deletion feature must handle shared media, WAL/checkpoints and backup copies; row deletion alone cannot promise forensic erasure.

## 9. Media architecture and performance

### Honour database-only media storage

Store imported assets as ordered, bounded BLOB chunks (provisionally 256 KiB) with a complete flag, length, digest and metadata. Import incrementally into an encrypted staging area and publish references only when validation completes. Generate thumbnails into the same encrypted DB. Keep only a bounded amount of decoded content in memory. Use an async media read service so streaming cannot starve draw transactions.

Stock Flutter `video_player` uses native playback and supports ordinary assets/files/network sources; that does not establish support for encrypted database byte sources. Proposed custom adapters supply seekable bytes to Android Media3 DataSource and iOS AVAssetResourceLoader. Exact Flutter texture/platform-view wiring, queueing, cancellation and codec behaviour require a proof-of-concept. [Flutter video_player](https://pub.dev/packages/video_player), [Media3 customisation](https://developer.android.com/media/media3/exoplayer/customization), [AVAssetResourceLoader](https://developer.apple.com/documentation/avfoundation/avassetresourceloader).

Do not silently decrypt videos into persistent plaintext temporary files to make a plugin work. System import/decoder components may have their own transient buffers; app-owned files and caches must be inspected. If database streaming cannot meet stability/performance targets, return for a specific requirement amendment: encrypted app-private media files with DB metadata. That is the simpler conventional alternative, but it is not authorised by the present literal database-only requirement. Changing Flutter to native apps would not remove the underlying media-storage problem.

### Formats and orchestration

Bundle at least one static raffle background, one lightweight animation, a small set of short videos, and a licensed celebration sound. Prefer code/vector animation for the wheel and confetti; support imported GIFs through bounded decoding. Use a conservative shared import profile such as JPEG/PNG, bounded GIF and MP4 H.264/AAC, validated against actual devices. Offer clear rejection or optional native conversion for unsupported HEIC/HEVC inputs; do not promise every gallery format works.

Proposed initial bounds: image dimensions at most 4096×4096 after downsampling; animation at most 15 seconds/1024×1024; video at most 60 seconds, 1080p and 100 MiB; total imported-media budget 1 GiB. These are provisional safety limits, not platform limits. Check available storage before import/migration; report actionable errors and leave completed assets intact on failure.

Backgrounds support Single, Ordered loop and Random without immediate repeat. Store playlist order and image display duration; use video completion for advancement. Background media randomness must be independent of the winning-ticket generator. Defer media switches during a reveal, prebuffer only the next item, and fall back to a built-in static image when decoding fails. Media failure must not choose another winner.

Home-screen media has its own global assignment; event backgrounds use global defaults with event overrides. Freeze effective event settings on first Play. Default background videos muted; celebration audio ducks/pauses background audio. Handle interruptions, headphone removal and Bluetooth disconnect by pausing and showing an operator notice; do not unexpectedly raise device volume. Include a sound-check button before entering Play.

Target a 60 Hz presentation on the baseline tablet (roughly 16.7 ms/frame), measure missed-frame percentiles and thermal behaviour during video-plus-wheel playback, and test a 30-minute session. Targets for validation: Spin feedback within 100 ms, local draw commit p95 within 250 ms under concurrent media reads, warm event list within 500 ms, cold interactive home within 3 seconds excluding OS start delay. These are proposed acceptance targets, not achieved benchmarks. Database work and image processing must not block the UI thread.

## 10. UX/UI recommendations

### Navigation and administration

Keep the specified burger drawer and headings **Events**, **Play**, **Settings** on compact screens. On wide tablets offer a persistent side panel using the same destinations; this is a proposed enhancement to the drawer requirement. No drawer appears in Play. Use a short, skippable raffle-themed startup animation while loading secure storage; honour reduced motion and never delay recovery behind a long animation.

Home shows the selected background, today's playable events and a clearly labelled Admin unlock action. Show non-admin disabled admin actions with a lock and explanatory text, or route them through authentication. Settings groups: Event defaults, Play presentation, Media library, Device preparation, Privacy/storage, About/licences. An operator can see preparation status but cannot alter admin configuration.

Create/Edit uses a tablet two-column form or phone stepper with four groups: Details, Date/location, Tickets/prizes, Media/review. Keep validation inline, preserve unsaved work in memory and confirm discard. Show ticket range previews, total eligible count and prize sufficiency before Save. Provide preview without committing the first-Play lock or consuming real tickets; demo draws must be clearly labelled and isolated from event data.

Manage Events uses a selectable, virtualised table on wide screens. Prioritise name, date/zone, status, lock state and progress; expose other metadata in a detail panel rather than forcing every field into narrow columns. On phones use cards with selection mode. Add search, sorting and Open/Closed/Archived/date filters, empty states and a visible selection count. Keep text labels alongside toolbar icons.

| Action | Enablement / behaviour |
|---|---|
| Create | Always available as a toolbar action; admin authentication still required. |
| Edit | Exactly one Open, unlocked event. Explain a disabled action. |
| Clone | Exactly one event; prefilled form with cleared date/time; user saves explicitly. |
| Close | One or more Open events, no active presentation; confirm count and audit. |
| Re-open | Visible for nonempty selection consisting only of Closed events; fresh admin authentication; lock/history retained. |
| Archive | Selected events with no active presentation; hide from default view, undo via Archived filter. |
| Unarchive | Selected archived events; eligibility/status unchanged. |

Batch actions should be atomic for the selected set where practical; validate all selected rows first and explain conflicts. No generic Delete button is implied merely by the word CRUD while retention remains undecided.

Guest registration should show remaining guest capacity, minimal fields and a clear Add confirmation. Prevent accidental repeated submission with a request token; allow different guests to share a name. Freeze registration on first Play to respect the event lock. Ticket-to-person mapping and importing guest lists are optional future capabilities, not assumed v1 requirements.

### Play and operator controls

Play list contains unarchived Open events whose event-local date is today, with a Play/Resume button, prize count and progress. Add a separate “Resume interrupted raffle” entry for a previously started session permitted by the midnight policy. A completed run shows Results; it cannot draw again.

The presentation has a safe contrast layer over media, event title, a configurable-corner **Prizes remaining** counter, a large central winner region, and the specified half-wheel anchored at the bottom. Provide a large Spin button and optional wheel tap/swipe equivalent. Disable all draw triggers during a committed reveal. Do not render all eligible numbers simultaneously; the final winning number must be unambiguous and large enough for a room.

Before the first draw show “Prizes remaining: 10”; after its commit show 9 and “Draw 1 of 10”. Keep these distinct to avoid countdown ambiguity. Show recent ticket winners in a collapsible strip; full ordered results remain available after Stop. If no eligible tickets remain unexpectedly, show a consistency error rather than continuing animation.

A top-edge in-app pull handle reveals the toolbar; also provide a visible Controls button and keyboard/screen-reader action. A system edge gesture may win over the app, so swipe alone is insufficient. Toolbar contains Pause while running, Resume while paused, and Stop in both modes. Pause shows a clear overlay; Stop asks confirmation and explains that results are saved. Back navigation follows the same Stop path. Provide a brief exit affordance even when immersive controls are hidden.

Keep winner celebrations brief and dismissible after the result is safely recorded. Respect reduced motion; replace flashes/confetti with a calm reveal. Use accessible names and focus order, screen-reader winner announcements once per draw identity, scalable text, large touch targets (provisionally 48 logical pixels), sufficient contrast, and visual alternatives to sound. Support portrait, landscape, split-screen, external keyboard and rotation without restarting the draw.

Wireframes and usability testing belong to the next stage. Prefer a short operator flow—select event, check preparation, start, spin, pause/stop—over showing administration controls in front of the audience.

## 11. Requirement coverage

| Original requirement(s) | Proposed coverage | Status / approval issue |
|---|---|---|
| Scope; RUF-OBJ-1 | Shared Android/iOS raffle app, adaptive tablet-first presentation | Covered by recommendation |
| RUF-OBJ-2 and repeated 2.1 | Event aggregate, create/edit metadata, ranges, organiser and separate guest registration | Clarify guest permissions and bounds |
| RUF-OBJ-3 | Device credential/biometric admin session, service-level checks | Device credentials identify an accepted OS user, not a unique owner |
| RUF-OBJ-4 | Append-only registration, Play controls | Approve exact “add data” interpretation and first-Play freeze |
| RUF-OBJ-5 | Home media assignment | Covered |
| RUF-OBJ-6 | Event playlist, random/sequential modes | Covered; encrypted media feasibility gate |
| RUF-OBJ-7 | Local encrypted DB including user media | Explicit OS key store and bundled-asset exceptions |
| RUF-OBJ-8 | Authenticated page encryption, platform key protection | Configure/test engine; “optimal” defined by security and measured performance |
| RUF-UX-1 | Short startup animation, reduced-motion path | Covered |
| RUF-UX-2 and 2.1 headings | Drawer, Events and create/manage destinations; optional wide panel | Approve adaptive panel variation |
| RUF-UX-2.1.1 and form fields | Form groups, offline date/time/zone/location, validation | Proposed lower bounds, capacities and ticket limits |
| RUF-UX-2.1.2 repeated grid/selection IDs | Adaptive table/cards, selection toolbar, filters, action rules | Archive/Past clarified; deletion deferred |
| RUF-UX-2.2 | Today's events, full-screen Play, toolbar, Pause/Resume/Stop | Add accessible Controls alternative; recovery entry policy |
| RUF-UX-2.3.1 | Capability-aware full-screen and preparation flow | Literal global device-control promises require amendment |
| RUF-UX-2.3.2 | Restore owned supported changes, recovery record | Universal crash-time restoration cannot be guaranteed |
| RUF-UX-2.3.3 and .1–.6 | Bundled and imported still/animation/video backgrounds | Covered subject to format/size approval and playback spike |
| RUF-UX-2.3.4 and .1 | Half-wheel, operator Spin | Covered; visual representation separated from random selection |
| RUF-UX-2.3.4.2 | Atomic initialisation, snapshot and permanent configuration lock | Covered; Re-open never resets lock |
| RUF-UX-2.3.4.3 | Secure integer sampling, remove winner, reveal/audio, prize countdown | Replace real-number/retry algorithm; durable recovery added |
| RUF-UX-2.4, .1–.2 | Grouped global/event/presentation settings | Event overrides frozen on first Play |
| Task-v1.1 | This research report and approval proposal | Delivered, approval pending |
| Task-v1.2 | Technical design, UX options, implementation plan then GitHub planning | Deferred until the specified approvals |

## 12. Verification strategy and feasibility gates

The next stage should turn these into acceptance criteria and a sequenced plan; no implementation work is authorised by this research output alone.

| Gate | Evidence required before committing the implementation approach |
|---|---|
| Encrypted persistence | Physical Android tablet and iPad release builds; correct/wrong key, tamper detection, WAL/journal/temp inspection, migration and interruption recovery. |
| Database media | Import and seek a bounded encrypted video with no app-owned persistent plaintext copy; play alongside wheel, cancel/rotate/background/recover, measure memory and writer contention. |
| Device controls | Per-OS capability results; denied permissions, system interruptions, manual Bluetooth/sound setup, Stop restoration and crash limitations. |
| Draw integrity | Property-based range/pool tests, uniqueness and prize bounds; double tap, retry and crash injection around every commit/reveal boundary. |
| Adaptive UX | Portrait/landscape/window resizing, large text, reduced motion, screen reader and phone fallback with recoverable state. |

Pure-domain tests should cover range overlap/overflow, count conversion, date eligibility across zones and DST, permanent lock and re-open semantics. Use deterministic injected RNGs for exhaustive small-pool tests; statistical checks are a diagnostic rather than proof of fairness. Production RNG remains secure. Integration tests should exercise unique constraints, rollback and recovery against the actual encrypted build, not solely an in-memory unencrypted substitute.

Use representative older/lower-powered Android tablets, a current Android large-screen device, and at least one physical iPad from the supported floor plus a current iPadOS device. Simulators cannot establish real media, biometric, thermal, key-protection or audio-route behaviour. Measure proposed performance targets with maximum ticket count and media load. Verify no unintended runtime network traffic and no backed-up app content on supported configurations.

CI should eventually run formatting, static analysis, domain tests, migration fixtures, dependency/licence checks and Android/iOS build checks. iOS signing/build/test infrastructure needs access to macOS/Xcode; the current Windows workspace alone is insufficient. Keep signing secrets and real guest data out of the requested public repository. [Flutter platform build requirements](https://docs.flutter.dev/platform-integration).

## 13. Distribution, operating cost and risks

There is no backend hosting or service subscription required by the architecture. Main costs are engineering, a Mac or hosted macOS build environment, physical test tablets, store accounts/signing, media licences and optional database support. Do not quote account/CI prices until a distribution path and region are chosen. Most maintenance effort will be plugin/OS upgrades, database compatibility and device-specific media behaviour.

Store distribution is a material feasibility risk because the intended context is fundraising raffles. Apple's rules address raffle rules and lottery licensing; Google Play restricts real-money gambling and related support functionality. Being offline or omitting ticket sales does not by itself establish exemption. Before choosing public store release, document target countries, whether tickets are paid and prizes have monetary value, the organiser model, and obtain policy/legal assessment for that specific deployment. Add an in-app rules/disclaimer capability if required. This is a distribution dependency, not a conclusion that the proposed app is legally prohibited. [Apple review guidelines §5.3](https://developer.apple.com/app-store/review/guidelines/), [Google Play developer policy](https://support.google.com/googleplay/android-developer/answer/18265346?hl=en).

Use developer testing or a suitable permitted private/managed distribution route for pilots; private distribution is not a blanket exemption from law or platform terms. The requested public **source repository** is separate from making a store app publicly available. Name availability and possible confusion with other software named Ruffle should be checked before branding and release.

| Risk | Impact | Mitigation / decision |
|---|---|---|
| Consumer device APIs cannot implement literal controls | High | Approve capability-aware contract; managed deployment only if operationally essential. |
| Encrypted DB video integration underperforms | High | Make two-platform streaming spike a gate; seek explicit storage amendment if necessary. |
| Crash causes missing/duplicate public result | High | Commit before reveal, idempotent requests, uniqueness constraints, recovery screen. |
| Offline key/device loss | High | Clear no-cloud/no-recovery contract; optional encrypted local export is a separate decision. |
| Store treatment of paid raffle organiser tool | High | Determine intended use/regions and distribution route early. |
| Ambiguous event lifecycle and participant permissions | High | Approve the concrete rules in sections 3 and 6 before detailed design. |
| Low-end tablet media/thermal load | Medium | Bounded imports, muted video, static fallback, profiling and proposed limits. |
| Dependency encryption defaults or native build changes | High | Pin SDK/plugins/cipher format, build reproducibly and test upgrades against encrypted fixtures. |
| Local audit misrepresented as independent certification | Medium | Explain limits; do not claim tamper-proof or regulator-certified operation. |
| Accumulated media exhausts storage | Medium | Quotas, preflight checks, shared-asset references and a separately approved retention/deletion policy. |

## 14. Decisions requested from the user

**Recommended approval:** accept Flutter with native adapters, encrypted Drift/SQLite3 Multiple Ciphers, database-contained imported media subject to the feasibility gates, secure integer draws and durable history, and the proposed adaptive UX direction.

Please approve or amend these behavioural changes explicitly:

- Replace guaranteed notification/Bluetooth/volume/rotation control and universal restoration with the supported-capability contract in section 5.
- Limit non-admin data entry to append-only guest registration before first Play; freeze event configuration/roster on first Play; preserve winners through Stop and Re-open.
- Use event-local dates, permit only an existing run to continue/resume past midnight, and clear guest/history/date/time when cloning.
- Accept the proposed input/media bounds, secure key-store/bundled-asset exceptions, no automatic backup, and v1 permanent-deletion deferral.

Before finalising the implementation plan, provide the intended tablet models/OS versions, team language preferences if any, paid/free ticket and prize model, intended countries/distribution route, and retention/recovery expectations. Research can recommend defaults for these, but cannot infer the actual event operating model. They do not require blocking delivery of this report.

After approval, Task-v1.2 will expand this into detailed schemas, service contracts, native adapter design, wireframes, acceptance criteria and an implementation plan for review. GitHub creation and task publishing follow the separate implementation-plan approval, using the exact project/repository/identifier conventions requested.
