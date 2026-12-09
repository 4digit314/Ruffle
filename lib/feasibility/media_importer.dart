import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ruffle/feasibility/encrypted_store.dart';
import 'package:ruffle/feasibility/media_chunks.dart';

Future<void> removeMediaInWorker(String dbPath, String key, String id) =>
    Isolate.run(() {
      final db = EncryptedStore.openMediaWriter(File(dbPath), key);
      try {
        db.execute('DELETE FROM wp03_chunks WHERE asset = ?', [id]);
        db.execute('DELETE FROM wp03_assets WHERE id = ?', [id]);
      } finally {
        db.close();
      }
    });

/// Streams one source chunk at a time into an isolated encrypted DB writer.
Future<int> importMediaInWorker(
  File dbFile,
  String key,
  String id,
  Stream<List<int>> source, {
  bool Function()? cancelled,
}) async {
  final messages = ReceivePort();
  final iterator = StreamIterator<List<int>>(source);
  final done = Completer<int>();
  late Isolate worker;
  worker = await Isolate.spawn(_importWorker, [
    messages.sendPort,
    dbFile.path,
    key,
    id,
  ]);
  final subscription = messages.listen((dynamic message) async {
    if (message is SendPort) {
      try {
        final hasNext = await iterator.moveNext();
        message.send(hasNext ? Uint8List.fromList(iterator.current) : null);
      } catch (_) {
        message.send('source error');
      }
    } else if (message is List &&
        message.length == 2 &&
        message[0] == 'publish' &&
        message[1] is SendPort) {
      (message[1] as SendPort).send(!(cancelled?.call() ?? false));
    } else if (message is int) {
      if (!done.isCompleted) done.complete(message);
    } else {
      if (!done.isCompleted) {
        done.completeError(StateError('Media import failed'));
      }
    }
  });
  try {
    return await done.future.timeout(const Duration(minutes: 5));
  } finally {
    worker.kill(priority: Isolate.immediate);
    await subscription.cancel();
    messages.close();
    try {
      await iterator.cancel().timeout(const Duration(seconds: 2));
    } on TimeoutException {
      // The native provider may ignore close; never hold the worker open for it.
    }
  }
}

void _importWorker(List<dynamic> args) async {
  final output = args[0] as SendPort;
  try {
    final db = EncryptedStore.openMediaWriter(
      File(args[1] as String),
      args[2] as String,
    );
    late int length;
    try {
      final chunks = MediaChunks(db);
      chunks.cleanInterruptedImports();
      Stream<List<int>> source() async* {
        while (true) {
          final next = ReceivePort();
          output.send(next.sendPort);
          final value = await next.first;
          next.close();
          if (value == null) return;
          if (value is! Uint8List) throw StateError('Media source failed');
          yield value;
        }
      }

      await chunks.importMedia(
        args[3] as String,
        source(),
        mayPublish: () async {
          final response = ReceivePort();
          output.send(['publish', response.sendPort]);
          try {
            return await response.first == true;
          } finally {
            response.close();
          }
        },
      );
      length = chunks.length(args[3] as String);
    } finally {
      db.close();
    }
    output.send(length);
  } catch (_) {
    output.send(false);
  }
}
