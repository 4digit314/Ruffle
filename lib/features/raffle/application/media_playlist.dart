import 'dart:math';

/// Playlist ordering is independent of the secure winner-draw random source.
enum MediaSelectionMode { single, ordered, random }

/// Selects references only; loading, decoding and playback belong to the
/// platform media bridge. Duplicate references never repeat consecutively in
/// random mode when another distinct reference is available.
final class MediaPlaylist<T> {
  MediaPlaylist(
    List<T> entries, {
    required this.mode,
    required this.identity,
    int Function(int)? sample,
  }) : entries = List<T>.unmodifiable(entries),
       _sample = sample ?? Random().nextInt {
    if (entries.isEmpty) throw ArgumentError('Playlist must not be empty');
  }
  final List<T> entries;
  final MediaSelectionMode mode;
  final Object Function(T) identity;
  final int Function(int) _sample;
  int? _position;

  T? get current => _position == null ? null : entries[_position!];

  T advance() {
    final previous = _position;
    if (previous == null) {
      _position = mode == MediaSelectionMode.random
          ? _choose(entries.length)
          : 0;
    } else if (mode == MediaSelectionMode.ordered) {
      _position = (previous + 1) % entries.length;
    } else if (mode == MediaSelectionMode.random) {
      final key = identity(entries[previous]);
      final alternatives = <int>[
        for (var i = 0; i < entries.length; i++)
          if (identity(entries[i]) != key) i,
      ];
      if (alternatives.isNotEmpty) {
        _position = alternatives[_choose(alternatives.length)];
      }
    }
    return entries[_position!];
  }

  int _choose(int maximum) {
    final result = _sample(maximum);
    if (result < 0 || result >= maximum) {
      throw StateError('Invalid media selection');
    }
    return result;
  }
}
