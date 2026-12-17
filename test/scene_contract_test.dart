import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/media/application/host_motion.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';

void main() {
  test('frozen preset skins and lighting have explicit stable identities', () {
    final expected = {
      WinterPreset.evening: (HostSkin.inkWash, SceneLighting.evening),
      WinterPreset.blueHour: (HostSkin.penInk, SceneLighting.blueHour),
      WinterPreset.quietNight: (HostSkin.pencilWash, SceneLighting.night),
    };
    for (final entry in expected.entries) {
      final preset = winterScenePreset(entry.key);
      expect((preset.skin, preset.lighting), entry.value);
    }
  });
  test(
    'all accepted keys have complete v1 metadata and immutable collections',
    () {
      for (final preset in WinterPreset.values) {
        final scene = winterScenePreset(preset);
        expect(scene.validate(), isEmpty);
        expect(scene.key, preset.key);
        expect(scene.seeds.weather, preset.seed);
        expect(scene.seeds.host, preset.seed);
        expect(scene.palette['sky'], preset.sky);
        expect(scene.particles, preset.density);
        expect(() => scene.palette.clear(), throwsUnsupportedError);
        expect(() => scene.geometry.anchors.clear(), throwsUnsupportedError);
        expect(() => scene.timelines.clear(), throwsUnsupportedError);
        expect(
          () => winterAmbientTimeline.cues.clear(),
          throwsUnsupportedError,
        );
      }
    },
  );
  test(
    'shared story preserves approved ambient timings for an eight-hour session',
    () {
      for (final seed in [314, 271, 161]) {
        for (var frame = 0; frame < 1800; frame++) {
          final t = frame / 30;
          final expected = t >= 12 && t < 18
              ? (action: HostAction.wave, phase: (t - 12) / 6)
              : t >= 36 && t < 44
              ? (
                  action: seed.isEven ? HostAction.gift : HostAction.wave,
                  phase: (t - 36) / 8,
                )
              : (action: HostAction.idle, phase: (t % 4) / 4);
          expect(winterAmbientTimeline.moment(t, seed), expected);
          final later = winterAmbientTimeline.moment(t + 28800, seed);
          expect(later.action, expected.action);
          expect(later.phase, closeTo(expected.phase, 1e-10));
        }
      }
      expect(winterIntroTimeline.moment(100, 1).phase, 1);
      expect(winterCelebrationTimeline.moment(100, 1).phase, 1);
      expect(winterPosterTimeline.moment(0, 1).action, HostAction.idle);
      expect(
        () => winterAmbientTimeline.moment(double.nan, 1),
        throwsArgumentError,
      );
      expect(
        winterScenePose(seconds: 0, visualSeed: 1, poster: true).opacity,
        1,
      );
      expect(
        winterScenePose(
          seconds: 15,
          visualSeed: 1,
          celebrationProgress: .5,
        ).holdingGift,
        isTrue,
      );
    },
  );
  test(
    'shared finite role poses preserve approved endpoints and precedence',
    () {
      for (var step = 0; step <= 180; step++) {
        final progress = step / 180;
        final arrival = winterScenePose(
          seconds: 40,
          visualSeed: 314,
          introProgress: progress,
        );
        final expectedArrival = HostPose.at(HostAction.exitDoor, progress);
        expect(arrival.view, expectedArrival.view);
        expect(arrival.x, closeTo(expectedArrival.x, 1e-10));
        expect(arrival.opacity, closeTo(expectedArrival.opacity, 1e-10));
        final gift = winterScenePose(
          seconds: 15,
          visualSeed: 314,
          introProgress: 0,
          celebrationProgress: progress,
        );
        final expectedGift = HostPose.at(HostAction.gift, progress);
        expect(gift.holdingGift, isTrue);
        expect(gift.leftElbow, closeTo(expectedGift.leftElbow, 1e-10));
        expect(gift.rightShoulder, closeTo(expectedGift.rightShoulder, 1e-10));
      }
      final poster = winterScenePose(
        seconds: 15,
        visualSeed: 314,
        introProgress: 0,
        celebrationProgress: .5,
        poster: true,
      );
      expect(poster.opacity, 1);
      expect(poster.holdingGift, isFalse);
      expect(poster.view, HostView.threeQuarter);
    },
  );
  test(
    'cover crop and viewport host remain stable at representative tablet sizes',
    () {
      for (final size in [
        const Size(1280, 800),
        const Size(800, 1280),
        const Size(640, 800),
      ]) {
        final scale = winterGeometry.coverScale(size);
        expect(1920 * scale, greaterThanOrEqualTo(size.width));
        expect(1080 * scale, greaterThanOrEqualTo(size.height));
        final host = winterGeometry.project(
          winterGeometry.anchors[SceneAnchor.host]!,
          size,
        );
        expect(host, Offset(size.width * .82, size.height * .78));
        final rigScale = size.shortestSide / 1050;
        // Conservative rig/layer bounds, including arrival x and raised hand.
        final bounds = Rect.fromLTRB(
          host.dx - 150 * rigScale,
          host.dy - 180 * rigScale,
          host.dx + 150 * rigScale,
          host.dy + 110 * rigScale,
        );
        expect((Offset.zero & size).contains(bounds.topLeft), isTrue);
        expect((Offset.zero & size).contains(bounds.bottomRight), isTrue);
      }
    },
  );
  SceneOverlay overlay({
    int particles = 40,
    Set<HostAction> activities = const {HostAction.gift},
    Set<SceneLighting>? lighting,
    List<SceneRegion> occupied = const [SceneRegion(.72, .1, .95, .4)],
    int rigVersion = 1,
    int bytes = 0,
  }) => SceneOverlay(
    key: 'ruffle.test-overlay.v1.lights',
    requiredAnchors: {SceneAnchor.ground},
    lighting: lighting ?? SceneLighting.values.toSet(),
    activities: activities,
    occupiedRegions: occupied,
    particles: particles,
    usesSnow: true,
    rigVersion: rigVersion,
    compressedArtworkBytes: bytes,
  );
  test(
    'overlay compatibility shares budgets, requires context and protects UI',
    () {
      final base = winterScenePreset(WinterPreset.evening);
      expect(overlay().incompatibilities(base), isEmpty);
      expect(
        overlay(particles: 41).incompatibilities(base),
        contains('combined particle budget'),
      );
      expect(
        overlay(activities: {HostAction.enterVehicle}).incompatibilities(base),
        contains('missing overlay anchors'),
      );
      expect(
        overlay(activities: {HostAction.handshake}).incompatibilities(base),
        contains('missing overlay anchors'),
      );
      expect(
        overlay(lighting: {SceneLighting.night}).incompatibilities(base),
        contains('overlay lighting'),
      );
      expect(
        overlay(occupied: [const SceneRegion(.1, .1, .3, .3)])
            .incompatibilities(base),
        contains('overlay obscures safe region'),
      );
      expect(
        overlay(occupied: [const SceneRegion(double.nan, 0, 1, 1)])
            .incompatibilities(base),
        contains('overlay obscures safe region'),
      );
      expect(
        overlay(rigVersion: 2).incompatibilities(base),
        contains('overlay rig'),
      );
      expect(
        overlay(bytes: 5 * 1024 * 1024 + 1).incompatibilities(base),
        contains('combined artwork budget'),
      );
      final door = overlay(activities: {HostAction.enterDoor});
      expect(
        door.incompatibilities(base, viewport: const Size(1280, 800)),
        isEmpty,
      );
      expect(
        door.incompatibilities(base, viewport: const Size(800, 1280)),
        isEmpty,
      );
      expect(
        door.incompatibilities(base, viewport: const Size(320, 1280)),
        contains('cropped overlay anchor doorway'),
      );
      expect(
        door.incompatibilities(base, viewport: Size.zero),
        contains('invalid viewport'),
      );
      final missingPalette = SceneOverlay(
        key: 'ruffle.test.v1.palette',
        requiredAnchors: {},
        lighting: SceneLighting.values.toSet(),
        activities: {},
        occupiedRegions: [],
        requiredPalette: {'unknown-pigment'},
      );
      expect(
        missingPalette.incompatibilities(base),
        contains('overlay palette'),
      );
    },
  );
  test(
    'every overlay checks host visibility even without a contextual activity',
    () {
      final original = winterScenePreset(WinterPreset.evening);
      final croppedHost = ScenePreset(
        key: original.key,
        sourceRevision: original.sourceRevision,
        rigVersion: original.rigVersion,
        skin: original.skin,
        seeds: original.seeds,
        palette: original.palette,
        geometry: SceneGeometry(
          artworkSize: original.geometry.artworkSize,
          camera: original.geometry.camera,
          anchors: {
            ...original.geometry.anchors,
            SceneAnchor.host: const ScenePoint(.1, .78, SceneSpace.artwork),
          },
          quietRegions: original.geometry.quietRegions,
        ),
        timelines: original.timelines,
        lighting: original.lighting,
        snowAllowed: original.snowAllowed,
        particles: original.particles,
        compressedArtworkBytes: original.compressedArtworkBytes,
        provenance: original.provenance,
      );
      expect(croppedHost.validate(), isEmpty);
      final lights = overlay();
      expect(
        lights.incompatibilities(croppedHost, viewport: const Size(800, 1280)),
        contains('cropped overlay anchor host'),
      );
      expect(
        lights.incompatibilities(original, viewport: const Size(800, 1280)),
        isEmpty,
      );
    },
  );
  test(
    'reject malformed or future-version presets before catalogue registration',
    () {
      final original = winterScenePreset(WinterPreset.evening);
      final bad = ScenePreset(
        key: 'ruffle.winter.v2.evening',
        sourceRevision: '',
        rigVersion: 2,
        skin: original.skin,
        seeds: const SceneSeeds(weather: -1, host: 0, overlay: 0),
        palette: {'bad': -1},
        geometry: SceneGeometry(
          artworkSize: Size.zero,
          camera: const ScenePoint(double.nan, 0, SceneSpace.artwork),
          anchors: {},
          quietRegions: [],
        ),
        timelines: {},
        lighting: original.lighting,
        snowAllowed: false,
        particles: 161,
        compressedArtworkBytes: -1,
        provenance: '',
        renderers: const SceneRenderers(
          nativeEffectLayers: 2,
          effectStepsPerSecond: 60,
        ),
      );
      expect(
        bad.validate(),
        containsAll([
          'preset key/version',
          'renderer budget',
          'unsupported rig',
          'source/provenance',
          'artwork budget',
          'particle budget',
          'palette',
          'visual seeds',
          'camera/artwork',
          'anchors',
          'safe regions',
          'missing timeline ambient',
        ]),
      );
      final badTimeline = ScenePreset(
        key: original.key,
        sourceRevision: original.sourceRevision,
        rigVersion: 1,
        skin: original.skin,
        seeds: original.seeds,
        palette: original.palette,
        geometry: original.geometry,
        timelines: {
          ...original.timelines,
          SceneRole.intro: SceneTimeline(
            role: SceneRole.intro,
            seconds: 5,
            cues: [
              const SceneCue(0, 4, HostAction.wave),
              const SceneCue(3, 6, HostAction.gift),
            ],
          ),
        },
        lighting: original.lighting,
        snowAllowed: true,
        particles: 0,
        compressedArtworkBytes: 0,
        provenance: original.provenance,
      );
      expect(
        badTimeline.validate(),
        containsAll(['duration intro', 'cue intro']),
      );
    },
  );
}
