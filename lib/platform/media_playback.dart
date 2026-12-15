import 'package:flutter/foundation.dart';

import '../features/raffle/application/playback_sources.dart';
import '../features/raffle/application/request_id.dart';
import 'media_api.g.dart';

/// One Android player and one opaque, lease-bound media source per screen.
final class MediaPlayback extends ChangeNotifier implements MediaBytesApi {
  MediaPlayback({MediaHostApi? host}) : _host = host ?? MediaHostApi() {
    _owner?._retire();
    _owner = this;
    MediaBytesApi.setUp(this);
  }
  static MediaPlayback? _owner;
  final MediaHostApi _host;
  PlaybackSource? _source;
  String? _handle;
  int _bundledGeneration = 0;
  bool _disposed = false;
  String _state = 'idle';
  bool _hasRenderedFrame = false;
  String get playbackState => _state;
  bool get hasRenderedFrame => _hasRenderedFrame;
  Future<void> pause() async {
    await _command('pause');
  }

  Future<int> position() => _command('position');
  Future<int> _command(String operation, {int value = 0, int generation = 0}) {
    if (_disposed || _handle == null) {
      throw StateError('Media session unavailable');
    }
    return _host.command(_handle!, operation, value, generation);
  }

  Future<void> configure({required bool loop, required bool crop}) =>
      _host.configure(loop, crop);

  Future<void> playBundled(String key) async {
    if (_disposed || _handle != null) {
      throw StateError('Media player unavailable');
    }
    final handle = newRequestId();
    _handle = handle;
    _bundledGeneration = 0;
    _state = 'loading';
    _hasRenderedFrame = false;
    notifyListeners();
    try {
      await _host.playBundled(handle, key);
    } catch (_) {
      await state(handle, 'error');
      rethrow;
    }
  }

  Future<void> play(PlaybackSource source) async {
    if (_disposed || _handle != null) {
      source.close();
      throw StateError('Media player unavailable');
    }
    final handle = newRequestId();
    _source = source;
    _handle = handle;
    _state = 'loading';
    _hasRenderedFrame = false;
    notifyListeners();
    try {
      await _host.play(handle, source.byteLength, source.generation);
      if (_disposed || _handle != handle) throw StateError('Playback stopped');
    } catch (_) {
      if (_handle == handle) {
        _source = null;
        _handle = null;
        _hasRenderedFrame = false;
        source.close();
        if (!_disposed) {
          _state = 'error';
          notifyListeners();
        }
      }
      rethrow;
    }
  }

  Future<void> seek(int positionMs) async {
    final source = _source;
    if (_disposed || _handle == null || positionMs < 0) {
      throw StateError('Media player unavailable');
    }
    final handle = _handle!;
    final generation = source?.invalidate() ?? ++_bundledGeneration;
    try {
      await _command('seek', value: positionMs, generation: generation);
    } catch (_) {
      await state(handle, 'error');
      rethrow;
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    final source = _source;
    final handle = _handle;
    _source = null;
    _handle = null;
    _hasRenderedFrame = false;
    source?.close();
    try {
      if (handle != null) await _host.command(handle, 'stop', 0, 0);
    } finally {
      if (!_disposed) {
        _state = 'idle';
        notifyListeners();
      }
    }
  }

  @override
  Future<Uint8List> read(
    String handle,
    int generation,
    int offset,
    int length,
  ) async {
    final source = _source;
    if (_disposed || source == null || handle != _handle) {
      throw StateError('Media session unavailable');
    }
    final result = await source.read(offset, length, generation: generation);
    if (_disposed || source != _source || handle != _handle) {
      throw StateError('Media session unavailable');
    }
    return result;
  }

  @override
  Future<void> state(String handle, String state) async {
    if (_disposed ||
        handle != _handle ||
        !{'ready', 'ended', 'error', 'frame'}.contains(state)) {
      return;
    }
    if (state == 'frame') {
      _hasRenderedFrame = true;
      notifyListeners();
      return;
    }
    if (state == 'error') {
      final source = _source;
      _source = null;
      _handle = null;
      _hasRenderedFrame = false;
      source?.close();
      _host.command(handle, 'stop', 0, 0).catchError((Object _) => 0);
    }
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    if (identical(_owner, this)) {
      _owner = null;
      MediaBytesApi.setUp(null);
      _retire();
    } else {
      _disposed = true;
      _source?.close();
    }
    super.dispose();
  }

  void _retire() {
    if (_disposed) return;
    _disposed = true;
    final handle = _handle;
    _source?.close();
    _source = null;
    _handle = null;
    if (handle != null) {
      _host.command(handle, 'stop', 0, 0).catchError((Object _) => 0);
    }
  }
}
