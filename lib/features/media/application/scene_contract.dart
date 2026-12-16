import 'dart:math' as math;
import 'dart:ui';

import 'host_motion.dart';

/// Bundled, compiled metadata only. Version changes never reinterpret saved keys.
enum SceneRole { ambient, intro, celebration, poster }

enum SceneAnchor { host, ground, sky, doorway, vehicle, partner }

enum SceneSpace { viewport, artwork }

enum SceneLighting { evening, blueHour, night }

/// Exactly one optional Android effect view; scenery, host and UI stay Flutter.
/// iOS/native failure uses Flutter effects, reduced motion uses the poster.
final class SceneRenderers {
  const SceneRenderers({
    this.nativeEffectLayers = 1,
    this.effectStepsPerSecond = 30,
  });
  final int nativeEffectLayers, effectStepsPerSecond;
  String get scenery => 'flutter';
  String get host => 'flutter';
  String get controlsAndWinner => 'flutter';
  String get androidEffects =>
      nativeEffectLayers == 1 ? 'compose-canvas' : 'flutter';
  String get fallbackEffects => 'flutter';
}

final class ScenePoint {
  const ScenePoint(this.x, this.y, this.space);
  final double x, y;
  final SceneSpace space;
  bool get valid =>
      x.isFinite && y.isFinite && x >= 0 && x <= 1 && y >= 0 && y <= 1;
}

/// Normalized viewport regions are advisory composition reservations, not UI bounds.
final class SceneRegion {
  const SceneRegion(this.left, this.top, this.right, this.bottom);
  final double left, top, right, bottom;
  bool get valid =>
      [left, top, right, bottom].every((v) => v.isFinite && v >= 0 && v <= 1) &&
      left < right &&
      top < bottom;
  bool overlaps(SceneRegion other) =>
      left < other.right &&
      right > other.left &&
      top < other.bottom &&
      bottom > other.top;
  Rect inViewport(Size size) => Rect.fromLTRB(
    left * size.width,
    top * size.height,
    right * size.width,
    bottom * size.height,
  );
}

final class SceneGeometry {
  SceneGeometry({
    required this.artworkSize,
    required this.camera,
    required Map<SceneAnchor, ScenePoint> anchors,
    required List<SceneRegion> quietRegions,
  }) : anchors = Map.unmodifiable(anchors),
       quietRegions = List.unmodifiable(quietRegions);
  final Size artworkSize;
  final ScenePoint camera;
  final Map<SceneAnchor, ScenePoint> anchors;
  final List<SceneRegion> quietRegions;
  double coverScale(Size viewport) => math.max(
    viewport.width / artworkSize.width,
    viewport.height / artworkSize.height,
  );
  Offset project(ScenePoint point, Size viewport) {
    if (point.space == SceneSpace.viewport) {
      return Offset(point.x * viewport.width, point.y * viewport.height);
    }
    final scale = coverScale(viewport);
    return Offset(
      (viewport.width - artworkSize.width * scale) * camera.x +
          point.x * artworkSize.width * scale,
      (viewport.height - artworkSize.height * scale) * camera.y +
          point.y * artworkSize.height * scale,
    );
  }
}

/// Independent, domain-separated visual streams; never accept raffle RNG/state.
final class SceneSeeds {
  const SceneSeeds({
    required this.weather,
    required this.host,
    required this.overlay,
  });
  final int weather, host, overlay;
}

final class SceneCue {
  const SceneCue(this.start, this.end, this.action, {this.alternate});
  final double start, end;
  final HostAction action;
  final HostAction? alternate;
}

