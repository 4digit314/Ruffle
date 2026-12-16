import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';
import 'winter_theme.dart';

const sceneStepsPerSecond = 30;
const winterAmbientSeconds = 60;
const winterIntroSeconds = 6;
const winterCelebrationSeconds = 3;

abstract final class WinterColors {
  static const ink = 0xff263c50;
  static const snow = 0xffdce7ea;
  static const wash = 0xff718ea3;
  static const light = 0xffffd78d;
  static const accent = 0xffe6ca8e;
}

final winterAmbientTimeline = SceneTimeline(
  role: SceneRole.ambient,
  seconds: winterAmbientSeconds.toDouble(),
  cues: const [
    SceneCue(12, 18, HostAction.wave),
    SceneCue(36, 44, HostAction.gift, alternate: HostAction.wave),
  ],
);
final winterIntroTimeline = SceneTimeline(
  role: SceneRole.intro,
  seconds: winterIntroSeconds.toDouble(),
  cues: const [SceneCue(0, 6, HostAction.exitDoor)],
);
final winterCelebrationTimeline = SceneTimeline(
  role: SceneRole.celebration,
  seconds: winterCelebrationSeconds.toDouble(),
  cues: const [SceneCue(0, 3, HostAction.gift)],
);
final winterPosterTimeline = SceneTimeline(role: SceneRole.poster, seconds: 0);

/// Artwork coordinates cover-crop; the host remains responsive in viewport space.
/// The cabin door is descriptive: winter's approved arrival is a foreground
/// vignette, not a physical walk from this (potentially cropped) doorway.
final winterGeometry = SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: const {
    SceneAnchor.host: ScenePoint(.82, .78, SceneSpace.viewport),
    SceneAnchor.ground: ScenePoint(.82, .86, SceneSpace.viewport),
    SceneAnchor.sky: ScenePoint(.5, .2, SceneSpace.viewport),
    SceneAnchor.doorway: ScenePoint(
      722.5 / 1920,
      815 / 1080,
      SceneSpace.artwork,
    ),
  },
  quietRegions: const [
    SceneRegion(.04, .06, .70, .58),
    SceneRegion(.02, .87, .98, 1),
  ],
);

ScenePreset winterScenePreset(WinterPreset preset) => ScenePreset(
  key: preset.key,
  sourceRevision: 'winter-art-rig-v1-approved-2026-12-16',
  rigVersion: 1,
  skin: switch (preset) {
    WinterPreset.evening => HostSkin.inkWash,
    WinterPreset.blueHour => HostSkin.penInk,
    WinterPreset.quietNight => HostSkin.pencilWash,
  },
  seeds: SceneSeeds(
    weather: preset.seed,
    host: preset.seed,
    overlay: preset.seed ^ 0x5246,
  ),
  palette: {
    'sky': preset.sky,
    'ink': WinterColors.ink,
    'snow': WinterColors.snow,
    'wash': WinterColors.wash,
    'light': WinterColors.light,
    'accent': WinterColors.accent,
  },
  geometry: winterGeometry,
  timelines: {
    SceneRole.ambient: winterAmbientTimeline,
    SceneRole.intro: winterIntroTimeline,
    SceneRole.celebration: winterCelebrationTimeline,
    SceneRole.poster: winterPosterTimeline,
  },
  lighting: switch (preset) {
    WinterPreset.evening => SceneLighting.evening,
    WinterPreset.blueHour => SceneLighting.blueHour,
    WinterPreset.quietNight => SceneLighting.night,
  },
  snowAllowed: true,
  particles: preset.density,
  compressedArtworkBytes: 0,
  provenance: 'docs/m8-delivery-acceptance.md; Research/Art/M8/Host/Rig-review-v1/README.md',
);

/// Shared by the runtime painter and deterministic review exports.
HostPose winterScenePose({
  required double seconds,
  required int visualSeed,
  double? introProgress,
  double? celebrationProgress,
  bool poster = false,
}) {
  if (poster) return const HostPose();
  final timeline = celebrationProgress != null
      ? winterCelebrationTimeline
      : introProgress != null
      ? winterIntroTimeline
      : winterAmbientTimeline;
  final progress = celebrationProgress ?? introProgress;
  final moment = timeline.moment(
    progress == null ? seconds : progress.clamp(0.0, 1.0) * timeline.seconds,
    visualSeed,
  );
  return HostPose.at(moment.action, moment.phase);
}
