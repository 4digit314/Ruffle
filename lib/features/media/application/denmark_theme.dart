import 'dart:math' as math;
import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';

/// Original authoring content; production catalogue packaging remains #54.
/// Pack-local art direction; shared contract and role clocks stay unchanged.
enum DenmarkTimeOfDay {
  daylight('Daylight'),
  sunset('Sunset'),
  earlyEvening('Early evening'),
  lateEvening('Late evening');

  const DenmarkTimeOfDay(this.label);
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

enum DenmarkPreset {
  nyhavn('nyhavn-canal', 'Denmark · Nyhavn canal', 5001),
  roundTower('round-tower', 'Denmark · Round Tower', 5002),
  amalienborg('amalienborg-arrival', 'Denmark · Amalienborg arrival', 5003),
  coast('coast-lighthouse', 'Denmark · coast and lighthouse', 5004),
  cycling('town-cycling', 'Denmark · town cycling', 5005),
  midsummer('midsummer-square', 'Denmark · midsummer community', 5006),
  montage('travel-montage', 'Denmark · travel postcards', 5007);

  const DenmarkPreset(this.suffix, this.title, this.seed);
  final String suffix, title;
  final int seed;
  String get key => 'ruffle.denmark.v1.$suffix';
}

const denmarkLeaves = [
  DenmarkPreset.nyhavn,
  DenmarkPreset.roundTower,
  DenmarkPreset.amalienborg,
  DenmarkPreset.coast,
  DenmarkPreset.cycling,
  DenmarkPreset.midsummer,
];
const denmarkCardStarts = [0.0, 10.0, 20.0, 30.0, 40.0, 50.0, 60.0];

abstract final class DenmarkColors {
  static const ink = 0xff293c45, paper = 0xfff2e8d5, stone = 0xffd0c3a6;
  static const roof = 0xffac6752, sea = 0xff6d969d, pine = 0xff53796a;
  static const red = 0xffaf4a42, gold = 0xffd8b970, silver = 0xffd4dedb;
}

void _checkTime(double seconds) {
  if (!seconds.isFinite || seconds < 0) {
    throw ArgumentError.value(seconds, 'seconds');
  }
}

SceneGeometry denmarkGeometry(DenmarkPreset preset) => SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: {
    SceneAnchor.host: ScenePoint(
      preset == DenmarkPreset.nyhavn ? .83 : .80,
      .78,
      SceneSpace.viewport,
    ),
    SceneAnchor.ground: const ScenePoint(.80, .86, SceneSpace.viewport),
    SceneAnchor.sky: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset != DenmarkPreset.montage)
      SceneAnchor.partner: const ScenePoint(.93, .78, SceneSpace.viewport),
    if (preset == DenmarkPreset.nyhavn)
      SceneAnchor.vehicle: const ScenePoint(.86, .82, SceneSpace.viewport),
  },
  quietRegions: const [
    SceneRegion(.40, .25, .71, .55),
    SceneRegion(.02, .89, .98, 1),
  ],
);

