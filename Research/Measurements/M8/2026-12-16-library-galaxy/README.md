# Integrated M8 library — Galaxy sustained measurement

16 December 2026, Europe/London. RUFFLE-QA-M8-13 / #55, RUFLE-M8, **separate from M6**. Base merged library PR #71, `a0bc1108343ca13c80cc23ffd16a772e1fcbfe8b`. [Validation scope/method](../../../../docs/m8-galaxy-validation.md). Physical iPad #56 remains a separate open gate.

## Owner-shortened duration

The owner explicitly instructed “Cut the test time from 30 min to 15 min”. This is a **completed 900.766-second** normal-binding hybrid interval after **120 seconds of separately recorded warm-up**. The first longer attempt was stopped as incomplete and original display preferences restored before restart; it is not acceptance evidence. Historical 30-minute trials remain unchanged. This result is not described as a 30-minute pass.

Memory screens were fixed before this run and remain **<=5 MiB first/last five-minute median PSS increase** and **<=0.2 MiB/min final ten-minute least-squares slope**. Both pass. They are regression screens, not proof of leak absence or universal memory budgets.

## Observed results

| Measure | Result |
| --- | ---: |
| Active interval | 900.766 s |
| Process CPU, one core =100% | 76.07% |
| PSS start / median / end | 383.50 / 400.48 / 400.07 MiB |
| Sampled PSS min / max | 383.50 / 414.59 MiB |
| First / last five-minute median PSS | 401.04 / 400.07 MiB |
| Median change | -0.977 MiB |
| Final ten-minute PSS slope | -0.03665 MiB/min |
| Memory regression screen | PASS at owner-approved 15-minute duration |
| Native draw cadence | 29.882 Hz |
| Flutter build / raster p95 | 1.073 / 3.999 ms |
| Process/refresh snapshots | 92; all 60 Hz |
| Thermal status | 0 at every process sample |
| Direct HAL polls / errors | 89 / 0 |
| HAL coverage | 0.076–893.332 s |
| Largest direct thermal sample gap | 11.315 s |
| Peak AP / BAT / SKIN | 27.8 / 23.4 / 27.5 °C |

PSS start-to-end rises despite the passing median/trend screens. Graphics PSS steps from 185.25 to 203.83 MiB early in the measured interval and is flat over the final ten minutes. Native-heap PSS final-ten-minute slope is +0.234 MiB/min while Java heap cycles; total PSS slope is negative. All categories and the full warm-up/process trace are retained rather than reducing this to a claim that memory always falls or that all allocations are bounded. No forced GC or heap snapshot was used.

One continuously active Compose snow view, 120 particles and the approved articulated skin-01 host run behind the real transparent bottom raffle controls after one synthetic committed draw/acknowledgement. The host cache remains the same 21 textures, zero source pictures, 3,053,304 decoded bytes. Shared scene contract/clock/rig/artwork are unchanged. Standard AndroidView composition is used; HCPP check false and no opt-in. The normal `WidgetsFlutterBinding` and real timers are verified in the report. Functional test-driver measurements are excluded.

The supported launcher option disables Dart CPU sampling, independently verified through read-only VM flags. Profile instrumentation, VM service, Android process counters and bounded 4096-frame timing tail remain active. Flutter p95 excludes native compositor deadlines; whole-run counters are retained. The final installed isolated APK matches the archived measurement APK: **69,814,318 bytes**, SHA-256 `11c7be1e212a769cfe8d327062ca2d65858aa3be7ae515906a661b9bed1da067`. Verification was repeated after the interval and before replacement. Profile size is not the universal release APK size/budget.

## Environment and restoration

Galaxy Tab S10+ SM-X826B, Android 16/API 36, firmware `BP4A.251205.006.X826BXXSBDZI2`, security patch 2026-09-05. USB powered, battery level 96% before the run; no controlled room-temperature/cold-start comparison. Direct AP/BAT/SKIN observations do not establish energy savings or battery performance. Full available HAL sensor coverage is in `thermal-all-sensors.csv`; chart labels report AP/BAT/SKIN. Original rotation, minimum refresh and peak refresh settings were restored and verified. Only the isolated M8 app was stopped/replaced; no production/M6 package data was touched.

`summary.json`, `checks.json`, process/category/thermal CSVs, plots, source/installed-APK identities, VM-profiler receipt and environment/restoration records are sanitized aggregate evidence. Raw logs, VM endpoints, APK binaries, device identifiers, source portraits, encrypted synthetic databases and imported fixture bytes stay out of public evidence. Separate functional/normal-binding three-renderer results and acceptance limits are recorded in the validation document. The unattended fresh-install offline functional pass completed successfully; real admin authentication/lock passed in the separately identified attended segment. The owner resumed the deferred paired Samsung split-screen gate and the focused run passed; `paired-split.json` records visible non-overlapping tasks, opposite stages/shared root, native drawing and real draw/reveal/acknowledgement. Galaxy #55 validation is complete; physical iPad #56 and physical TalkBack remain separate.

![CPU, PSS and direct thermal observations](measurement.png)

![PSS categories](memory-categories.png)

## Separate functional evidence

`functional.json` contains the passing fresh-install offline library checks, exact APK identity and observed floating-window resize/draw/acknowledgement result. Live-driver CPU/PSS/frame metrics are excluded from this public functional receipt. `functional-restoration.json` confirms exact radio/display restoration, isolated-app removal and unchanged other raffle package inventory. `attended-auth-lock.json` identifies the completed real credential and physical lock/unlock segment; its enclosing orientation attempt was incomplete. `paired-split-pending.json` retains the historical deferred stage and cleanup, now superseded by `paired-split.json` and `paired-split-source.json`. The focused paired split driver completed successfully; exact settings restoration and isolated-app removal passed. One excluded setup attempt encountered a Samsung System UI window-organizer crash; recovery, owner unlock and the standard split-screen flow then passed. Details and limits are in the validation record.

`normal-renderers.json`, `normal-renderers-source.json` and `normal-renderers-receipt.json` record the original #43 scene's short normal-binding Flutter/Compose/video regression check. Eight-second warm-up plus at least 25 measured seconds per mode, in that order, passed active playback/drawing and pause; native video reported a completed loop. Shared process caches, short duration and unverified sampling-profiler state prevent treating these figures as a controlled renderer ranking or production hybrid measurements.

The paired task guard was replayed against the exact captured native task dump. It uses outer task bounds and rejects floating/fullscreen layouts, overlap, different split roots, identical stages and a missing Settings partner. Ruffle occupied [0,0–1392,1656], Settings [1408,0–2800,1656], with Ruffle's logical viewport 696×828. System UI screenshots and raw dumps remain local; no other-app content is published.
