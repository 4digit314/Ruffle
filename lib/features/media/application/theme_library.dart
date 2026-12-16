import 'scene_contract.dart';
import 'winter_theme.dart';
import 'winter_scene_contract.dart';
import 'christmas_theme.dart';
import 'britain_theme.dart';
import 'estonia_theme.dart';
import 'denmark_theme.dart';
import 'france_theme.dart';
import 'germany_theme.dart';
import 'christmas_location_theme.dart';

/// Packaging metadata only; the frozen scene schema and authored keys stay intact.
enum ThemeFamily {
  winter('Winter'),
  christmas('Christmas'),
  britain('London / Britain'),
  estonia('Tallinn / Estonia'),
  denmark('Copenhagen / Denmark'),
  france('France'),
  germany('Germany'),
  christmasLocations('Christmas with locations');

  const ThemeFamily(this.label);
  final String label;
}

enum ThemeLight {
  daylight('Daylight', 'daylight'),
  sunset('Sunset', 'sunset'),
  earlyEvening('Early evening', 'early-evening'),
  lateEvening('Late evening', 'late-evening');

  const ThemeLight(this.label, this.suffix);
  final String label, suffix;
}

/// Private construction keeps family/typed selection/definition aligned.
final class ThemeEntry {
  const ThemeEntry._(
    this.family,
    this.selection,
    this.definition,
    this.baseTitle,
    this.light,
    this.defaultLight,
  );
  final ThemeFamily family;
  final Enum selection;
  final ScenePreset definition;
  final String baseTitle;
  final ThemeLight? light, defaultLight;
  String get baseKey => definition.key;
  bool get isDefault => light == defaultLight;
  String get key => isDefault ? baseKey : '$baseKey.lighting-${light!.suffix}';
  String get title =>
      light == null ? baseTitle : '$baseTitle · ${light!.label}';
  String get thumbnail => 'assets/themes/posters/$key.png';
  // Winter's authored definition contains two human-readable document references.
  // Packaging exposes its actual redistribution manifest as a single file path.
  String get provenance => family == ThemeFamily.winter
      ? 'Research/Art/M8/winter-v1-provenance.json'
      : definition.provenance;
}

abstract final class ThemeLibrary {
  static const version = 1;
  static final List<ThemeEntry> entries = List.unmodifiable([
    for (final p in WinterPreset.values)
      ThemeEntry._(
        ThemeFamily.winter,
        p,
        winterScenePreset(p),
        p.title,
        null,
        null,
      ),
    for (final p in ChristmasPreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.christmas,
          p,
          christmasContent[p]!,
          p.title,
          light,
          ThemeLight.lateEvening,
        ),
    for (final p in BritainPreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.britain,
          p,
          britainContent[p]!,
          p.title,
          light,
          ThemeLight.daylight,
        ),
    for (final p in EstoniaPreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.estonia,
          p,
          estoniaContent[p]!,
          p.title,
          light,
          ThemeLight.daylight,
        ),
    for (final p in DenmarkPreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.denmark,
          p,
          denmarkContent[p]!,
          p.title,
          light,
          ThemeLight.daylight,
        ),
    for (final p in FrancePreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.france,
          p,
          franceContent[p]!,
          p.title,
          light,
          ThemeLight.daylight,
        ),
    for (final p in GermanyPreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.germany,
          p,
          germanyContent[p]!,
          p.title,
          light,
          ThemeLight.daylight,
        ),
    for (final p in ChristmasLocationPreset.values)
      for (final light in ThemeLight.values)
        ThemeEntry._(
          ThemeFamily.christmasLocations,
          p,
          christmasLocationContent[p]!,
          p.title,
          light,
          ThemeLight.earlyEvening,
        ),
  ]);
  static final Map<String, ThemeEntry> _byKey = Map.unmodifiable({
    for (final entry in entries) entry.key: entry,
  });
  static ThemeEntry? lookup(String? key) => _byKey[key];
  static final List<ThemeEntry> defaults = List.unmodifiable(
    entries.where((entry) => entry.isDefault),
  );
}
