# Reusable host rig review v1

16 December 2026. Work item [#45](https://github.com/4digit314/Ruffle/issues/45), RUFLE-M8. **Implemented likeness/style and winter artwork approved by the owner.** The owner explicitly approved this implementation after reviewing the prepared rig and winter previews; [acceptance record](../../../../../docs/m8-delivery-acceptance.md). Option 03 remains a static backup.

The original procedural drawings in `lib/features/media/presentation/host_rig.dart` interpret the supplied grey hair, glasses and black formalwear brief. They are independently drawn parts, not crops extracted from the concept sheets. Their differences are wash shading (01), nib hatching (02), and softer pencil contours (04). The face is deliberately simplified at background scale; front and three-quarter faces share much geometry. These limitations were disclosed for the owner review and the implemented artwork is approved. No source portrait, incidental branding, cigar or microphone is bundled.

Review [turnarounds](turnarounds.png), [expressions](expressions.png), actions [01](actions-01.png), [02](actions-02.png), [04](actions-04.png), and [motion](motion-review.gif). [Landscape](winter-1280x800.png) and [portrait](winter-800x1280.png) place the host in the actual winter scene. The GIF is a review export, not a runtime asset or production video.

The rig supports idle, walk, wave, handshake, gift, doorway entrance/exit and vehicle entrance/exit poses. Door/vehicle actions provide reusable movement, orientation and opacity; later theme storyboards supply the matching doorway, car or partner. Winter uses arrival, idle, greeting and gift actions. It contains one host, not all three skins simultaneously.

## Runtime and reproduction

The chosen skin records 21 original parts: 12 head variants (four views × three expressions), front/back torso, upper arm, forearm, thigh, shin, hand, shoe and gift. Hidden overlap extends past shoulder/hip/elbow/knee pivots. Parts are rasterized once at 3× into tightly bounded textures; the vector pictures are then disposed. Fixed source rectangles, texture/shadow paints and head keys are reused during drawing; the original part images are unchanged. Decoded RGBA is checked below 4 MiB per loaded skin. Dispose/preset replacement releases all images and their source-rectangle entries. Pose calculation has no retained frame history. This describes the owned cache; total process/GPU memory requires the separate sustained device measurement in #57.

Generate contact sheets and motion frames with `flutter test --no-pub test/host_rig_test.dart`; optionally set `RUFFLE_REVIEW_FONT` to a local font path for readable review labels. Fonts are not copied into the runtime bundle. Rendered artifacts go to ignored `build/m8-host-review/`; `test/winter_theme_test.dart` writes the crop previews. Encode the original frames into a looping review GIF with an available ffmpeg tool. Versioned review copies here do not enter `pubspec.yaml` assets.

Tests cover bounded poses across all actions, repeated eight-hour story phases, texture count/decoded budget and disposal. Device smoke checks cover lifecycle, full viewport, reduced motion and failure fallback. Owner art approval is recorded; physical iPad validation remains a separate gate under #56.
