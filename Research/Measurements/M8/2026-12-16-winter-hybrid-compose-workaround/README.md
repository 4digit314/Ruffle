# Completed M8 hybrid memory retest

**Later delivery acceptance, 16 December 2026:** the owner approved the implemented host likeness/style and winter artwork and instructed final delivery and closure of #44/#45. See [acceptance](../../../../docs/m8-delivery-acceptance.md). The report below preserves its original measurement/publication state; references to pending artwork or uncommitted source describe that earlier state.

## M8 memory investigation and completed 30-minute hybrid retest — 16 December 2026

RUFLE-M8, separate from M6. Isolated profile package, synthetic encrypted raffle state, Galaxy Tab S10+ SM-X826B (Android 16/API 36), normal `WidgetsFlutterBinding` and real timers. No M6 installation, data or worktree was modified.

### Changes and diagnosis

- Bounded typed frame-timing ring (64 KiB), packed native snow array, and one-time rasterization of 21 tightly bounded host parts. Pictures are disposed after conversion; selected-skin textures are freed on replacement/disposal. No per-frame snapshots, retained frame history or forced GC.
- Rejected legacy direct composition for high PSS and experimental HCPP for continuing graphics growth with the moving host. HCPP partial: 410.302 s, total PSS 359.45→571.86 MiB, graphics 170.56→355.27 MiB; not a completed trial. Production uses standard AndroidView composition; Flutter scenery/host/UI and Compose Canvas effects remain the agreed hybrid.
- Standard-composition/default-profiler partial: 790.656 s, graphics 185.15→185.16 MiB, total PSS 370.76→394.05 MiB. Read-only VM aggregates identified 19,681,280 allocated profiler bytes and a bounded 3,690,496-byte timeline ring. This supports an instrumentation-residency contribution rather than establishing that all PSS growth was leaked Dart objects.
- The first completed standard-composition/profiler-disabled control failed both memory limits: 1800.264 s, first/last five-minute median change +6.456 MiB, final ten-minute slope +0.212 MiB/min. Its full trace is retained separately; thresholds were not relaxed. Graphics/private-other were flat, while Java heap cycling and native heap commitment remained. A near-end read-only VM pair showed main heap 22.61→12.29 MiB without forced GC.
- The next correction caches fixed image paints/encoded byte-data buffers/source rectangles, shadow paint and head keys instead of constructing them on each frame. This reduces repeated drawing-object allocation without changing the original artwork or texture budget. Source inspection does not establish a retained native Paint leak.
- The cached-drawing-only trial was stopped as a diagnostic partial at 390.320 s after finding the matching [upstream Compose NaN frame-rate-request defect](https://android.googlesource.com/platform/frameworks/support/+/59e21467962fe232cad57ca257cd1715b86ba9b4). Final candidate also disables the optional `ComposeUiFlags.isAdaptiveRefreshRateEnabled` heuristic before creating Compose content. This experimental flag is process-wide within Ruffle, currently used only for snow; revisit on library upgrades/other Compose UI. No library/SDK upgrade or global logging change. Only `WinterEffects.kt` differs from the stopped cached-drawing candidate. Final whole-launch matching NaN-request log count: **0**, versus 114,900 in the completed failed control. This verifies bypass of the noisy path, not its individual byte/CPU contribution.
- Final run used supported `--no-enable-dart-profiling`; VM verification found `profiler=false` and zero profiler-buffer allocation. This is still an instrumented profile build with VM service/frame timing, not a production release performance guarantee. Source hashes distinguish the cached-drawing candidate from the failed control.
- A failed `--dart-flags=--no-profiler` launch was rejected before playback. Stale pre-launch events from an earlier interrupted isolated probe were excluded; runner now stops the isolated package before launching and ignores measurement events preceding `start`. Rejected/failed attempts remain separately recorded and are not passing 30-minute results.

### Completed measured interval

120-second warm-up recorded separately and excluded. Actual transparent bottom raffle controls, articulated host skin 01 and 120 continuously active native snow particles. Display 60 Hz; effect/host update target 30 steps/s.

| Metric | Result |
|---|---:|
| Active duration | 1800.489 s |
| Process CPU average, one core =100% | 75.81% |
| Final-window CPU | 75.42% |
| PSS start / median / end | 376.40 / 380.15 / 376.03 MiB |
| Sampled PSS min / max | 366.31 / 392.05 MiB |
| First / last five-minute median PSS | 378.55 / 382.53 MiB |
| Five-minute median change | +3.97 MiB |
| Final ten-minute PSS slope | +0.154 MiB/min |
| Memory regression screen | **PASS** |
| Peak AP / BAT / SKIN | 26.8 / 22.8 / 26.8 °C |
| Last active AP / BAT / SKIN | 26.4 / 22.8 / 26.8 °C |
| Process/refresh snapshots | 182; all 60 Hz |
| Thermal statuses | [0] |
| Direct thermal samples / errors | 179 / 0 |
| Direct thermal coverage | 0.079–1799.516 s |
| Largest thermal sample gap | 12.274 s |
| Mean native draw cadence | 29.880 Hz |
| Flutter build / raster p95 | 1.032 / 3.996 ms |

Memory screen was fixed **before** sustained trials: ≤5 MiB first-to-last five-minute median increase and ≤0.2 MiB/min final ten-minute slope. This screen is not proof of leak absence or an approved universal memory budget. Whole traces and warm-up values are retained. The original static-host baseline and moving-host candidate are different workloads; no renderer ranking or comparative speed-up is claimed.

Android PSS categories:

| Category | Start MiB | End MiB | Late slope MiB/min |
|---|---:|---:|---:|
| graphics | 184.98 | 185.18 | +0.000 |
| native-heap | 59.78 | 65.83 | -0.018 |
| java-heap | 24.27 | 18.85 | +0.172 |
| private-other | 44.59 | 43.19 | +0.000 |
| code | 48.28 | 48.28 | +0.000 |
| stack | 1.29 | 1.32 | +0.001 |
| system | 13.20 | 13.37 | +0.000 |

Host cache checks before/after: `{"images":21,"pictures":0,"decodedBytes":3053304,"sameCacheAtEnd":true}`. The SDK runtime HCPP check returned `False`; CLI opt-in and production manifest opt-in were both absent.

CPU is elapsed process CPU / wall time, not whole-tablet use. Thermal readings are direct AP/BAT/SKIN observations under USB power, without controlled room temperature/cold-start matching. No energy/battery conclusion. Flutter p95 covers the last bounded timing tail and excludes native compositor deadlines; whole-run counters are retained.

Only the isolated synthetic test app state was cleared between the stopped diagnostic and this candidate. This is not a matched cold-start A/B comparison. Separate warm-up snapshots are exported; their span includes the explicit 120-second wait plus intervening presentation checks/capture delay. The measured interval excludes that span.

### Verification and source identity

- Flutter analysis: no issues. Ten focused winter/rig/clock/telemetry/presentation tests and twelve snapshot/media regressions passed. Covers eight-hour phase wrap, pending texture disposal, owned cache limits, frozen event keys/existing home assignment, acknowledgement and keyboard repeat, 200% text scale in portrait/split-sized windows. Locked Android JUnit: 10 tests, zero failures/errors.
- Separate final standard-composition functional tablet smoke: 15.500 s; all three presets, pause/resume, background return, reduced motion, native-control failure fallback, portrait/landscape coverage, transparent bottom panel and committed result/reveal/acknowledgement passed. Fully-live smoke CPU/memory is excluded from ambient results. Exact rotation/minimum/peak refresh restoration passed on both runs.
- Measured profile APK: 57,300,327 bytes; SHA-256 `fec14f8eac601c550eda6a252ff9023820bf392edee40477c143eda3f9dcc553`. Installed base-APK hash independently matched after measurement and before the functional APK replaced it. Base completed M5 `3b0bddfb87240f67f88ebb26d01a2e3a09ff5203`, branch `codex/m8-winter-theme`; local uncommitted M8 source with per-file hashes retained. Source identity is not a merged/shipped claim.
- Functional APK: 65,101,133 bytes; SHA-256 `1e59361c5702d8c0dd8097211004dbb736a07723107b77bad6dc2647ef572e12`.
- Universal release build passed without lock updates; 67,814,090 bytes versus accepted M5 66,609,290 (+1,204,800 bytes, 1.149 MiB, 1.81%). SHA-256 `16f98d5178dc69061d7457b53da38bf66d4678b4c5eccebe1ec711c97f5172f4`. Same Flutter engine binaries for ARMv7/ARM64/x86_64. This is whole-batch cost, not per-preset cost. APK Analyzer plus release R8 mapping: production ID, non-debuggable, no HCPP opt-in and no defined/renamed M8 test-control/integration-test classes. No source portraits/review artwork bundled. Release built/inspected only, not installed over M6. Build emitted a CupertinoIcons font-family warning; no lock/dependency change was introduced to address that separate warning.
- After verified display restoration, only `com.example.ruffle.m8test` was uninstalled, removing its synthetic app state. Other Ruffle package inventory was unchanged; no M6 app-data commands were issued. Sanitized functional, validation, installed-APK and cleanup receipts accompany the report.

Sanitized local evidence: `Research/Measurements/M8/2026-12-16-winter-hybrid-compose-workaround/` (summary, category/process/thermal CSV, charts, checks, source hashes and VM aggregates), plus `2026-12-16-memory-investigation/` (rejected diagnostics/package comparison) and `2026-12-16-winter-hybrid-memory-fix/` (completed failed profiler-disabled control, explicitly marked failed). Original baseline evidence remains unchanged. Raw logs/device identifiers/auth endpoints/real event data/photos are not published.

Owner review of implemented 01/02/04 host artwork remains required by #45; 03 remains static backup. #44/#45 are not accepted solely by this technical evidence. Physical iPad #56 and full packaged-library/native compatibility/normal-binding three-renderer #54/#55 remain separate gates. No M6 acceptance is implied.


![Measured CPU, PSS and temperatures](measurement.png)

![PSS categories](memory-categories.png)
