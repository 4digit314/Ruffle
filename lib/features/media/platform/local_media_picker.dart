import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/media_library.dart';

const _channel = MethodChannel('ruffle/media_import');

/// Survives the system picker/background/admin-unlock route transition.
final mediaSelectionProvider = ChangeNotifierProvider<MediaSelection>((ref) {
  final selection = MediaSelection();
  ref.onDispose(selection.disposeSelection);
  return selection;
});

final class MediaSelection extends ChangeNotifier {
  LocalMediaSource? source;
  bool choosing = false;
  String? error;
  bool _disposed = false;
  Future<void> choose() async {
    if (choosing || source != null) return;
    choosing = true;
    error = null;
    notifyListeners();
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('choose');
      if (result != null) {
        final picked = LocalMediaSource(result);
        if (_disposed) {
          await picked.close();
        } else {
          source = picked;
        }
      }
    } on PlatformException catch (exception) {
      error = exception.message ?? 'Cannot select local media';
    } finally {
      choosing = false;
      if (!_disposed) notifyListeners();
    }
  }

  void consumed() {
    source = null;
    error = null;
    if (!_disposed) notifyListeners();
  }

  Future<void> discard() async {
    final prior = source;
    source = null;
    await prior?.close();
    if (!_disposed) notifyListeners();
  }

  void disposeSelection() {
    _disposed = true;
    source?.close().catchError((Object _) {});
  }
}

final class LocalMediaSource implements MediaImportSource {
  static LocalMediaSource? _verifier;
  LocalMediaSource(this._metadata);
  final Map<String, Object?> _metadata;
  bool _closed = false;
  bool _verifying = false;
  int _outstanding = 0;
  @override
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int, int) read,
  ) async {
    if (_closed || _verifying || _verifier != null) {
      throw const MediaImportCancelled();
    }
    _verifying = true;
    _verifier = this;
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (call.method != 'readStored' ||
          _closed ||
          !_verifying ||
          _outstanding >= 4 ||
          args is! List ||
          args.length != 3 ||
          args[0] != _metadata['handle'] ||
          args[1] is! int ||
          args[2] is! int) {
        throw PlatformException(
          code: 'CANCELLED',
          message: 'Staged media read unavailable',
        );
      }
      _outstanding++;
      try {
        return await read(args[1] as int, args[2] as int);
      } finally {
        _outstanding--;
      }
    });
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('verify', {
        'handle': _metadata['handle'],
        'length': _metadata['byteLength'],
      });
      if (_closed || result == null) throw const MediaImportCancelled();
      return await LocalMediaSource(result).inspect();
    } finally {
      _verifying = false;
      if (identical(_verifier, this)) {
        _verifier = null;
        _channel.setMethodCallHandler(null);
      }
    }
  }

  @override
  Future<MediaDescription> inspect() async {
    if (_closed) throw const MediaImportCancelled();
    final result = MediaDescription(
      kind: _metadata['kind'] as String,
      mime: _metadata['mime'] as String,
      byteLength: _metadata['byteLength'] as int,
      width: _metadata['width'] as int,
      height: _metadata['height'] as int,
      durationMs: _metadata['durationMs'] as int,
      thumbnail: _metadata['thumbnail'] as Uint8List,
    );
    result.validate();
    return result;
  }

  @override
  Future<Uint8List?> next() async {
    if (_closed) throw const MediaImportCancelled();
    return _channel.invokeMethod<Uint8List>('next', _metadata['handle']);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _channel.invokeMethod<void>('close', _metadata['handle']);
  }
}
