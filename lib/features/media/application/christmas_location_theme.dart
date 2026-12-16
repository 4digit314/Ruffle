import 'dart:ui';

import 'host_motion.dart';
import 'scene_contract.dart';
import 'britain_theme.dart';
import 'estonia_theme.dart';
import 'denmark_theme.dart';
import 'france_theme.dart';
import 'germany_theme.dart';

/// Exactly five compiled representative compositions; no Cartesian product.
enum ChristmasLocationPreset {
  london('london', 'Christmas · London / Tower Bridge', 5301),
  tallinn('tallinn', 'Christmas · Tallinn / Raekoja plats', 5302),
  copenhagen('copenhagen', 'Christmas · Copenhagen / Nyhavn', 5303),
  france('france', 'Christmas · France / Loire château', 5304),
  germany('germany', 'Christmas · Germany / Munich', 5305);

  const ChristmasLocationPreset(this.suffix, this.title, this.seed);
  final String suffix, title;
  final int seed;
  String get key => 'ruffle.christmas-locations.v1.$suffix';
  // Leave the approved Loire musician unobstructed.
  double get decorationOffset => this == france ? -.17 : 0;
  SceneRegion get treeRegion => this == france
      ? const SceneRegion(.37, .56, .53, .885)
      : festiveTreeRegion;
  SceneRegion get garlandRegion => this == france
      ? const SceneRegion(.29, .555, .535, .885)
      : festiveGarlandRegion;
  ScenePreset get base => switch (this) {
    london => britainContent[BritainPreset.towerBridge]!,
    tallinn => estoniaContent[EstoniaPreset.oldTown]!,
    copenhagen => denmarkContent[DenmarkPreset.nyhavn]!,
    france => franceContent[FrancePreset.loire]!,
    germany => germanyContent[GermanyPreset.munich]!,
  };
}

/// These match actual detailed props; the host and central/bottom UI stay clear.
const festiveTreeRegion = SceneRegion(.54, .56, .70, .885);
const festiveGarlandRegion = SceneRegion(.46, .555, .705, .885);
const festiveReflectionRegion = SceneRegion(.03, .76, .53, .865);

final Map<ChristmasLocationPreset, SceneOverlay>
christmasLocationOverlays = Map.unmodifiable({
  for (final preset in ChristmasLocationPreset.values)
    preset: SceneOverlay(
      key: 'ruffle.christmas-overlay.v1.${preset.suffix}',
      requiredAnchors: {SceneAnchor.host, SceneAnchor.ground, SceneAnchor.sky},
      requiredPalette: {'ink', 'paper', 'red', 'gold'},
      lighting: SceneLighting.values.toSet(),
      activities: {HostAction.wave, HostAction.gift},
      occupiedRegions: [
        preset.treeRegion,
        preset.garlandRegion,
        if (preset == ChristmasLocationPreset.london ||
            preset == ChristmasLocationPreset.copenhagen)
          festiveReflectionRegion,
      ],
      // All five approved bases disallow snow. Decorations add no particles.
      usesSnow: false,
      particles: 0,
      compressedArtworkBytes: 0,
    ),
});

final Map<ChristmasLocationPreset, ScenePreset> christmasLocationContent =
    Map.unmodifiable({
      for (final preset in ChristmasLocationPreset.values)
        preset: ScenePreset(
          key: preset.key,
          sourceRevision: 'christmas-location-overlay-original-v1',
          rigVersion: preset.base.rigVersion,
          skin: preset.base.skin,
          seeds: SceneSeeds(
            weather: preset.base.seeds.weather,
            host: preset.base.seeds.host,
            overlay: preset.seed ^ 0x584d,
          ),
          palette: preset.base.palette,
          geometry: preset.base.geometry,
          timelines: preset.base.timelines,
          lighting: preset.base.lighting,
          snowAllowed: preset.base.snowAllowed,
          particles: preset.base.particles,
          compressedArtworkBytes: preset.base.compressedArtworkBytes,
          provenance: 'Research/Art/M8/Christmas-locations-v1/provenance.json',
          renderers: preset.base.renderers,
        ),
    });

List<String> christmasLocationCompatibility(
  ChristmasLocationPreset preset,
  Size viewport,
) => christmasLocationOverlays[preset]!.incompatibilities(
  preset.base,
  viewport: viewport,
);
