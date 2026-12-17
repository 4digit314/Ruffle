import 'dart:math' as math;
import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';

/// Original authoring content; production catalogue packaging remains #54.
/// Pack-local art direction; shared contract and role clocks stay unchanged.
enum EstoniaTimeOfDay {
  daylight('Daylight'),
  sunset('Sunset'),
  earlyEvening('Early evening'),
  lateEvening('Late evening');

  const EstoniaTimeOfDay(this.label);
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

enum EstoniaPreset {
  oldTown('old-town-square', 'Estonia · Tallinn / Raekoja plats', 4901),
  niguliste('niguliste', 'Estonia · Niguliste', 4902),
  tvTower('tv-tower', 'Estonia · Tallinn TV Tower', 4903),
  saaremaa('saaremaa-coast', 'Estonia · Saaremaa / windmill and ferry', 4904),
  kihnu('kihnu-community', 'Estonia · Kihnu community', 4905),
  setomaa('seto-celebration', 'Estonia · Setomaa / Seto celebration', 4906),
  songDance('song-dance', 'Estonia · Song and Dance Celebration', 4907),
  montage('travel-montage', 'Estonia · travel postcards', 4908);

  const EstoniaPreset(this.suffix, this.title, this.seed);
  final String suffix, title;
  final int seed;
  String get key => 'ruffle.estonia.v1.$suffix';
}

const estoniaLeaves = [
  EstoniaPreset.oldTown,
  EstoniaPreset.niguliste,
  EstoniaPreset.tvTower,
  EstoniaPreset.saaremaa,
  EstoniaPreset.kihnu,
  EstoniaPreset.setomaa,
  EstoniaPreset.songDance,
];
const estoniaCardStarts = [0.0, 9.0, 18.0, 27.0, 36.0, 44.0, 52.0, 60.0];

abstract final class EstoniaColors {
  static const ink = 0xff2b3c44, paper = 0xfff0e7d4, stone = 0xffc7bca2;
  static const roof = 0xffaa6856, sea = 0xff70969d, pine = 0xff527b6b;
  static const red = 0xffa94240, gold = 0xffd5b66e, silver = 0xffd4dedb;
}

void _checkTime(double seconds) {
  if (!seconds.isFinite || seconds < 0) {
    throw ArgumentError.value(seconds, 'seconds');
  }
}

SceneGeometry estoniaGeometry(EstoniaPreset preset) => SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: {
    SceneAnchor.host: ScenePoint(
      preset == EstoniaPreset.saaremaa ? .83 : .80,
      .78,
      SceneSpace.viewport,
    ),
    SceneAnchor.ground: const ScenePoint(.80, .86, SceneSpace.viewport),
    SceneAnchor.sky: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset != EstoniaPreset.montage)
      SceneAnchor.partner: const ScenePoint(.93, .78, SceneSpace.viewport),
    if (preset == EstoniaPreset.saaremaa)
      SceneAnchor.vehicle: const ScenePoint(.86, .82, SceneSpace.viewport),
  },
  quietRegions: const [
    SceneRegion(.40, .25, .71, .55),
    SceneRegion(.02, .89, .98, 1),
  ],
);

