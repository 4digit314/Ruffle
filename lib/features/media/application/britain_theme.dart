import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';

/// Original authoring pack; production registration is the separate #54 gate.
/// Pack-local art direction; shared contract and role clocks stay unchanged.
enum BritainTimeOfDay {
  daylight('Daylight'),
  sunset('Sunset'),
  earlyEvening('Early evening'),
  lateEvening('Late evening');

  const BritainTimeOfDay(this.label);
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

enum BritainPreset {
  westminster('westminster', 'Britain · Westminster / Elizabeth Tower', 4801),
  stPauls('st-pauls', 'Britain · St Paul’s Cathedral', 4802),
  towerBridge('tower-bridge', 'Britain · Tower Bridge', 4803),
  stately('stately-rail', 'England · stately house and rail journey', 4804),
  edinburgh('edinburgh', 'Scotland · Edinburgh celebration', 4805),
  wales('welsh-castle-harp', 'Wales · castle and harp celebration', 4806),
  montage('travel-montage', 'Britain · travel postcards', 4807);

  const BritainPreset(this.suffix, this.title, this.seed);
  final String suffix, title;
  final int seed;
  String get key => 'ruffle.britain.v1.$suffix';
}

const britainLeaves = [
  BritainPreset.westminster,
  BritainPreset.stPauls,
  BritainPreset.towerBridge,
  BritainPreset.stately,
  BritainPreset.edinburgh,
  BritainPreset.wales,
];

abstract final class BritainColors {
  static const ink = 0xff293a44;
  static const paper = 0xfff1e7d4;
  static const stone = 0xffb7a58a;
  static const water = 0xff658f9b;
  static const green = 0xff638773;
  static const red = 0xffaa514a;
  static const gold = 0xffd7b66c;
}

SceneGeometry britainGeometry(BritainPreset preset) => SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: {
    SceneAnchor.host: ScenePoint(
      preset == BritainPreset.stately ? .83 : .80,
      .78,
      SceneSpace.viewport,
    ),
    SceneAnchor.ground: const ScenePoint(.80, .86, SceneSpace.viewport),
    SceneAnchor.sky: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset != BritainPreset.montage)
      SceneAnchor.partner: const ScenePoint(.93, .78, SceneSpace.viewport),
    if (preset == BritainPreset.stately) ...{
      SceneAnchor.doorway: const ScenePoint(.86, .78, SceneSpace.viewport),
      SceneAnchor.vehicle: const ScenePoint(.86, .82, SceneSpace.viewport),
    },
  },
  quietRegions: const [
    SceneRegion(.40, .25, .71, .55),
    SceneRegion(.02, .89, .98, 1),
  ],
);

final Map<BritainPreset, ScenePreset> britainContent = Map.unmodifiable({
  for (final preset in BritainPreset.values)
    preset: ScenePreset(
      key: preset.key,
      sourceRevision: 'britain-original-ink-wash-v1',
      rigVersion: 1,
      skin: HostSkin.inkWash,
      seeds: SceneSeeds(
        weather: preset.seed,
        host: preset.seed ^ 0x484f,
        overlay: preset.seed ^ 0x4252,
      ),
      palette: const {
        'ink': BritainColors.ink,
        'paper': BritainColors.paper,
        'stone': BritainColors.stone,
        'water': BritainColors.water,
        'green': BritainColors.green,
        'red': BritainColors.red,
        'gold': BritainColors.gold,
      },
      geometry: britainGeometry(preset),
      timelines: {
        SceneRole.ambient: SceneTimeline(
          role: SceneRole.ambient,
          seconds: 60,
          cues: preset == BritainPreset.stately
              ? const [
                  SceneCue(6, 10, HostAction.enterVehicle),
                  SceneCue(14, 18, HostAction.exitVehicle),
                  SceneCue(30, 34, HostAction.enterDoor),
                  SceneCue(38, 42, HostAction.exitDoor),
                  SceneCue(44, 50, HostAction.wave),
                ]
              : const [
                  SceneCue(8, 14, HostAction.wave),
                  SceneCue(36, 42, HostAction.wave),
                ],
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
      provenance: 'Research/Art/M8/Britain-v1/provenance.json',
      renderers: const SceneRenderers(nativeEffectLayers: 0),
    ),
});

typedef BritainMoment = ({
  BritainPreset scene,
  double seconds,
  BritainPreset? next,
  double blend,
});

BritainMoment britainMoment(BritainPreset preset, double seconds) {
  if (!seconds.isFinite || seconds < 0) {
    throw ArgumentError.value(seconds, 'seconds');
  }
  final t = seconds % 60;
  if (preset != BritainPreset.montage) {
    return (scene: preset, seconds: t, next: null, blend: 0);
  }
  final index = t ~/ 10, local = t % 10;
  final p = (local - 9).clamp(0.0, 1.0);
  return (
    scene: britainLeaves[index],
    seconds: local * 6,
    next: p > 0 ? britainLeaves[(index + 1) % 6] : null,
    blend: p * p * (3 - 2 * p),
  );
}

HostPose britainPose(BritainPreset preset, SceneRole role, double seconds) {
  if (role == SceneRole.poster) return const HostPose();
  final definition = britainContent[preset]!;
  if (preset == BritainPreset.stately && role == SceneRole.ambient) {
    final t = seconds % 60;
    // Remain inside the car/building between the paired entry and exit cues.
    if ((t >= 10 && t < 14) || (t >= 34 && t < 38)) {
      return HostPose.at(HostAction.enterDoor, 1);
    }
  }
  final moment = definition.timelines[role]!.moment(
    seconds,
    definition.seeds.host,
  );
  return HostPose.at(moment.action, moment.phase);
}

/// The approved exit pose moves left. Approach the nearby doorway/car from its
/// right side by reflecting only its translation, leaving rig artwork intact.
double britainHostShift(BritainPreset preset, SceneRole role, double seconds) {
  if (preset != BritainPreset.stately || role != SceneRole.ambient) return 0;
  final t = seconds % 60;
  final p = t >= 14 && t < 18
      ? (t - 14) / 4
      : t >= 38 && t < 42
      ? (t - 38) / 4
      : 1.0;
  return 76 * (1 - p * p * (3 - 2 * p));
}
