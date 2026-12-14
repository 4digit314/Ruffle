import 'package:flutter/foundation.dart';

import '../features/raffle/application/playback_sources.dart';
import '../features/raffle/application/request_id.dart';
import 'media_api.g.dart';

/// One Android player and one opaque, lease-bound media source per screen.
final class MediaPlayback extends ChangeNotifier implements MediaBytesApi {
  MediaPlayback({MediaHostApi? host}) : _host = host ?? MediaHostApi() {
    MediaBytesApi.setUp(this);
  }
  final MediaHostApi _host;
  PlaybackSource? _source;
  String? _handle;
  bool _disposed = false;
  String _state = 'idle';
  bool _hasRenderedFrame = false;
  String get playbackState => _state;
  bool get hasRenderedFrame => _hasRenderedFrame;

  Future<void> play(PlaybackSource source) async {
    if (_disposed || _source != null) {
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
    if (_disposed || source == null || positionMs < 0) {
      throw StateError('Media player unavailable');
    }
    final handle = _handle!;
    final generation = source.invalidate();
    try {
      await _host.seek(positionMs, generation);
    } catch (_) {
      await state(handle, 'error');
      rethrow;
    }
  }

  Future<void> stop() async {
    final source = _source;
    _source = null;
    _handle = null;
    _hasRenderedFrame = false;
    source?.close();
    try {
      await _host.stop();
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
      _host.stop().catchError((Object _) {});
    }
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _source?.close();
    _source = null;
    _handle = null;
    MediaBytesApi.setUp(null);
    _host.stop().catchError((Object _) {});
    super.dispose();
  }
}
