> Historical research archive, published during M8 closeout on 16 December 2026. The original live-test comparison continuously scheduled Flutter frames; its CPU/PSS/frame figures are instrumented lab history, not production playback or a renderer ranking. The replacement normal-binding short comparison and actual 15-minute hybrid measurements are recorded in [#55 validation](../../docs/m8-galaxy-validation.md). Approved production art/rig, library integration and non-iOS closeout are recorded in [M8 closeout](../../docs/m8-closeout.md). All iOS work is indefinitely deferred by the owner; original future-tense proposals below are historical.

# Ruffle themed video and animation backgrounds

Date: 15 December 2026. Initial research proposal, followed by an isolated Android
feasibility comparison and the owner-selected hybrid content direction below.

## Owner-selected direction after feasibility

Adopt Flutter + Jetpack Compose Canvas for creating theme content: Flutter
provides shared rendering/UI and cross-platform fallbacks; Compose supplies
selected Android content/effects. Retain optional authored MP4 clips and native
offline playback. The winter comparison showed lower process CPU and PSS for
Flutter; choosing a hybrid does not imply a performance gain from combining
renderers. Select and validate renderers per scene/effect.

The owner will supply themes and creative directions for multiple packs and
controlled variations in the built-in library. Content production remains in
Backlog pending those briefs. Track it in
[RUFLE-M8](https://github.com/4digit314/Ruffle/milestone/8) and
[RUFFLE-ME-M8-01 / issue #43](https://github.com/4digit314/Ruffle/issues/43),
separately from M6. The issue records detailed tests, measurements and limits;
[the feasibility record](../../docs/winter-background-feasibility.md) records
the local evidence. The sections below preserve the initial proposal.

## Recommendation

Use a hybrid background system: Remotion produces finished video assets during content production; the app plays those assets offline; live drawing supplies variable effects and short celebrations. Keep Flutter as the shared UI, Android Media3 as the planned native video player, and iOS AVPlayer in scope. Evaluate Compose Canvas against Flutter CustomPainter for procedural effects on the Galaxy Tab S10+ before introducing another rendering framework.

“Background” here means scenery behind the visible app UI while Ruffle is in the foreground. Pause playback and simulation when the app is backgrounded or the screen locks; continuous playback outside the visible app is a separate requirement.

Background video is required by the user's latest instruction. The approved technical design already specifies two bundled background videos, a code animation, playlists, native playback and Flutter overlays. Theme authoring is an extension of that presentation work, rather than a reason to replace the application architecture.

## Options and their fit

| Approach | Suitable content | Main benefit | Tradeoff and Ruffle fit |
| --- | --- | --- | --- |
| Remotion rendered to MP4 | Scenic loops, title sequences, moving maps, layered illustrations, event-independent intros | React/TypeScript templates can generate consistent variants from parameters | Rendering happens on the development machine or build worker; final pixels cannot react to live app state. Recommended for authored clips. |
| Jetpack Compose Canvas | Snow, stars, lights, fireworks, paths, stylised skylines | Runtime control over colour, density, movement and response to events | Native Android UI drawing, not a turnkey video exporter. Flutter embedding and iOS rendering require additional work. Worth a bounded spike. |
| Flutter CustomPainter and optional shaders | The same procedural effects, water, fog, aurora | Shares the existing app renderer and cross-platform code | Visual complexity and sustained GPU cost still need profiling. Recommended initial live-rendering baseline. |
| Rive | Illustrated scenes with idle, anticipation and celebration states | Designer-authored animation can respond to app inputs | Adds a runtime and authoring workflow; validate rendering features and editor/asset terms. Useful if interactive illustration becomes central. |
| Lottie | Short vector titles, badges and modest celebrations | Existing Flutter asset playback and timeline control | Complex effects need compatibility checks; avoid assuming a full-screen particle scene will be cheap. Optional content format. |
| Blender or a motion-design editor, exported to video | Photorealistic scenery, 3D flyovers, cinematic lighting | Greater artistic control over complex scenes | More content-production work; the resulting MP4 uses the same app playback path. Remotion can assemble the resulting footage. |

These are roles that can coexist. A typical Christmas scene could combine an illustrated room rendered by Remotion, live snow drawn by Flutter or Compose, and live Flutter ticket text.

Sources: [Remotion parameterized videos](https://www.remotion.dev/docs/parameterized-rendering), [Remotion rendering CLI](https://www.remotion.dev/docs/cli/render), [Compose drawing](https://developer.android.com/develop/ui/compose/graphics/draw/overview), [Flutter CustomPainter](https://api.flutter.dev/flutter/rendering/CustomPainter-class.html), [Flutter shaders](https://docs.flutter.dev/ui/design/graphics/fragment-shaders), [Rive Flutter runtime](https://rive.app/docs/runtimes/flutter/flutter), [Lottie Flutter package](https://pub.dev/packages/lottie).

## Compose Canvas specifically

Compose Canvas is a good candidate for mathematically described 2D scenes: layered snowfall, an animated river, glowing windows, ribbons, or fireworks. Cache static geometry, textures and brushes; read changing animation state in the drawing phase where appropriate; avoid rebuilding the scene hierarchy for each particle. Use a monotonic elapsed-time simulation, bounded particle counts and a separate visual random seed. Keep winner selection entirely outside this code.

In this Flutter application, a possible integration is a Kotlin platform-view adapter that hosts a ComposeView. That is a proposed integration to prove, not an existing Ruffle capability. Verify lifecycle owners, composition disposal, Flutter overlays, clipping, resizing, pause/resume and accessibility before adopting it. Flutter documents performance and fidelity tradeoffs for platform views. An Android-only Compose renderer also needs a Flutter or iOS equivalent to preserve the approved iOS scope. Compose Multiplatform would be a separate architecture investigation.

Canvas draws frames to the screen; making it produce an MP4 requires a separate capture/encoding pipeline. Do not add that pipeline merely to ship bundled assets. Prefer Remotion or a dedicated animation tool when the desired deliverable is a video file.

Sources: [Compose graphics modifiers](https://developer.android.com/develop/ui/compose/graphics/draw/modifiers), [ComposeView integration](https://developer.android.com/develop/ui/compose/migrate/interoperability-apis/compose-in-views), [Flutter Android platform views](https://docs.flutter.dev/platform-integration/android/platform-views).

## Remotion specifically

Build reusable compositions with parameters such as theme, palette, illustration set, city, weather, seed, duration and aspect ratio. The content pipeline renders these to files before application packaging. Bundle fonts and all source artwork locally in the authoring project for reproducible output; do not rely on changing external URLs. Render only when content changes, then package validated outputs, rather than rendering videos on every Flutter build.

Suggested deliverables per theme are an ambient loop, a short intro, a short celebration and a poster still. Generate landscape and portrait variants when a scene cannot crop well. Keep event names, winner numbers, counters and controls in Flutter so they remain editable, sharp and accessible without rendering new footage.

Use opaque H.264 MP4 backgrounds initially. Transparent effects belong in the live renderer; transparent video would introduce another codec/compositing compatibility problem. Start with 1080p-class, 30 fps assets and test rather than assuming the tablet needs native-resolution 120 fps video. Silent ambient clips avoid audio seams; any intro sound follows Ruffle's sound setting.

Remotion Player is intended for React apps. Embedding it through a WebView is possible as an additional integration project, but offers little benefit for predetermined offline backgrounds compared with playing a finished MP4. On-tablet video generation is also unnecessary for this requirement.

Remotion has a Free License for eligible individuals and companies of up to three people, with Company License terms for other users. Confirm eligibility and the manual-versus-automated production model before adopting the pipeline. Do not assume the authoring tool is unconditionally free. [Current licensing](https://www.remotion.dev/pricing). Parameterization and render configuration: [props](https://www.remotion.dev/docs/parameterized-rendering), [CLI](https://www.remotion.dev/docs/cli/render).

## Short sequences and long-running backgrounds

| Need | Suggested duration | Construction |
| --- | --- | --- |
| Startup or event intro | 3–8 seconds | Remotion title or live vector reveal; skippable and never delays recovery |
| Draw anticipation | 2–5 seconds | Live paths, particles or lighting; presentation follows the durable draw result |
| Winner celebration | 2–4 seconds | Local vector/particle burst with live winner text |
| Ambient video | 15–45 seconds | Seamless MP4 repeated throughout an event |
| Long ambient session | 30 minutes to several hours | Repeat short clips, vary procedural layers and optionally rotate among compatible clips |
| Deliberate narrative film | Several minutes | Offline authored sequence; distributing/importing a single long file needs an explicit limit decision |

An hour-long session does not need an hour-long file. As an illustrative calculation, 30 seconds at 6 Mbit/s uses about 22.5 MB of video payload; one hour uses about 2.7 GB. This excludes audio/container overhead and is not a measured Ruffle bitrate or quality result.

For authored loops, align position, appearance and preferably velocity across the wrap point. Avoid exporting a duplicate endpoint that introduces a pause. Use periodic particle motion, looping light cycles, static cameras or carefully constructed transitions. For procedural layers, combine several periods and seeded variation to make repetition less apparent.

Media3 supports repeat-one and repeat-all. That does not prove a visually seamless loop on Ruffle's player and surface. Inspect repeated boundaries for black frames, timing jumps and decoder stalls. Crossfading two videos may hide some seams but adds concurrent decoding and memory cost; start with one well-authored loop. [Media3 playlists and repeat modes](https://developer.android.com/media/media3/exoplayer/playlists).

The approved 60-second/1080p/100 MiB import cap limits a video asset, not event runtime. Keep existing limits for the first implementation. Long imported files require a design amendment; bundled content also needs an explicit package-size budget rather than an assumed exemption from practical constraints.

## Theme concepts

| Theme | Long-running scene | Short sequence | Suggested production |
| --- | --- | --- | --- |
| Christmas | A warm illustrated room or snowy village; tree lights, chimney smoke and falling snow | An ornament opens, ribbons sweep out, then a star burst frames the winner | Remotion layered art for scenery; live lights/snow/confetti |
| Winter | Alpine lake, frosted forest or aurora with slow atmospheric movement | Frost traces an edge, then clears around the result | Licensed image/illustration plus parallax; live snow or shader aurora |
| London, Westminster | Original or licensed Thames view with restrained reflections, clouds and window lights | A line traces the skyline and reveals the event title | Photo/illustration layers in Remotion; live water shimmer if worthwhile |
| Paris, Eiffel Tower | Illustrated evening skyline, moving clouds and subtle light variation | A camera-style move through layered city silhouettes | Remotion 2.5D parallax or rendered 3D footage |
| Other specific city | City-specific architecture, vegetation, weather and colour palette | Landmark silhouette or animated route/title | Reusable city template with bespoke, verified local artwork |
| Retro supernatural TV atmosphere | Abstract floating particles, dark gradients and a restrained red palette | Original dimensional typography moving through fog | Remotion titles and live atmospheric effects |
| Fantasy map TV atmosphere | Original miniature map, moving shadows and mechanical details | Camera travels across the map to an original event crest | Blender for complex 3D, Remotion for assembly/titles |

For a particular TV series, choose either licensed original material or an original scene using broad genre ideas. Keep records of redistribution rights for footage, artwork, music and fonts. A commissioned recreation is still something to review for rights; the examples above are original concepts, not permission to reproduce a show's sequence.

## Integration proposal

Keep a small versioned theme catalogue describing asset keys, poster, palette, crop/safe areas, intro/loop/celebration roles, optional live-effect parameters and licence provenance. This is a proposed content contract, not an approved database migration. The runtime selects bundled assets and known effect presets; it does not execute arbitrary downloaded theme code.

Layer the scene as follows:

1. Poster still while preparing, followed by the ambient video or illustration.
2. Optional live atmospheric effect.
3. Contrast treatment around important text.
4. Existing Flutter raffle UI and controls.
5. Brief celebration effect that leaves the winner legible.

Use existing presentation lifecycle control: Pause freezes media and effects; app backgrounding suspends them; resume may restart an ambient clip without changing the committed winner. Hold playlist transitions during winner reveal. Default background audio to muted. Offer reduced-motion/static presentation and fall back to a bundled still after decoder failure. Video failure must never issue another draw or hide a recoverable winner.

Bundled licensed content can use the simpler asset playback path. Imported user media must continue through the planned encrypted database chunks and native range-reading adapters, with no persistent plaintext cache. Flutter's standard video asset support is not evidence that encrypted custom sources already work. [Flutter video playback](https://docs.flutter.dev/cookbook/plugins/play-video).

## Proposed feasibility work

Create one synthetic winter scene in three forms: a Remotion MP4 loop, a Flutter procedural scene, and a Compose Canvas scene hosted in Flutter. Overlay the same raffle-like controls and celebration. Compare them on the Tab S10+ in a consistent 60 Hz display mode, including the encrypted video path when that feasibility work is available.

Measure frame pacing, dropped video frames, memory trend, startup delay, loop boundaries, temperature and battery use over at least 30 minutes. Exercise rotation/window resize, repeated pause/resume, screen lock, app backgrounding, mute, decoder failure and reduced motion. A 30 fps video can coexist with a 60 Hz UI; do not use the video rate as the UI frame target. Compare sustained performance, not a short attractive demo. Make no power-efficiency ranking until measurements exist.

Then produce one Christmas pack and one city pack to test how much of the tooling is reusable. Retain iOS build and physical-device validation as an outstanding track; Android results do not establish iOS parity.

This aligns with RUFFLE-ME-M5-02 (native player), RUFFLE-ME-M5-03 (backgrounds/assets/settings), and RUFFLE-UX-M5-04 (presentation), plus the existing M1 media feasibility work. The user's requirement makes working background video an acceptance necessity; any priority or estimate changes should be captured in a subsequent plan/work-item update. This research does not silently edit those approved records.

## Repository references and evidence limits

- [Approved technical design](Ruffle-Technical-Design-v1.2.md), especially sections 3, 7, 9 and 10.
- [Implementation plan](Ruffle-Implementation-Plan-v1.2.md), including media feasibility and performance validation.
- [Milestone plan](../Planning/Ruffle-Milestone-Project-Plan-v1.0.md), RUFLE-M5 and iOS validation.
- [Local toolchain baseline](../../docs/m1-toolchain-baseline.md).

The initial proposal combined repository requirements with official framework
documentation reviewed on 15 December 2026. Subsequent isolated Android
prototypes and corrected short/30-minute device comparisons are recorded in the
linked feasibility record and issue #43. Production app integration and physical
iOS validation remain outstanding; local research/lab changes are uncommitted.
