# M5 media and presentation validation

This record covers WP16–WP20 (#16–#20) on Android. The current batch is local and Galaxy only. TalkBack, iOS validation and CI are excluded by the user's instruction. Bluetooth hardware is unavailable; use the tablet speaker and retain physical Bluetooth-disconnect acceptance as outstanding. M6's 30-minute frame/memory/thermal and full interruption matrix remain separate acceptance work.

## Implementation

- Administrator imports use the Android local document picker, bounded provider reads, normalized stills and native content inspection. All application staging, thumbnails and final imported bytes live in encrypted database tables. Before promotion, Android decodes the actual encrypted staged bytes through bounded callbacks; validating only the original provider metadata is insufficient. Cancellation, provider errors, changed authentication grants, quota/reserve failures and startup cleanup retain existing Ready assets. Hash dedup shares immutable Ready references.
- A persistent read-only Dart worker uses short autocommit reads and a cache limited to 8 MiB and 32 entries. Native video receives opaque handles and bounded byte ranges; seeks invalidate earlier generations. Controls include the active handle, so commands from an outgoing route cannot control its replacement. At most four reads may be outstanding. No native player receives a database secret or SQL access.
- Home, future-event and per-event background references support single, ordered and non-repeating random selection. Still/GIF dwell is 3–60 seconds; video advances on completion. Crop, corner, reduced motion, landscape, sound and preparation preferences are validated. First Play freezes inherited media and effective settings. Locked event settings display their snapshot and reject changes. Imported Ready media is retained when references are removed.
- The bundled still, code animation, two moving H.264 videos and short cue are original procedural material. [Asset licence and generation notes](../assets/media/LICENSE.md) document their CC0 dedication. The app uses no network playback source.
- The wheel has 24 decorative segments and never selects a ticket. Fresh committed results drive animation and sound; recovery/retry retains the saved winner without another cue. Reduced motion retains visible results. Controls remain reachable, with an additional pull handle and three-finger downward gesture. Pause, Stop and background paths release media and restore only supported changes still owned by the presentation. System volume and Do Not Disturb remain manual.

## Local evidence

The local Flutter/Android toolchain is documented in [the baseline](m1-toolchain-baseline.md). Run Flutter analysis, the complete Flutter suite, `flutter build apk --release`, and Android `:app:testDebugUnitTest`. Child-process tests require the local `RUFFLE_FLUTTER_COMMAND` override.

Current local checks on 14 December 2026 passed: Flutter analysis, formatting (139 files unchanged), all 184 Flutter tests and all 10 Android unit tests (zero failures/errors). The presentation regression runs with immersive capability both available and unavailable. The child-process crash fixtures copy the declared bundled assets into their temporary projects. The release-only unit-task shorthand was unavailable; use the repository's existing `:app:testDebugUnitTest` command.

The release APK including the Resume fix is 66,609,290 bytes (63.5 MiB), SHA-256 `b1c4d0e45654fdedbe93dbed1966ef561c1fc464c548f0772fa1bdf4dd7b12c3`. Its ZIP inventory and manifest exclude the profile fixture media/provider. A previous `--no-pub` release attempt following direct debug Gradle tests retained a generated integration-test plugin registration; the normal Flutter release command regenerated registration and built successfully. The existing Cupertino font and Android deprecated API warnings remain visible. This is a locally signed validation build, not a pilot signing identity.

Tests cover a streamed 100 MiB import without a full-file source buffer; dense chunk boundaries, hash dedup, low reserve/quota, cancellation/provider/authentication failure, Ready immutability and staging cleanup; ordering modes; frozen settings and references; window-control restoration; stale generations and outgoing-player ownership; held activation/retry and durable result recovery.

## Galaxy automated evidence

Use the isolated profile package `com.example.ruffle.m5test`. `RUFFLE_M5_ISOLATED=1` is mutually exclusive with earlier isolated-build flags. The synthetic content provider and fixtures are confined to the profile source set and guarded to this package. Test controls reject calls in the normal app. Always use `flutter drive --keep-app-running`, then explicitly remove only the isolated package. Never let test cleanup uninstall the main application.

The final combined Android profile run on 14 December 2026 passed these automated checks:

- Imported the original 1280×720 still (25,616 bytes), two genuinely moving 1280×720/30 fps/eight-second H.264 videos (413,715 and 1,241,180 bytes), and a small GIF. It rejected invalid bytes, oversized declarations, excessive GIF duration/dimensions, HEVC and a source whose staged MP4 header was corrupted after provider inspection. The library rendered at 200% text scale.
- Imported and decoded a 104,857,600-byte H.264 fixture from encrypted storage, sought to four seconds and read its encrypted tail. Cancellation of another maximum-size stream after 4 MiB retained all five Ready assets. This fixture streams an original bundled video followed by an ISO BMFF `free` box; it needs no 100 MiB plaintext app staging file or committed binary fixture.
- Committed 1,000 unique draws from a 100,000-ticket pool while native media and the wheel ran. Timings were p50 58.617 ms, p95 79.313 ms and maximum 362.264 ms. These include 999 directly timed draw-service calls and a final real Spin sample that includes UI processing, so the maximum is not a pure commit-latency measurement. The p95 meets the 250 ms draw target for this measured load.
- Process PSS samples around that load were 354,652 and 414,297 KiB. These are process samples, not a peak-memory, decoded-frame-budget or leak/thermal acceptance claim. The encoded reader cache is independently bounded in code.
- Seek and first-frame checks passed. Pause/Resume and an injected production native interruption callback preserved the pending winner. A native error callback produced the bundled-still fallback while all 1,000 durable winners remained unchanged. Playlist references and 200% text produced no Flutter exceptions. Owned window controls were restored at Stop.

The final run used a 60 Hz baseline. Battery at start was 85%, USB charging, 22.3°C. After the automated pass markers, the normal-touch screen reached `M5_OPERATOR_READY`, but no Spin activation was observed before the manual wait expired. The combined command exited 1 at the expected Acknowledge-result assertion; it is not a complete green integration run. There was no operator reply confirming touch or sound. The picker phase was not reached. These physical checks remain unverified, rather than a reported control failure or an audible-output pass.

Cleanup succeeded: only the isolated test application and the explicitly named synthetic Downloads fixture were removed, and both prior refresh preferences were restored (unset). The accessibility service setting remained unset. No accessibility settings or system sound volume were changed. Raw device details stay in ignored local logs.

### Attended normal-touch, speaker and picker rerun

The attended standalone profile rerun on 14 December 2026 used `integration_test/m5_operator_test.dart`, without repeating the load test. The operator confirmed that normal taps on Spin, Acknowledge result, Controls, Pause, Resume, Stop and Stop presentation all worked, and that the short cue was audible through the tablet speaker. A local screenshot independently showed Results with exactly one draw, ticket 101, Acknowledged and Complete.

The operator then used Settings → Media library → Choose local media, selected the explicitly named generated PNG from Downloads in Android's real document picker, returned to Ruffle and confirmed Import selected media. The operator confirmed success. A local screenshot independently showed “Media imported and ready” and one image entry at 1280 × 720. This verifies the attended picker/return/import flow; the isolated fixture uses synthetic administrator authentication and does not establish real device-credential prompt acceptance. The screenshot remains local because it also contains device UI outside the test application.

The observer logged committed and paused states but did not advance to its picker phase after the completed touch sequence. Its waits for brief Resume/Stop-related widgets could miss a human completing the sequence between observation frames. The picker check therefore continued manually through the production Settings route. After the successful manual observations, only the isolated Flutter runner was stopped to let the wrapper clean up; this command is not reported as a green automated integration run. The observer now waits for the stable Results screen after Pause, while retaining saved-ticket/stopped-session assertions. This observer adjustment passed local analysis/formatting but has not been rerun on-device.

Cleanup was verified again: the isolated application and the named synthetic Downloads fixture were absent, both refresh preferences were restored to unset, and TalkBack remained disabled. No system volume or accessibility setting was changed. Normal touch, tablet-speaker audibility and the attended picker import are now recorded as manually verified; the other acceptance boundaries below remain open.

### Resume regression and additional interruption checks

The adjusted observer subsequently completed both control and picker phases with an exit-zero integration result. A requested controls-only repeat also reached Results, but the operator reported a Resume failure. That exposed a gap in the observer: reaching saved Results did not prove the intervening Resume had succeeded. The observer now requires an observed Running state after Pause and before Stop. An optional controls-only automated mode checks the same completed-raffle sequence without another physical picker selection.

A separate native interruption test reproduced the failure: brightness, keep-awake and requested orientation retained their baselines, but legacy visibility flags changed from 1280 to 14086 after Pause. Resume correctly rejected the apparent ownership conflict. This was not a lost draw or a redraw. The Stop exit in the controls-only repeat was the wrapper's normal successful test cleanup, not an observed crash.

The Android adapter now reports legacy immersive control unavailable on Android 16+, where this API-36 Flutter target uses enforced edge-to-edge. It does not try to own visibility flags that the embedding also updates. Brightness, keep-awake and supported orientation remain owned controls. Older Android handling masks changes to the owned visibility bits so unrelated bar styling is retained. See [Flutter's system-UI mode contract](https://api.flutter.dev/flutter/services/SystemChrome/setEnabledSystemUIMode.html); this is an adapter capability limit, not a claim that native Android offers no other presentation APIs.

The fixed native run passed an explicit Pause/two-second wait/Resume with the pending winner unchanged, portrait and landscape rotation, and real Home/background/return with database closure/reopen, no automatic presentation resume and an unchanged pending draw. The isolated application had no DND policy grant and still entered Play; the test does not request that grant or change DND. Its split-screen checkpoint expired without multi-window entry and is not passed.

A separate continuation again passed Resume, both rotations and Home/background/return. It reached the real keyguard screen after sleep/wake; local policy inspection reported the keyguard showing and input restricted. No unlock/return was observed before the waiting run was stopped for cleanup. Screen-lock recovery and the following Back checkpoint were not passed, and that command is not a green integration run. The strengthened completed-raffle observer is analysed but still requires a post-fix device run. The earlier observer's exit-zero result must not be treated as proof of the newly added Running-state assertion.

Final cleanup was verified: the isolated package and synthetic Downloads fixture were absent, rotation returned to its original `free` mode, both refresh preferences returned to unset, and the accessibility-service setting remained unset. No user credential was collected or bypassed.

The interruption harness uses real host/device actions in response to `M5_HOST_*` log checkpoints. Record and restore the original rotation mode and refresh preferences, use only the isolated package, and retain `--keep-app-running` for explicit cleanup. `RUFFLE_M5_SPLIT=true` enables the attended multi-window phase; the default permits the independent lifecycle checks without waiting on that phase.

| Checkpoint | Host/device action |
| --- | --- |
| `ROTATE_0`, `ROTATE_1` | `adb shell wm user-rotation lock 0` / `lock 1` |
| `HOME` | `adb shell input keyevent 3`, then bring the existing isolated activity to the front |
| `LOCK` | `adb shell input keyevent 223`, then `224`; the operator unlocks normally |
| `SPLIT` | Operator opens Ruffle in split screen; native inspection must report multi-window |
| `FULLSCREEN` | Return the isolated activity to full-screen windowing mode |
| `BACK` | `adb shell input keyevent 4`; confirm the displayed Stop dialog |

The fixed release build and current local results above supersede the earlier APK hash. The 1,000-draw performance numbers belong to the earlier profile run and have not been remeasured with this window-capability fix.

## Codec observations

The moving fixtures still use the Galaxy's `c2.mtk.avc.decoder`. Logs contain BAD_INDEX/unsupported optional query messages and a requested compressed-sample input size of 12,954 bytes being raised to the component recommendation of 2,094,080 bytes. Playback, rendered frames, seeks, transitions and decoder shutdown passed despite these messages. The input-size value is distinct from the encrypted 256 KiB read bound and 8 MiB cache. See the [M4 investigation](m4-android-validation.md#codec-warning-investigation) for the Android reference-source explanation and its Samsung vendor-binary limitation.

The short cue also produces `mediaplayer went away with unhandled events` after completion/release. [AOSP MediaPlayer.EventHandler](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/media/java/android/media/MediaPlayer.java#3538) emits this when an event reaches a player whose native context has already been cleared. The observed ordering supports a late-event/release explanation; it is not proof of Samsung's internal implementation or audible output. Keep functional error callbacks and the visible-winner fallback; do not suppress logs or override decoder buffers to hide these messages.

## Remaining acceptance boundaries

Physical Bluetooth disconnect is untested because hardware is unavailable. Rotation and real Home/background/return now have passing M5 evidence; screen-lock recovery, Android Back confirmation, split-screen and the strengthened completed-raffle observer remain to be completed. The no-DND-grant path entered Play without requesting access or changing DND. The fixture does not validate a real device-credential prompt. Release storage/durability inspection and the 30-minute media/frame/thermal matrix remain WP22/M6 work. These short profile runs do not establish iOS parity or M6 pilot acceptance. Deferred TalkBack work must not be described as passed.

Raw logs, screenshots, SDK paths, synthetic databases and device identifiers remain ignored/local. Published evidence uses synthetic tickets only.
