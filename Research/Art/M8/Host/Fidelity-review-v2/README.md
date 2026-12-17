# Host fidelity review v2 — issue #45

17 December 2026. **Review candidate, not owner-accepted or production-integrated.**

Open [interactive review](review.html), then choose Option 01, 02 or 04 and Play.
The page is offline and has no access to the app database. It includes a direct
reference-card comparison, face enlargement, portrait frame and video/GIF links.

| Direction | Animation | Still | Face | Portrait |
| --- | --- | --- | --- | --- |
| 01 ink/watercolour | [MP4](option-01.mp4), [GIF](option-01.gif) | [Scene](option-01.png) | [Detail](face-01.png) | [Frame](01-800x1280.png) |
| 02 pen/ink | [MP4](option-02.mp4), [GIF](option-02.gif) | [Scene](option-02.png) | [Detail](face-02.png) | [Frame](02-800x1280.png) |
| 04 pencil/wash | [MP4](option-04.mp4), [GIF](option-04.gif) | [Scene](option-04.png) | [Detail](face-04.png) | [Frame](04-800x1280.png) |

## Artwork and motion

Built-in image_gen produced three transparent, reference-derived atlases, retaining
original approved concept files untouched. They preserve detailed facial features,
grey hair/glasses, formalwear and the three illustration directions. These are new
interpretations requiring owner visual review, not pixel-exact extracted originals.
[Prompt set](prompts.md), [source/output hashes](provenance.json).

The review uses actual separated upper-arm/forearm artwork with overlapping joints;
Flutter Canvas articulates shoulder and elbow while feet, face and torso stay
stable. Four-second greeting loop at 12 exported frames/second. No whole-body
sliding or morphing is used. Atlas source regions and pivots are in
[the isolated renderer](../../../../../tool/host_fidelity_review.dart).
This sample does not yet include a completed walk, gift action or turnaround rig.

## Readability, perspective and size

The host is approximately **60% of viewport height**, with a face about 8–10%
of viewport height. At the Galaxy's 1752-pixel landscape height that corresponds
to roughly 1050-pixel full figure and 140–175-pixel face before platform insets.
These are layout projections, not a new on-device observation. The scene uses a
fixed foreground foot line and illustrated midground doorway/distant facades.
A low camera/shared horizon near y500 in the 1600x1000 stage gives coherent
foreground scale: host about 600px high with feet y850, door about 235px high
with feet y620. The approximate 1.8m host/2.1m door ratio is compatible with their
different distances from the camera; neither is resized independently in motion.

Portrait is **reframed around the host**, not letterboxed into a small wide image.
The full figure and greeting hand remain visible, with reserved control space
below the shoes. Portrait crops distant architecture; landscape exposes the
full staging context. The background plate is a new review illustration, not
a replacement for all approved theme architecture. Each production pack still
needs its own host/building/vehicle depth and readability review.

## Checks and boundaries

- Flutter analysis of the two new review files: clean.
- Deterministic exporter passes: three 48-frame sequences, 1600x1000 landscape,
  800x1280 portrait and 700x500 resized stills. All three reduced-motion pairs
  are byte-identical across different elapsed times; moving frames differ.
- Visual inspection: scene and portrait scale, likeness and shoulder/elbow joins
  in exported samples. Owner art/motion acceptance remains pending.
- Three MP4/GIF encodes complete successfully. Local review links checked.
- Files are under Research/tool only: pubspec, production renderer, catalogue,
  saved keys, signing and installed Galaxy app remain unchanged. No app build,
  install, credential change or raffle operation performed.

Reproduce using the locked Flutter SDK and an installed FFmpeg:

```powershell
flutter test --no-pub tool/host_fidelity_export_test.dart
flutter analyze --no-pub tool/host_fidelity_review.dart tool/host_fidelity_export_test.dart
# PNG frames: build/host-fidelity-v2/<option>-%03d.png, 12fps, 48 frames.
# Encode H.264 yuv420p with faststart, CRF18; GIF palette generated from its MP4.
```

Optional review labels use RUFFLE_REVIEW_FONT, or Windows Segoe UI on this host.
Font bytes are not bundled. The animation exporter uses this renderer directly;
it is not a measurement of production Android release behaviour or memory.

Next: owner review of likeness/style/size/motion, then corrected turnarounds,
walk/gift actions, Android integration and per-theme staging. #45/M8 stay open.
Signing, M13, decoder-budget review and further worst-case checks stay deferred.