final Map<EstoniaPreset, ScenePreset> estoniaContent = Map.unmodifiable({
  for (final preset in EstoniaPreset.values)
    preset: ScenePreset(
      key: preset.key,
      sourceRevision: 'estonia-original-ink-wash-v1',
      rigVersion: 1,
      skin: HostSkin.inkWash,
      seeds: SceneSeeds(
        weather: preset.seed,
        host: preset.seed ^ 0x484f,
        overlay: preset.seed ^ 0x4553,
      ),
      palette: const {
        'ink': EstoniaColors.ink,
        'paper': EstoniaColors.paper,
        'stone': EstoniaColors.stone,
        'roof': EstoniaColors.roof,
        'sea': EstoniaColors.sea,
        'pine': EstoniaColors.pine,
        'red': EstoniaColors.red,
        'gold': EstoniaColors.gold,
        'silver': EstoniaColors.silver,
      },
      geometry: estoniaGeometry(preset),
      timelines: {
        SceneRole.ambient: SceneTimeline(
          role: SceneRole.ambient,
          seconds: 60,
          cues: switch (preset) {
            EstoniaPreset.oldTown => const [
              SceneCue(4, 12, HostAction.walk),
              SceneCue(16, 24, HostAction.gift),
              SceneCue(36, 42, HostAction.wave),
            ],
            EstoniaPreset.saaremaa => const [
              SceneCue(8, 12, HostAction.enterVehicle),
              SceneCue(24, 28, HostAction.exitVehicle),
              SceneCue(36, 42, HostAction.wave),
            ],
            EstoniaPreset.montage => const [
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
      provenance: 'Research/Art/M8/Estonia-v1/provenance.json',
      renderers: const SceneRenderers(nativeEffectLayers: 0),
    ),
});

typedef EstoniaMoment = ({
  EstoniaPreset scene,
  double seconds,
  EstoniaPreset? next,
  double blend,
});
EstoniaMoment estoniaMoment(EstoniaPreset preset, double seconds) {
  _checkTime(seconds);
  final t = seconds % 60;
  if (preset != EstoniaPreset.montage) {
    return (scene: preset, seconds: t, next: null, blend: 0);
  }
  final index = estoniaCardStarts.lastIndexWhere((start) => start <= t);
  final duration = estoniaCardStarts[index + 1] - estoniaCardStarts[index];
  final local = t - estoniaCardStarts[index];
  final p = (local - (duration - 1)).clamp(0.0, 1.0);
  return (
    scene: estoniaLeaves[index],
    seconds: local * 60 / duration,
    next: p > 0 ? estoniaLeaves[(index + 1) % 7] : null,
    blend: p * p * (3 - 2 * p),
  );
}

HostPose estoniaPose(EstoniaPreset preset, SceneRole role, double seconds) {
  _checkTime(seconds);
  if (role == SceneRole.poster) return const HostPose();
  if (preset == EstoniaPreset.saaremaa &&
      role == SceneRole.ambient &&
      seconds % 60 >= 12 &&
      seconds % 60 < 24) {
    return HostPose.at(HostAction.enterVehicle, 1);
  }
  final definition = estoniaContent[preset]!;
  final moment = definition.timelines[role]!.moment(
    seconds,
    definition.seeds.host,
  );
  return HostPose.at(moment.action, moment.phase);
}

/// Extra scene translation only; the approved rig/skin stays unchanged.
Offset estoniaHostShift(
  EstoniaPreset preset,
  SceneRole role,
  double seconds,
  Size size,
) {
  _checkTime(seconds);
  if (role != SceneRole.ambient) return Offset.zero;
  final t = seconds % 60;
  if (preset == EstoniaPreset.oldTown && t >= 4 && t < 12) {
    return Offset(-size.width * .06 * math.sin((t - 4) / 8 * math.pi), 0);
  }
  if (preset == EstoniaPreset.saaremaa && t >= 24 && t < 28) {
    final p = (t - 24) / 4, smooth = p * p * (3 - 2 * p);
    return Offset(76 * (1 - smooth) * size.shortestSide / 1050, 0);
  }
  return Offset.zero;
}

/// A parked boarding interval, short out-and-back crossing, later departure and
/// eased return. Both sides of the 60-second seam show the same parked ferry.
double? estoniaFerryX(double seconds) {
  _checkTime(seconds);
  final t = seconds % 60;
  if (t >= 12 && t < 24) return .86 - .48 * math.sin((t - 12) / 12 * math.pi);
  if (t < 32) return .86;
  double smooth(double p) => p * p * (3 - 2 * p);
  if (t < 42) return .86 + .5 * smooth((t - 32) / 10);
  if (t < 52) return null;
  return .86 + .5 * (1 - smooth((t - 52) / 8));
}
