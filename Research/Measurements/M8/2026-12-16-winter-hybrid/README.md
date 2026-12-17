# Corrected M8 winter hybrid — 16 December 2026

This is one completed 30-minute **hybrid** ambient trial, separate from M6. It is not a new comparison of all three original lab renderers. Functional/probe execution and restoration checks passed; **the sustained memory budget is not accepted**, because the PSS trace trends upward.

![Process and reported thermal measurements](measurement.png)

## Device and workload

- Galaxy Tab S10+ SM-X826B; Android 16/API 36; build BP4A.251205.006; One UI property 80500; security patch 2026-09-05.
- USB-powered before and after the run. Room temperature was not measured; preceding device-test activity means this is not a cold-start comparison. Battery charge changes under USB are not an energy measurement.
- Local, uncommitted `codex/m8-winter-theme`, based on completed M5 `3b0bddf`. Isolated profile application `com.example.ruffle.m8test`; main/M6 application data was not used.
- Production Flutter scenery and provisional tuxedo host, Android Compose Canvas snow only, 120 deterministic bounded particles. Native motion targets 30 steps/s, display fixed to 60 Hz. Scene fills the viewport behind transparent bottom-aligned raffle controls; text shadows preserve legibility.
- Normal `WidgetsFlutterBinding`, real timers, no tester pumps. One synthetic draw/acknowledgement before mounting the production presentation screen, then native readiness and five-second settling. No repeated draws or rotation during the interval. Temporary encrypted synthetic database was removed at teardown.

## Results

| Metric | Observed result |
| --- | --- |
| Active elapsed time | 1800.401 s; native snapshot interval 1800.336 s |
| Whole-run process CPU, one core = 100% | 70.02% |
| Final 590.105 s CPU | 69.51% |
| Process PSS start / median / end | 355.02 / 371.56 / 389.94 MiB |
| Sampled PSS min / max | 345.52 / 389.94 MiB |
| First / last five-minute PSS median | 358.97 / 379.58 MiB |
| Final-window PSS start / median / end | 386.01 / 379.54 / 389.94 MiB |
| Native draws / mean draw frequency | 53,809 / 29.888 Hz |
| Flutter frames / frames over 16.667 ms | 53,854 / 163 |
| Flutter final-window build / raster p95 | 0.631 / 4.069 ms, final 4,096 timings only |
| Process samples / observed display mode | 182 / all 60 Hz |
| Sampled Android thermal status | 0 (normal) throughout |
| Direct thermal samples / failed polls | 172 / one timeout |
| Thermal coverage / largest sample gap | 0.069–1791.434 s / 28.371 s |

| Reported sensor | First | Sampled maximum | Last active |
| --- | ---: | ---: | ---: |
| AP | 29.0 °C | 29.2 °C | 28.0 °C |
| BAT | 24.4 °C | 24.4 °C | 24.1 °C |
| SKIN | 27.9 °C | 28.6 °C | 28.0 °C |

CPU is elapsed process CPU time divided by elapsed wall time, on a one-core basis; it is not 70% of the entire tablet's CPU capacity. PSS is process proportional memory, not Dart heap alone. Native draw counts advance at each process sample; this does not prove every compositor deadline was met. Flutter timings exclude native compositor deadlines and cannot establish overall jank-free playback. The CPU trace contains a transient dip near ten minutes; no cause is assigned without system tracing. Thermal figures are sampled maxima, not guaranteed absolute peaks across the timeout/gaps.

## Acceptance and follow-up

The probe completed, its report was retrieved, synthetic state was cleaned and exact rotation/minimum/peak refresh preferences were restored. The exporter verified one active 120-particle native view at every process sample, advancing draw counters and the transparent bottom panel. The separate final functional smoke is recorded in [the validation record](../../../../docs/m8-winter-start.md); its forced-rendering timings are not ambient resource measurements.

Memory shows sawtooth drops with an upward baseline: first/last five-minute medians differ by **20.62 MiB** and start/end by **34.92 MiB**. A plateau or leak-free budget has not been demonstrated. Investigate retained allocations versus cache growth and instrumentation, then repeat sustained validation before accepting memory. Track this under [#55](https://github.com/4digit314/Ruffle/issues/55); do not close winter/library acceptance from this trial.

The earlier #43 three-renderer lab and the first interrupted hybrid attempt used a live-test binding that continually schedules Flutter frames. Their CPU/PSS/frame figures are historical forced-rendering evidence, not normal production results or a renderer ranking. The interrupted ~670-second attempt is excluded. Normal-binding identical-scene three-renderer revalidation remains open on #55. The hybrid choice is for content flexibility; this trial establishes no comparative performance advantage.

Finished host rigs/actions, intro/celebration outputs, full library packaging, broader native-host/video/authentication/windowing checks and physical iPad parity remain open. No M6 acceptance claim follows from this work.

## Reproduction and artifacts

With the established local SDK/JDK/cache paths, run `python tool/run_m8_winter.py --mode probe --seconds 1800` and supply `--flutter-sdk`, `--android-sdk`, `--java-home`, `--gradle-cache`. The runner requires the first acceptance model and uses the isolated application. Use `--allow-foreground-handoff` only when the tablet is reserved for the test. Functional checks use `--mode smoke --seconds 15`, as a separate phase.

Export with `python tool/report_m8_winter.py build/m8-runs/20261216-012548 --output Research/Measurements/M8/2026-12-16-winter-hybrid`.

- [Process samples](process.csv), [reported temperature samples](temperature.csv).
- [Aggregate results](summary.json), [export checks](checks.json), [SVG plot](measurement.svg).
- Measured profile APK: **57,300,327 bytes**, SHA-256 `b85c203a1465116abfc849d9e7106f5194efea1fd080f5db2405a95e46d2dcec`. A local archived copy was verified against this hash before the subsequent smoke build. This is a profile/test artifact, not release sizing or a baseline APK delta.
- Raw logs, device screenshots and measured APK remain under ignored `build/m8-runs/20261216-012548/`. Public-safe exports contain no serial, event database, guest records, credentials or private source photos.