final class SceneTimeline {
  SceneTimeline({
    required this.role,
    required this.seconds,
    List<SceneCue> cues = const [],
  }) : cues = List.unmodifiable(cues);
  final SceneRole role;
  final double seconds;
  final List<SceneCue> cues;
  ({HostAction action, double phase}) moment(double elapsed, int visualSeed) {
    if (!elapsed.isFinite || elapsed < 0) {
      throw ArgumentError.value(elapsed, 'elapsed');
    }
    final t = role == SceneRole.ambient
        ? elapsed % seconds
        : elapsed.clamp(0.0, seconds);
    for (final cue in cues) {
      if (t >= cue.start &&
          (t < cue.end || (t == seconds && cue.end == seconds))) {
        return (
          action: visualSeed.isOdd && cue.alternate != null
              ? cue.alternate!
              : cue.action,
          phase: (t - cue.start) / (cue.end - cue.start),
        );
      }
    }
    return (action: HostAction.idle, phase: (t % 4) / 4);
  }
}

final class ScenePreset {
  ScenePreset({
    required this.key,
    required this.sourceRevision,
    required this.rigVersion,
    required this.skin,
    required this.seeds,
    required Map<String, int> palette,
    required this.geometry,
    required Map<SceneRole, SceneTimeline> timelines,
    required this.lighting,
    required this.snowAllowed,
    required this.particles,
    required this.compressedArtworkBytes,
    required this.provenance,
    this.renderers = const SceneRenderers(),
  }) : palette = Map.unmodifiable(palette),
       timelines = Map.unmodifiable(timelines);
  final String key, sourceRevision, provenance;
  final int rigVersion, particles, compressedArtworkBytes;
  final HostSkin skin;
  final SceneSeeds seeds;
  final Map<String, int> palette;
  final SceneGeometry geometry;
  final Map<SceneRole, SceneTimeline> timelines;
  final SceneLighting lighting;
  final bool snowAllowed;
  final SceneRenderers renderers;

  List<String> validate() {
    final errors = <String>[];
    if (renderers.nativeEffectLayers < 0 ||
        renderers.nativeEffectLayers > 1 ||
        renderers.effectStepsPerSecond < 1 ||
        renderers.effectStepsPerSecond > 30) {
      errors.add('renderer budget');
    }
    if (!RegExp(r'^ruffle\.[a-z0-9.-]+\.v1\.[a-z0-9-]+$').hasMatch(key)) {
      errors.add('preset key/version');
    }
    if (rigVersion != 1) errors.add('unsupported rig');
    if (sourceRevision.isEmpty || provenance.isEmpty) {
      errors.add('source/provenance');
    }
    if (compressedArtworkBytes < 0 ||
        compressedArtworkBytes > 5 * 1024 * 1024) {
      errors.add('artwork budget');
    }
    if (particles < 0 || particles > 160 || (!snowAllowed && particles != 0)) {
      errors.add('particle budget');
    }
    if (palette.isEmpty || palette.values.any((c) => c < 0 || c > 0xffffffff)) {
      errors.add('palette');
    }
    if ([
      seeds.weather,
      seeds.host,
      seeds.overlay,
    ].any((s) => s < 0 || s > 0x7fffffff)) {
      errors.add('visual seeds');
    }
    final g = geometry;
    if (!g.artworkSize.width.isFinite ||
        !g.artworkSize.height.isFinite ||
        g.artworkSize.width <= 0 ||
        g.artworkSize.height <= 0 ||
        !g.camera.valid ||
        g.camera.space != SceneSpace.artwork) {
      errors.add('camera/artwork');
    }
    if (![
          SceneAnchor.host,
          SceneAnchor.ground,
          SceneAnchor.sky,
        ].every(g.anchors.containsKey) ||
        g.anchors.values.any((a) => !a.valid)) {
      errors.add('anchors');
    }
    if (g.quietRegions.isEmpty || g.quietRegions.any((r) => !r.valid)) {
      errors.add('safe regions');
    }
    for (final role in SceneRole.values) {
      final t = timelines[role];
      if (t == null || t.role != role) {
        errors.add('missing timeline ${role.name}');
        continue;
      }
      final range = switch (role) {
        SceneRole.ambient => (20.0, 60.0),
        SceneRole.intro => (6.0, 10.0),
        SceneRole.celebration => (2.0, 4.0),
        SceneRole.poster => (0.0, 0.0),
      };
      if (!t.seconds.isFinite || t.seconds < range.$1 || t.seconds > range.$2) {
        errors.add('duration ${role.name}');
      }
      var end = 0.0;
      for (final cue in t.cues) {
        if (!cue.start.isFinite ||
            !cue.end.isFinite ||
            cue.start < end ||
            cue.start < 0 ||
            cue.end <= cue.start ||
            cue.end > t.seconds) {
          errors.add('cue ${role.name}');
        }
        end = cue.end;
      }
    }
    return List.unmodifiable(errors);
  }
}

