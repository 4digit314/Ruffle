import 'theme_library.dart';

enum BundledMediaKind { image, animation, video, sound }

final class BundledMedia {
  const BundledMedia(this.key, this.title, this.kind, this.asset);
  final String key, title;
  final BundledMediaKind kind;
  final String? asset;
  static final List<BundledMedia> catalog = List.unmodifiable([
    BundledMedia(
      'ruffle.winter.v1.evening',
      'Winter · snowy evening',
      BundledMediaKind.animation,
      null,
    ),
    BundledMedia(
      'ruffle.winter.v1.blue-hour',
      'Winter · blue hour',
      BundledMediaKind.animation,
      null,
    ),
    BundledMedia(
      'ruffle.winter.v1.quiet-night',
      'Winter · quiet night',
      BundledMediaKind.animation,
      null,
    ),
    BundledMedia(
      'ruffle.winter',
      'Winter glow',
      BundledMediaKind.animation,
      null,
    ),
    BundledMedia(
      'ruffle.still',
      'Midnight glow',
      BundledMediaKind.image,
      'assets/media/still.png',
    ),
    BundledMedia(
      'ruffle.motion',
      'Slow orbit',
      BundledMediaKind.animation,
      null,
    ),
    BundledMedia(
      'ruffle.drift',
      'Blue drift',
      BundledMediaKind.video,
      'assets/media/drift.mp4',
    ),
    BundledMedia(
      'ruffle.aurora',
      'Soft aurora',
      BundledMediaKind.video,
      'assets/media/aurora.mp4',
    ),
    BundledMedia(
      'ruffle.celebration',
      'Three-note celebration',
      BundledMediaKind.sound,
      'assets/media/celebration.wav',
    ),
    for (final entry in ThemeLibrary.entries)
      if (entry.family != ThemeFamily.winter)
        BundledMedia(entry.key, entry.title, BundledMediaKind.animation, null),
  ]);
  static BundledMedia? lookup(String? key) {
    for (final item in catalog) {
      if (item.key == key) return item;
    }
    return null;
  }

  static bool isBackground(String? key) {
    final item = lookup(key);
    return item != null && item.kind != BundledMediaKind.sound;
  }
}
