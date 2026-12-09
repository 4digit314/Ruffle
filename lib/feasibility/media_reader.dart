import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:ruffle/feasibility/encrypted_store.dart';
import 'package:ruffle/feasibility/media_chunks.dart';
import 'package:sqlite3/sqlite3.dart';

/// A single-purpose, read-only DB worker for the WP03 synthetic fixture.
class MediaReader {
  MediaReader._(
    this._isolate,
    this._requests,
    this._responses,
    this.asset,
    this.length,
  ) {
    _subscription = _responses.listen(_receive);
  }
  final Isolate _isolate;
  final SendPort _requests;
  final ReceivePort _responses;
  final String asset;
  final int length;
  late final StreamSubscription<dynamic> _subscription;
  final _pending = <int, Completer<Uint8List>>{};
  final latencies = <int>[];
  var _next = 0;
  var _closed = false;
  int bytesRead = 0;
  int readCount = 0;

  static Future<MediaReader> start(
    File file,
    String secret,
    String? asset,
  ) async {
    final responses = ReceivePort();
    final ready = ReceivePort();
    final isolate = await Isolate.spawn(_worker, [
      ready.sendPort,
      responses.sendPort,
      file.path,
      secret,
      asset,
    ]);
    try {
      final response = await ready.first.timeout(const Duration(seconds: 10));
      if (response is! List ||
          response.length != 3 ||
          response[0] is! SendPort ||
          response[1] is! String ||
          response[2] is! int) {
        throw StateError('Media reader failed to start');
      }
      return MediaReader._(
        isolate,
        response[0] as SendPort,
        responses,
        response[1] as String,
        response[2] as int,
      );
    } catch (_) {
      isolate.kill(priority: Isolate.immediate);
      responses.close();
      rethrow;
    } finally {
      ready.close();
    }
  }

  void _receive(dynamic message) {
    final data = message as List<dynamic>;
    final pending = _pending.remove(data[0] as int);
    if (pending == null) return;
    if (data[1] is Uint8List) {
      final bytes = data[1] as Uint8List;
      bytesRead += bytes.length;
      if (latencies.length == 4096) latencies.removeAt(0);
      latencies.add(data[2] as int);
      readCount++;
      pending.complete(bytes);
    } else {
      pending.completeError(StateError('Encrypted media read failed'));
    }
  }

  Future<Uint8List> read(int offset, int length) {
    if (_closed || _pending.length >= 4) {
      throw StateError('Media reader unavailable');
    }
    final id = _next++;
    final result = Completer<Uint8List>();
    _pending[id] = result;
    _requests.send([id, offset, length]);
    return result.future;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final exited = ReceivePort();
    _isolate.addOnExitListener(exited.sendPort);
    _requests.send(null);
    for (final request in _pending.values) {
      request.completeError(StateError('Media reader closed'));
    }
    _pending.clear();
    await _subscription.cancel();
    _responses.close();
    try {
      await exited.first.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      _isolate.kill(priority: Isolate.immediate);
    } finally {
      exited.close();
    }
  }

  static void _worker(List<dynamic> initial) {
    final ready = initial[0] as SendPort;
    final output = initial[1] as SendPort;
    Database? opened;
    try {
      final db = EncryptedStore.openMediaReader(
        File(initial[2] as String),
        initial[3] as String,
      );
      opened = db;
      final chunks = MediaChunks.reader(db);
      final String asset;
      if (initial[4] == null) {
        final rows = db.select(
          'SELECT id FROM wp03_assets WHERE ready = 1 ORDER BY rowid DESC LIMIT 1',
        );
        if (rows.isEmpty) throw StateError('No saved media');
        asset = rows.single['id'] as String;
      } else {
        asset = initial[4] as String;
      }
      final length = chunks.length(asset);
      final requests = ReceivePort();
      ready.send([requests.sendPort, asset, length]);
      requests.listen((message) {
        if (message == null) {
          db.close();
          requests.close();
          return;
        }
        final request = message as List<dynamic>;
        final timer = Stopwatch()..start();
        try {
          final bytes = chunks.read(
            asset,
            request[1] as int,
            request[2] as int,
          );
          output.send([request[0], bytes, timer.elapsedMicroseconds]);
        } catch (_) {
          output.send([request[0], null, timer.elapsedMicroseconds]);
        }
      });
    } catch (_) {
      opened?.close();
      ready.send(null);
    }
  }
}
