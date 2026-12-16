import 'package:material_ui/material_ui.dart';

import '../application/theme_library.dart';
import '../application/winter_theme.dart';
import '../application/christmas_theme.dart';
import '../application/britain_theme.dart';
import '../application/estonia_theme.dart';
import '../application/denmark_theme.dart';
import '../application/france_theme.dart';
import '../application/germany_theme.dart';
import '../application/christmas_location_theme.dart';
import 'winter_scene.dart';
import 'christmas_scene.dart';
import 'britain_scene.dart';
import 'estonia_scene.dart';
import 'denmark_scene.dart';
import 'france_scene.dart';
import 'germany_scene.dart';
import 'christmas_location_scene.dart';

/// The application routes only exact, compiled and approved keys here.
class BundledThemeScene extends StatelessWidget {
  const BundledThemeScene({
    required this.entry,
    this.paused = false,
    this.revealing = false,
    this.reducedMotion = false,
    this.celebration = 0,
    super.key,
  });
  final ThemeEntry entry;
  final bool paused, revealing, reducedMotion;
  final int celebration;
  @override
  Widget build(BuildContext context) => switch (entry.family) {
    ThemeFamily.winter => WinterScene(
      key: ValueKey(entry.key),
      preset: entry.selection as WinterPreset,
      paused: paused || revealing,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.christmas => ChristmasScene(
      key: ValueKey(entry.key),
      preset: entry.selection as ChristmasPreset,
      timeOfDay: ChristmasTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.britain => BritainScene(
      key: ValueKey(entry.key),
      preset: entry.selection as BritainPreset,
      timeOfDay: BritainTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.estonia => EstoniaScene(
      key: ValueKey(entry.key),
      preset: entry.selection as EstoniaPreset,
      timeOfDay: EstoniaTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.denmark => DenmarkScene(
      key: ValueKey(entry.key),
      preset: entry.selection as DenmarkPreset,
      timeOfDay: DenmarkTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.france => FranceScene(
      key: ValueKey(entry.key),
      preset: entry.selection as FrancePreset,
      timeOfDay: FranceTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.germany => GermanyScene(
      key: ValueKey(entry.key),
      preset: entry.selection as GermanyPreset,
      timeOfDay: GermanyTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
    ThemeFamily.christmasLocations => ChristmasLocationScene(
      key: ValueKey(entry.key),
      preset: entry.selection as ChristmasLocationPreset,
      timeOfDay: ChristmasTimeOfDay.values.byName(entry.light!.name),
      revealing: revealing,
      paused: paused,
      reducedMotion: reducedMotion,
      celebration: celebration,
    ),
  };
}
