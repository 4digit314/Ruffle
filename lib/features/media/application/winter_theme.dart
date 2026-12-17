import 'dart:math' as math;

/// Immutable bundled keys are snapshotted like other media; visual RNG is local.
enum WinterPreset {
  evening(
    'ruffle.winter.v1.evening',
    'Winter · snowy evening',
    314,
    120,
    0xff172c49,
  ),
  blueHour(
    'ruffle.winter.v1.blue-hour',
    'Winter · blue hour',
    271,
    80,
    0xff304c68,
  ),
  quietNight(
    'ruffle.winter.v1.quiet-night',
    'Winter · quiet night',
    161,
    48,
    0xff111c35,
  );

  const WinterPreset(this.key, this.title, this.seed, this.density, this.sky);
  final String key, title;
  final int seed, density, sky;
  static WinterPreset? lookup(String? key) {
    for (final preset in values) {
      if (preset.key == key) return preset;
    }
    return null;
  }
}

/// Unit coordinates make the effects cover every viewport without letterboxing.
final class WinterFlake {
  const WinterFlake(this.x, this.y, this.radius, this.turns);
  final double x, y, radius;
  final int turns;
  ({double x, double y}) position(double seconds) {
    final phase = (seconds % 60) / 60;
    return (
      x: (x + .012 * math.sin(phase * math.pi * 2 + y * 6)) % 1,
      y: (y + phase * turns) % 1,
    );
  }
}

List<WinterFlake> winterSnow(WinterPreset preset) {
  final random = math.Random(preset.seed);
  return List.unmodifiable(
    List.generate(
      preset.density,
      (_) => WinterFlake(
        random.nextDouble(),
        random.nextDouble(),
        1 + random.nextDouble() * 2,
        2 + random.nextInt(3),
      ),
    ),
  );
}
