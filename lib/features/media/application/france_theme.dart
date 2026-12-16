import 'dart:math' as math;
import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';

/// Original authoring content; production catalogue packaging remains #54.
enum FrancePreset {
  eiffel('eiffel-tower', 'France · Eiffel Tower', 5101),
  louvre('louvre-courtyard', 'France · Louvre courtyard', 5102),
  arc('arc-de-triomphe', 'France · Arc de Triomphe', 5103),
  loire('loire-chateau', 'France · Loire château arrival', 5104),
  provence('provence-market', 'France · Provence market and lavender', 5105),
  harvest('loire-harvest', 'France · Loire vineyard harvest', 5106),
  festival(
    'provencal-festival',
    'France · Provençal music and food table',
    5107,
  ),
  montage('travel-montage', 'France · travel postcards', 5108);

  const FrancePreset(this.suffix, this.title, this.seed);
  final String suffix, title;
  final int seed;
  String get key => 'ruffle.france.v1.$suffix';
}

/// Pack-local art direction; shared contract and role clocks stay unchanged.
enum FranceTimeOfDay {
  daylight('Daylight'),
  sunset('Sunset'),
  earlyEvening('Early evening'),
  lateEvening('Late evening');

  const FranceTimeOfDay(this.label);
  final String label;
  bool get lampsOn => this != daylight;
  bool get isNight => this == lateEvening;
  Color get skyTop => Color(switch (this) {
    daylight => 0xffb8d2dc,
    sunset => 0xff766c99,
    earlyEvening => 0xff344969,
    lateEvening => 0xff182940,
  });
  Color get horizon => Color(switch (this) {
    daylight => 0xfff2e6c8,
    sunset => 0xffefb283,
    earlyEvening => 0xffc7a5a4,
    lateEvening => 0xff52647c,
  });
  Color get ground => Color(switch (this) {
    daylight => 0xffb3bd9e,
    sunset => 0xffaa9c83,
    earlyEvening => 0xff7c8583,
    lateEvening => 0xff53636a,
  });
  Color get paving => Color(switch (this) {
    daylight => 0xffccbea5,
    sunset => 0xffc6a58c,
    earlyEvening => 0xff939094,
    lateEvening => 0xff64717d,
  });
  Color get materialTint => Color(switch (this) {
    daylight => 0xffffffff,
    sunset => 0xffffe2bf,
    earlyEvening => 0xffc3c4db,
    lateEvening => 0xff929ebc,
  });
}

const franceLeaves = [
  FrancePreset.eiffel,
  FrancePreset.louvre,
  FrancePreset.arc,
  FrancePreset.loire,
  FrancePreset.provence,
  FrancePreset.harvest,
  FrancePreset.festival,
];
const franceCardStarts = [0.0, 9.0, 18.0, 27.0, 36.0, 44.0, 52.0, 60.0];

abstract final class FranceColors {
  static const ink = 0xff303c45, paper = 0xfff1e7d4, stone = 0xffd0c3a9;
  static const roof = 0xffaf795f, sea = 0xff829da0, pine = 0xff64816b;
  static const red = 0xffaa5550, gold = 0xffd3b26e, lavender = 0xff8c79a5;
}

void _checkTime(double seconds) {
  if (!seconds.isFinite || seconds < 0) {
    throw ArgumentError.value(seconds, 'seconds');
  }
}

SceneGeometry franceGeometry(FrancePreset preset) => SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: {
    SceneAnchor.host: ScenePoint(.80, .78, SceneSpace.viewport),
    SceneAnchor.ground: const ScenePoint(.80, .86, SceneSpace.viewport),
    SceneAnchor.sky: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset != FrancePreset.montage)
      SceneAnchor.partner: const ScenePoint(.93, .78, SceneSpace.viewport),
  },
  quietRegions: const [
    SceneRegion(.40, .25, .71, .55),
    SceneRegion(.02, .89, .98, 1),
  ],
);

