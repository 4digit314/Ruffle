import 'media_playlist.dart';

/// Persisted, validated presentation choices. Old snapshots use these defaults.
final class PresentationOptions {
  const PresentationOptions({
    this.mode = MediaSelectionMode.single,
    this.dwellMs = 10000,
    this.crop = true,
    this.reducedMotion = false,
    this.counterCorner = 'topRight',
    this.landscape = true,
    this.sound = true,
    this.bluetoothReminder = true,
  });
  final MediaSelectionMode mode;
  final int dwellMs;
  final bool crop, reducedMotion, landscape, sound, bluetoothReminder;
  final String counterCorner;
  factory PresentationOptions.fromJson(Map<String, dynamic> json) {
    bool flag(String name, bool fallback) {
      final value = json[name] ?? fallback;
      if (value is! bool) throw FormatException('Invalid $name');
      return value;
    }

    final mode = json['mediaMode'] ?? 'single';
    final dwell = json['dwellMs'] ?? 10000;
    final corner = json['counterCorner'] ?? 'topRight';
    if (mode is! String ||
        !MediaSelectionMode.values.any((value) => value.name == mode) ||
        dwell is! int ||
        dwell < 3000 ||
        dwell > 60000 ||
        !{
          'topLeft',
          'topRight',
          'bottomLeft',
          'bottomRight',
        }.contains(corner)) {
      throw const FormatException('Invalid presentation options');
    }
    return PresentationOptions(
      mode: MediaSelectionMode.values.byName(mode),
      dwellMs: dwell,
      crop: flag('crop', true),
      reducedMotion: flag('reducedMotion', false),
      counterCorner: corner as String,
      landscape: flag('landscape', true),
      sound: flag('sound', true),
      bluetoothReminder: flag('bluetoothReminder', true),
    );
  }
  Map<String, dynamic> toJson() => {
    'mediaMode': mode.name,
    'dwellMs': dwellMs,
    'crop': crop,
    'reducedMotion': reducedMotion,
    'counterCorner': counterCorner,
    'landscape': landscape,
    'sound': sound,
    'bluetoothReminder': bluetoothReminder,
  };
}
