import 'dart:math' as math;
import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';
import 'winter_theme.dart';

/// Approved authoring content; production catalogue packaging remains #54.
/// Pack-local art direction; shared contract and role clocks stay unchanged.
enum ChristmasTimeOfDay {
  daylight('Daylight'),
  sunset('Sunset'),
  earlyEvening('Early evening'),
  lateEvening('Late evening');

  const ChristmasTimeOfDay(this.label);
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

enum ChristmasPreset {
  tree(
    'ruffle.christmas.v1.tree-gifts',
    'Christmas · tree and gift table',
    1225,
  ),
  journey(
    'ruffle.christmas.v1.santa-journey',
    'Christmas · Santa and reindeer',
    2412,
  ),
  village(
    'ruffle.christmas.v1.lit-village',
    'Christmas · lantern village',
    2512,
  ),
  montage(
    'ruffle.christmas.v1.festive-montage',
    'Christmas · festive postcards',
    3125,
  );

  const ChristmasPreset(this.key, this.title, this.seed);
  final String key, title;
  final int seed;
}

abstract final class ChristmasColors {
  static const ink = 0xff293a44;
  static const paper = 0xfff0e5cf;
  static const pine = 0xff28564f;
  static const red = 0xffa44242;
  static const gold = 0xffe2bc73;
  static const sky = 0xff20374c;
  static const snow = 0xffdce6e1;
}

SceneGeometry christmasGeometry(ChristmasPreset preset) => SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: {
    SceneAnchor.host: const ScenePoint(.82, .78, SceneSpace.viewport),
    SceneAnchor.ground: const ScenePoint(.82, .86, SceneSpace.viewport),
    SceneAnchor.sky: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset != ChristmasPreset.montage)
      SceneAnchor.partner: const ScenePoint(.93, .78, SceneSpace.viewport),
    if (preset == ChristmasPreset.journey)
      SceneAnchor.vehicle: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset == ChristmasPreset.journey)
      SceneAnchor.doorway: const ScenePoint(.35, .76, SceneSpace.viewport),
    if (preset == ChristmasPreset.village)
      SceneAnchor.doorway: const ScenePoint(.43, .78, SceneSpace.viewport),
  },
  quietRegions: const [
    SceneRegion(.35, .29, .70, .57),
    SceneRegion(.02, .88, .98, 1),
  ],
);

final Map<ChristmasPreset, ScenePreset> christmasContent = Map.unmodifiable({
  for (final preset in ChristmasPreset.values)
    preset: ScenePreset(
      key: preset.key,
      sourceRevision: 'christmas-original-cutouts-v1',
      rigVersion: 1,
      skin: HostSkin.inkWash,
      seeds: SceneSeeds(
        weather: preset.seed,
        host: preset.seed ^ 0x484f,
        overlay: preset.seed ^ 0x584d,
      ),
      palette: const {
        'ink': ChristmasColors.ink,
        'paper': ChristmasColors.paper,
        'pine': ChristmasColors.pine,
        'red': ChristmasColors.red,
        'gold': ChristmasColors.gold,
        'sky': ChristmasColors.sky,
        'snow': ChristmasColors.snow,
      },
      geometry: christmasGeometry(preset),
      timelines: {
        SceneRole.ambient: SceneTimeline(
          role: SceneRole.ambient,
          seconds: 60,
          cues: switch (preset) {
            ChristmasPreset.tree => const [
              SceneCue(8, 16, HostAction.gift),
              SceneCue(36, 42, HostAction.wave),
            ],
            ChristmasPreset.journey => const [
              SceneCue(10, 16, HostAction.wave),
              SceneCue(28, 36, HostAction.wave),
            ],
            ChristmasPreset.village => const [
              SceneCue(10, 18, HostAction.gift),
              SceneCue(36, 42, HostAction.wave),
            ],
            ChristmasPreset.montage => const [
              SceneCue(4, 10, HostAction.gift),
              SceneCue(28, 34, HostAction.wave),
              SceneCue(44, 50, HostAction.gift),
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
      snowAllowed: true,
      particles: 72,
      compressedArtworkBytes: 0,
      provenance: 'Research/Art/M8/Christmas-v1/provenance.json',
      // This pack chooses the shared Flutter baseline; winter retains Compose.
      renderers: const SceneRenderers(nativeEffectLayers: 0),
    ),
});

/// Bounded analytical positions. No raffle randomness and no retained frames.
List<WinterFlake> christmasSnow(ChristmasPreset preset) {
  final definition = christmasContent[preset]!;
  final random = math.Random(definition.seeds.weather);
  return List.unmodifiable(
    List.generate(
      definition.particles,
      (_) => WinterFlake(
        random.nextDouble(),
        random.nextDouble(),
        1 + random.nextDouble() * 2,
        2 + random.nextInt(3),
      ),
    ),
  );
}

typedef ChristmasMoment = ({
  ChristmasPreset scene,
  double seconds,
  ChristmasPreset? next,
  double blend,
});

ChristmasMoment christmasMoment(ChristmasPreset preset, double seconds) {
  if (!seconds.isFinite || seconds < 0) {
    throw ArgumentError.value(seconds, 'seconds');
  }
  final t = seconds % 60;
  if (preset != ChristmasPreset.montage) {
    return (scene: preset, seconds: t, next: null, blend: 0);
  }
  const scenes = [
    ChristmasPreset.tree,
    ChristmasPreset.journey,
    ChristmasPreset.village,
  ];
  final index = t ~/ 20;
  final local = t % 20;
  final p = ((local - 18) / 2).clamp(0.0, 1.0);
  return (
    scene: scenes[index],
    seconds: local * 3,
    next: p > 0 ? scenes[(index + 1) % 3] : null,
    blend: p * p * (3 - 2 * p),
  );
}

HostPose christmasPose(ChristmasPreset preset, SceneRole role, double seconds) {
  if (role == SceneRole.poster) return const HostPose();
  final definition = christmasContent[preset]!;
  final moment = definition.timelines[role]!.moment(
    seconds,
    definition.seeds.host,
  );
  return HostPose.at(moment.action, moment.phase);
}