final Map<FrancePreset, ScenePreset> franceContent = Map.unmodifiable({
  for (final preset in FrancePreset.values)
    preset: ScenePreset(
      key: preset.key,
      sourceRevision: 'france-original-ink-wash-v1',
      rigVersion: 1,
      skin: HostSkin.inkWash,
      seeds: SceneSeeds(
        weather: preset.seed,
        host: preset.seed ^ 0x484f,
        overlay: preset.seed ^ 0x4652,
      ),
      palette: const {
        'ink': FranceColors.ink,
        'paper': FranceColors.paper,
        'stone': FranceColors.stone,
        'roof': FranceColors.roof,
        'sea': FranceColors.sea,
        'pine': FranceColors.pine,
        'red': FranceColors.red,
        'gold': FranceColors.gold,
        'lavender': FranceColors.lavender,
      },
      geometry: franceGeometry(preset),
      timelines: {
        SceneRole.ambient: SceneTimeline(
          role: SceneRole.ambient,
          seconds: 60,
          cues: switch (preset) {
            FrancePreset.loire => const [
              SceneCue(4, 12, HostAction.walk),
              SceneCue(12, 16, HostAction.wave),
              SceneCue(16, 24, HostAction.gift),
              SceneCue(36, 42, HostAction.wave),
            ],
            FrancePreset.montage => const [
              SceneCue(2, 6, HostAction.wave),
              SceneCue(20, 26, HostAction.gift),
              SceneCue(40, 46, HostAction.wave),
              SceneCue(52, 58, HostAction.gift),
            ],
            _ => const [
              SceneCue(8, 14, HostAction.wave),
              SceneCue(36, 44, HostAction.gift),
            ],
          },
        ),
        SceneRole.intro: SceneTimeline(
          role: SceneRole.intro,
          seconds: 6,
          cues: const [SceneCue(0, 6, HostAction.wave)],
        ),
        SceneRole.celebration: SceneTimeline(
          role: SceneRole.celebration,
          seconds: 3,
          cues: const [SceneCue(0, 3, HostAction.gift)],
        ),
        SceneRole.poster: SceneTimeline(role: SceneRole.poster, seconds: 0),
      },
      lighting: SceneLighting.evening,
      snowAllowed: false,
      particles: 0,
      compressedArtworkBytes: 0,
      provenance: 'Research/Art/M8/France-v1/provenance.json',
      renderers: const SceneRenderers(nativeEffectLayers: 0),
    ),
});

typedef FranceMoment = ({
  FrancePreset scene,
  double seconds,
  FrancePreset? next,
  double blend,
});
FranceMoment franceMoment(FrancePreset preset, double seconds) {
  _checkTime(seconds);
  final t = seconds % 60;
  if (preset != FrancePreset.montage) {
    return (scene: preset, seconds: t, next: null, blend: 0);
  }
  final index = franceCardStarts.lastIndexWhere((start) => start <= t);
  final duration = franceCardStarts[index + 1] - franceCardStarts[index];
  final local = t - franceCardStarts[index];
  final p = (local - (duration - 1)).clamp(0.0, 1.0);
  return (
    scene: franceLeaves[index],
    seconds: local * 60 / duration,
    next: p > 0 ? franceLeaves[(index + 1) % 7] : null,
    blend: p * p * (3 - 2 * p),
  );
}

HostPose francePose(FrancePreset preset, SceneRole role, double seconds) {
  _checkTime(seconds);
  if (role == SceneRole.poster) return const HostPose();
  final definition = franceContent[preset]!;
  final moment = definition.timelines[role]!.moment(
    seconds,
    definition.seeds.host,
  );
  return HostPose.at(moment.action, moment.phase);
}

/// Extra scene translation only; the approved rig/skin stays unchanged.
Offset franceHostShift(
  FrancePreset preset,
  SceneRole role,
  double seconds,
  Size size,
) {
  _checkTime(seconds);
  if (role != SceneRole.ambient) return Offset.zero;
  final t = seconds % 60;
  if (preset == FrancePreset.loire && t >= 4 && t < 12) {
    return Offset(-size.width * .06 * math.sin((t - 4) / 8 * math.pi), 0);
  }
  return Offset.zero;
}

/// Independent bounded harvest-cart journey, wrapping entirely offscreen.
double franceCartX(double seconds) {
  _checkTime(seconds);
  return -.20 + 1.40 * ((seconds % 60) / 60);
}

/// The approved gift joints are unchanged. Only the optional box is disabled;
/// the France painter attaches its own basket at the same right-hand joint.
HostPose franceRigPose(HostPose pose) => HostPose(
  leftShoulder: pose.leftShoulder,
  leftElbow: pose.leftElbow,
  rightShoulder: pose.rightShoulder,
  rightElbow: pose.rightElbow,
  leftHip: pose.leftHip,
  leftKnee: pose.leftKnee,
  rightHip: pose.rightHip,
  rightKnee: pose.rightKnee,
  bob: pose.bob,
  lean: pose.lean,
  x: pose.x,
  opacity: pose.opacity,
  view: pose.view,
  expression: pose.expression,
  holdingGift: false,
);
