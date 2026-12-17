# Host anatomy and likeness review v3 - #45

17 December 2026. **Review candidate; #45 remains open.**

Open [the offline review](review.html). Select 01, 02 or 04, then Walking or Gift.
Compare the face close-up against the chosen [master likeness card](likeness-master.png),
inspect all enlarged upper-body poses, and check the landscape and portrait views.

## Owner's current reference

The owner selected the newly attached Option 04 pencil/wash card as the most accurate
likeness on 17 December. It is the identity authority for **all three options**.
The public `likeness-master.png` is the generated source version of that card from
this session (SHA-256 `2b0e03f2b4eb8ebba4b0a3968fe433a625d7323ef4bdf201131a5caf2f43f325`).
The uploaded copy is kept local and excluded from Git. It has the same composition
and a mean absolute RGB channel difference below 0.06/255 from the generated source;
they are not byte-identical. The exact uploaded reference was used for the identity edits.
The original Option 01/02/04 cards remain illustration/material references. This new
source differs from the older committed Option 04 card; neither original is overwritten.
Only generated concept/review artwork is published; no private photographs, app-imported
media, event databases or guest records are included.

## Changes from the rejected walk/gift draft

- Complete, coherent body drawings replace the separately stretched sleeve/leg pieces.
  Shoulder, sleeve, elbow, cuff and hand are drawn together. No detached joint caps,
  narrow tube arms or acute outward gift elbows.
- Upright walking poses use a consistent three-quarter body view, natural hips and
  adult limb thickness. The previous crouched/crossed leg construction is discarded.
- A dedicated identity correction references the owner's selected master, targeting
  original eye spacing, brows, nose, cheeks/jaw, round glasses and swept silver hair.
  Likeness remains subject to visual review; these are generated adaptations.
- The full figure is approximately **75% of viewport height**, increased from 60%.
  The stage uses a fixed foreground baseline, contact shadow and constant depth/scale.
  Portrait reframes around the host instead of shrinking the landscape scene.

## Samples and limits

| Style | Walking | Gift |
| --- | --- | --- |
| 01 ink/watercolour | [MP4](01-walk.mp4), [GIF](01-walk.gif), [still](01-walk.png) | [MP4](01-gift.mp4), [GIF](01-gift.gif), [still](01-gift.png) |
| 02 pen/ink | [MP4](02-walk.mp4), [GIF](02-walk.gif), [still](02-walk.png) | [MP4](02-gift.mp4), [GIF](02-gift.gif), [still](02-gift.png) |
| 04 pencil/wash | [MP4](04-walk.mp4), [GIF](04-walk.gif), [still](04-walk.png) | [MP4](04-gift.mp4), [GIF](04-gift.gif), [still](04-gift.png) |

These are **pose-based animation studies**, with six walking drawings at six pose
changes/second and three held gift beats over four seconds. No crossfade ghosts or
limb interpolation are used. Playback is stepped; final smooth in-betweens, precise
foot-contact timing and production turnaround/rig integration remain open. The walk
advances at constant depth; its end-to-start reset is not a seamless travel loop.
The HTML player starts only on explicit Play and does not loop. GIFs repeat for preview.
The static reduced-motion export ignores elapsed time.

The full-body atlas is a temporary anatomy/identity review approach, not a declaration
that the separable production-rig requirement has been satisfied. Existing v2 greeting
remains historical and has not received new owner acceptance. No runtime, catalogue,
pubspec, signing, installed app or saved raffle data change is included.

## Reproduction and evidence

Built-in image_gen created and corrected transparent artwork. Flutter Canvas composites
complete poses without independently distorting body parts. Prompts are in
[prompts.json](prompts.json), source/output hashes in [provenance.json](provenance.json).
Generation is not bit-reproducible; exports from committed artwork are deterministic.

```powershell
flutter analyze --no-pub tool/host_motion_review.dart tool/host_motion_export_test.dart
flutter test --no-pub tool/host_motion_export_test.dart
python tool/package_host_motion_review.py --ffmpeg <installed-ffmpeg-path>
```

The exporter checks pose counts, alpha bounds, uniform figure scale, deterministic
static pairs and distinct moving frames; writes all 27 pose close-ups plus face,
landscape and portrait views. These checks do not establish visual acceptance or
Android runtime performance. See [validation.json](validation.json) for the actual
completed checks. No new APK build, install or device rehearsal is claimed.

Signing, M13, decoder-budget review and worst-case checks remain deferred.
Next gate: owner anatomy/likeness/size review, then in-betweens/contact timing,
separable production artwork, per-theme staging and Android integration.