final Map<DenmarkPreset, ScenePreset> denmarkContent = Map.unmodifiable({
  for (final preset in DenmarkPreset.values)
    preset: ScenePreset(
      key: preset.key,
      sourceRevision: 'denmark-original-ink-wash-v1',
      rigVersion: 1,
      skin: HostSkin.inkWash,
      seeds: SceneSeeds(
        weather: preset.seed,
        host: preset.seed ^ 0x484f,
        overlay: preset.seed ^ 0x444b,
      ),
      palette: const {
        'ink': DenmarkColors.ink,
        'paper': DenmarkColors.paper,
        'stone': DenmarkColors.stone,
        'roof': DenmarkColors.roof,
        'sea': DenmarkColors.sea,
        'pine': DenmarkColors.pine,
        'red': DenmarkColors.red,
        'gold': DenmarkColors.gold,
        'silver': DenmarkColors.silver,
      },
      geometry: denmarkGeometry(preset),
      timelines: {
        SceneRole.ambient: SceneTimeline(
          role: SceneRole.ambient,
          seconds: 60,
          cues: switch (preset) {
            DenmarkPreset.amalienborg => const [
              SceneCue(4, 12, HostAction.walk),
              SceneCue(16, 22, HostAction.wave),
              SceneCue(36, 44, HostAction.gift),
            ],
            DenmarkPreset.nyhavn => const [
              SceneCue(8, 12, HostAction.exitVehicle),
              SceneCue(18, 24, HostAction.wave),
              SceneCue(30, 36, HostAction.gift),
              SceneCue(42, 46, HostAction.enterVehicle),
            ],
            DenmarkPreset.montage => const [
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
      provenance: 'Research/Art/M8/Denmark-v1/provenance.json',
      renderers: const SceneRenderers(nativeEffectLayers: 0),
    ),
});

typedef DenmarkMoment = ({
  DenmarkPreset scene,
  double seconds,
  DenmarkPreset? next,
  double blend,
});
DenmarkMoment denmarkMoment(DenmarkPreset preset, double seconds) {
  _checkTime(seconds);
  final t = seconds % 60;
  if (preset != DenmarkPreset.montage) {
    return (scene: preset, seconds: t, next: null, blend: 0);
  }
  final index = denmarkCardStarts.lastIndexWhere((start) => start <= t);
  final duration = denmarkCardStarts[index + 1] - denmarkCardStarts[index];
  final local = t - denmarkCardStarts[index];
  final p = (local - (duration - 1)).clamp(0.0, 1.0);
  return (
    scene: denmarkLeaves[index],
    seconds: local * 60 / duration,
    next: p > 0 ? denmarkLeaves[(index + 1) % 6] : null,
    blend: p * p * (3 - 2 * p),
  );
}

HostPose denmarkPose(DenmarkPreset preset, SceneRole role, double seconds) {
  _checkTime(seconds);
  if (role == SceneRole.poster) return const HostPose();
  if (preset == DenmarkPreset.nyhavn &&
      role == SceneRole.ambient &&
      (seconds % 60 < 8 || seconds % 60 >= 46)) {
    return HostPose.at(HostAction.enterVehicle, 1);
  }
  final definition = denmarkContent[preset]!;
  final moment = definition.timelines[role]!.moment(
    seconds,
    definition.seeds.host,
  );
  return HostPose.at(moment.action, moment.phase);
}

/// Extra scene translation only; the approved rig/skin stays unchanged.
Offset denmarkHostShift(
  DenmarkPreset preset,
  SceneRole role,
  double seconds,
  Size size,
) {
  _checkTime(seconds);
  if (role != SceneRole.ambient) return Offset.zero;
  final t = seconds % 60;
  if (preset == DenmarkPreset.amalienborg && t >= 4 && t < 12) {
    return Offset(-size.width * .06 * math.sin((t - 4) / 8 * math.pi), 0);
  }
  if (preset == DenmarkPreset.nyhavn && t >= 8 && t < 12) {
    final p = (t - 8) / 4, smooth = p * p * (3 - 2 * p);
    return Offset(76 * (1 - smooth) * size.shortestSide / 1050, 0);
  }
  return Offset.zero;
}

/// Boat arrives with host hidden inside, parks for exit/greeting/boarding, then
/// leaves fully offscreen before wrap. Both sides of the seam are empty water.
double denmarkBoatX(double seconds) {
  _checkTime(seconds);
  final t = seconds % 60;
  double smooth(double p) => p * p * (3 - 2 * p);
  if (t < 8) return 1.36 - .5 * smooth(t / 8);
  if (t < 46) return .86;
  if (t < 54) return .86 + .5 * smooth((t - 46) / 8);
  return 1.36;
}

/// Start/end positions include enough overscan for the whole bicycle and rider.
/// The loop resets only when they are completely outside the clipped viewport.
double denmarkCycleX(double seconds, {double phase = 0}) {
  _checkTime(seconds);
  return -.20 + 1.40 * ((seconds / 60 + phase) % 1);
}