/// An overlay contributes props/effects, never a second host or business text.
final class SceneOverlay {
  SceneOverlay({
    required this.key,
    required Set<SceneAnchor> requiredAnchors,
    required Set<SceneLighting> lighting,
    required Set<HostAction> activities,
    required List<SceneRegion> occupiedRegions,
    this.particles = 0,
    this.usesSnow = false,
    this.rigVersion = 1,
    this.compressedArtworkBytes = 0,
    Set<String> requiredPalette = const {},
  }) : requiredAnchors = Set.unmodifiable(requiredAnchors),
       requiredPalette = Set.unmodifiable(requiredPalette),
       lighting = Set.unmodifiable(lighting),
       activities = Set.unmodifiable(activities),
       occupiedRegions = List.unmodifiable(occupiedRegions);
  final String key;
  final Set<SceneAnchor> requiredAnchors;
  final Set<SceneLighting> lighting;
  final Set<HostAction> activities;
  final List<SceneRegion> occupiedRegions;
  final int particles, rigVersion, compressedArtworkBytes;
  final bool usesSnow;
  final Set<String> requiredPalette;

  List<String> incompatibilities(ScenePreset base, {Size? viewport}) {
    final errors = [...base.validate()];
    if (!RegExp(r'^ruffle\.[a-z0-9.-]+\.v1\.[a-z0-9-]+$').hasMatch(key)) {
      errors.add('overlay key/version');
    }
    if (rigVersion != base.rigVersion) errors.add('overlay rig');
    if (!lighting.contains(base.lighting)) errors.add('overlay lighting');
    if (!requiredPalette.every(base.palette.containsKey)) {
      errors.add('overlay palette');
    }
    if (usesSnow && !base.snowAllowed) errors.add('snow disallowed');
    if (particles < 0 || base.particles + particles > 160) {
      errors.add('combined particle budget');
    }
    if (compressedArtworkBytes < 0 ||
        base.compressedArtworkBytes + compressedArtworkBytes >
            5 * 1024 * 1024) {
      errors.add('combined artwork budget');
    }
    // Every composition retains the base host, even for an effect-only overlay.
    final needed = {SceneAnchor.host, ...requiredAnchors};
    for (final action in activities) {
      switch (action) {
        case HostAction.enterDoor || HostAction.exitDoor:
          needed.add(SceneAnchor.doorway);
        case HostAction.enterVehicle || HostAction.exitVehicle:
          needed.add(SceneAnchor.vehicle);
        case HostAction.handshake:
          needed.add(SceneAnchor.partner);
        default:
          break;
      }
    }
    if (!needed.every(base.geometry.anchors.containsKey)) {
      errors.add('missing overlay anchors');
    }
    if (viewport != null) {
      if (!viewport.width.isFinite ||
          !viewport.height.isFinite ||
          viewport.width <= 0 ||
          viewport.height <= 0) {
        errors.add('invalid viewport');
      } else {
        for (final anchor in needed) {
          final point = base.geometry.anchors[anchor];
          if (point != null &&
              !(Offset.zero & viewport).contains(
                base.geometry.project(point, viewport),
              )) {
            errors.add('cropped overlay anchor ${anchor.name}');
          }
        }
      }
    }
    if (occupiedRegions.any(
      (r) => !r.valid || base.geometry.quietRegions.any(r.overlaps),
    )) {
      errors.add('overlay obscures safe region');
    }
    return List.unmodifiable(errors);
  }
}
