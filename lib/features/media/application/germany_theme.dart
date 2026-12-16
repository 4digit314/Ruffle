import 'dart:math' as math;
import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';

/// Original authoring content; production catalogue packaging remains #54.
enum GermanyPreset {
  berlin(
    'berlin-brandenburg-gate',
    'Germany · Berlin / Brandenburg Gate',
    5201,
  ),
  munich('munich-marienplatz', 'Germany · Munich / Marienplatz', 5202),
  stuttgart(
    'stuttgart-schlossplatz',
    'Germany · Stuttgart / Schlossplatz',
    5203,
  ),
  cologne(
    'cologne-cathedral-rhine',
    'Germany · Cologne / cathedral and Rhine',
    5204,
  ),
  bonn('bonn-cultural-promenade', 'Germany · Bonn / cultural promenade', 5205),
  bamberg(
    'bamberg-river-town-hall',
    'Germany · Bamberg / river town hall',
    5206,
  ),
  festival('bavarian-garden', 'Germany · Bavarian food and beer garden', 5207),
  montage('travel-montage', 'Germany · rail travel postcards', 5208);

  const GermanyPreset(this.suffix, this.title, this.seed);
  final String suffix, title;
  final int seed;
  String get key => 'ruffle.germany.v1.$suffix';
}

/// Pack-local art direction; shared contract and role clocks stay unchanged.
enum GermanyTimeOfDay {
  daylight('Daylight'),
  sunset('Sunset'),
  earlyEvening('Early evening'),
  lateEvening('Late evening');

  const GermanyTimeOfDay(this.label);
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

const germanyLeaves = [
  GermanyPreset.berlin,
  GermanyPreset.munich,
  GermanyPreset.stuttgart,
  GermanyPreset.cologne,
  GermanyPreset.bonn,
  GermanyPreset.bamberg,
  GermanyPreset.festival,
];
const germanyCardStarts = [0.0, 9.0, 18.0, 27.0, 36.0, 44.0, 52.0, 60.0];

abstract final class GermanyColors {
  static const ink = 0xff303c45, paper = 0xfff1e7d4, stone = 0xffd0c3a9;
  static const roof = 0xffaf795f, sea = 0xff829da0, pine = 0xff64816b;
  static const red = 0xffaa5550, gold = 0xffd3b26e, blue = 0xff7098b3;
}

void _checkTime(double seconds) {
  if (!seconds.isFinite || seconds < 0) {
    throw ArgumentError.value(seconds, 'seconds');
  }
}

SceneGeometry germanyGeometry(GermanyPreset preset) => SceneGeometry(
  artworkSize: const Size(1920, 1080),
  camera: const ScenePoint(.5, .5, SceneSpace.artwork),
  anchors: {
    SceneAnchor.host: ScenePoint(.80, .78, SceneSpace.viewport),
    SceneAnchor.ground: const ScenePoint(.80, .86, SceneSpace.viewport),
    SceneAnchor.sky: const ScenePoint(.5, .2, SceneSpace.viewport),
    if (preset == GermanyPreset.montage || preset == GermanyPreset.berlin)
      SceneAnchor.vehicle: const ScenePoint(.80, .78, SceneSpace.viewport),
    SceneAnchor.partner: const ScenePoint(.93, .804, SceneSpace.viewport),
  },
  quietRegions: const [
    SceneRegion(.40, .25, .71, .55),
    SceneRegion(.02, .89, .98, 1),
  ],
);

final Map<GermanyPreset, ScenePreset> germanyContent = Map.unmodifiable({
  for (final preset in GermanyPreset.values)
    preset: ScenePreset(
      key: preset.key,
      sourceRevision: 'germany-original-ink-wash-v1',
      rigVersion: 1,
      skin: HostSkin.inkWash,
      seeds: SceneSeeds(
        weather: preset.seed,
        host: preset.seed ^ 0x484f,
        overlay: preset.seed ^ 0x4445,
      ),
      palette: const {
        'ink': GermanyColors.ink,
        'paper': GermanyColors.paper,
        'stone': GermanyColors.stone,
        'roof': GermanyColors.roof,
        'sea': GermanyColors.sea,
        'pine': GermanyColors.pine,
        'red': GermanyColors.red,
        'gold': GermanyColors.gold,
        'blue': GermanyColors.blue,
      },
      geometry: germanyGeometry(preset),
      timelines: {
        SceneRole.ambient: SceneTimeline(
          role: SceneRole.ambient,
          seconds: 60,
          cues: preset == GermanyPreset.montage
              ? const [
                  SceneCue(2, 6, HostAction.wave),
                  SceneCue(20, 26, HostAction.gift),
                  SceneCue(40, 46, HostAction.wave),
                  SceneCue(52, 58, HostAction.gift),
                ]
              : const [
                  SceneCue(4, 12, HostAction.walk),
                  SceneCue(12, 16, HostAction.wave),
                  SceneCue(36, 44, HostAction.gift),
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
      provenance: 'Resestuttgarth/Art/M8/Germany-v1/provenance.json',
      renderers: const SceneRenderers(nativeEffectLayers: 0),
    ),
});

typedef GermanyMoment = ({
  GermanyPreset scene,
  double seconds,
  GermanyPreset? next,
  double blend,
});
GermanyMoment germanyMoment(GermanyPreset preset, double seconds) {
  _checkTime(seconds);
  final t = seconds % 60;
  if (preset != GermanyPreset.montage) {
    return (scene: preset, seconds: t, next: null, blend: 0);
  }
  final index = germanyCardStarts.lastIndexWhere((start) => start <= t);
  final duration = germanyCardStarts[index + 1] - germanyCardStarts[index];
  final local = t - germanyCardStarts[index];
  final p = (local - (duration - 1)).clamp(0.0, 1.0);
  return (
    scene: germanyLeaves[index],
    seconds: local * 60 / duration,
    next: p > 0 ? germanyLeaves[(index + 1) % 7] : null,
    blend: p * p * (3 - 2 * p),
  );
}

HostPose germanyPose(GermanyPreset preset, SceneRole role, double seconds) {
  _checkTime(seconds);
  if (role == SceneRole.poster) return const HostPose();
  final definition = germanyContent[preset]!;
  final moment = definition.timelines[role]!.moment(
    seconds,
    definition.seeds.host,
  );
  return HostPose.at(moment.action, moment.phase);
}

/// A short out-and-back station greeting; never changes the approved joints.
Offset germanyHostShift(
  GermanyPreset preset,
  SceneRole role,
  double seconds,
  Size size,
) {
  _checkTime(seconds);
  if (role != SceneRole.ambient || preset == GermanyPreset.montage) {
    return Offset.zero;
  }
  final t = seconds % 60;
  return t >= 4 && t < 12
      ? Offset(-size.width * .035 * math.sin((t - 4) / 8 * math.pi), 0)
      : Offset.zero;
}

/// The whole train, including its rear platform, is outside at both ends.
double germanyTrainX(double seconds) {
  _checkTime(seconds);
  return -.45 + 1.90 * ((seconds % 60) / 60);
}

/// Rig-v1 boot sole is at local y~86. Carriage deck starts at y=-14.
/// Derive its offset in rig units so portrait and split screen never float.
Offset germanyPlatformOrigin(Size size) => Offset(
  size.width * .80,
  size.height * .78 + size.shortestSide / 1050 * 100,
);
