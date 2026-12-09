import 'dart:typed_data';

/// Rejects queued responses from stopped or superseded playback generations.
class PlaybackGate {
  String? session;
  int? generation;

  void start(String token) {
    session = token;
    generation = null;
  }

  void stop() {
    session = null;
    generation = null;
  }

  void update(String? token, int value) {
    if (token == session) generation = value;
  }

  Future<Uint8List> read(
    String? token,
    int? version,
    Future<Uint8List> Function() load,
  ) async {
    if (token == null ||
        version == null ||
        token != session ||
        version != generation) {
      throw StateError('Stale playback request');
    }
    final bytes = await load();
    if (token != session || version != generation) {
      throw StateError('Stale playback response');
    }
    return bytes;
  }
}
