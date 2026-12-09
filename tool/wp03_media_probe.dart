import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/feasibility/encrypted_store.dart';
import 'package:ruffle/feasibility/media_importer.dart';
import 'package:ruffle/feasibility/media_chunks.dart';
import 'package:ruffle/feasibility/media_reader.dart';
import 'package:ruffle/feasibility/playback_gate.dart';

void main() => runApp(const MaterialApp(home: MediaProbe()));

class MediaProbe extends StatefulWidget {
  const MediaProbe({super.key});
  @override
  State<MediaProbe> createState() => _MediaProbeState();
}

class _MediaProbeState extends State<MediaProbe> with WidgetsBindingObserver {
  static const player = MethodChannel('ruffle/wp03_player');
  static const input = MethodChannel('ruffle/wp03_import');
  static const inspection = MethodChannel('ruffle/wp03_inspect');
  MediaReader? reader;
  final gate = PlaybackGate();
  String status = 'Choose a synthetic MP4';
  bool busy = false;
  bool cancelled = false;
  bool slowImport = false;
  Uint8List? marker;
  Completer<void>? delayedStarted;
  Completer<Uint8List>? delayedReply;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    player.setMethodCallHandler((call) async {
      final arguments = Map<Object?, Object?>.from(call.arguments as Map);
      if (call.method == 'generation') {
        gate.update(
          arguments['session'] as String?,
          arguments['generation'] as int,
        );
        return null;
      }
      if (call.method != 'read') throw MissingPluginException();
      return gate.read(
        arguments['session'] as String?,
        arguments['generation'] as int?,
        () {
          if (arguments['probe'] == true && delayedReply != null) {
            if (!(delayedStarted?.isCompleted ?? true)) {
              delayedStarted!.complete();
            }
            return delayedReply!.future;
          }
          final current = reader;
          if (current == null) throw StateError('Media reader unavailable');
          return current.read(
            arguments['offset'] as int,
            arguments['length'] as int,
          );
        },
      );
    });
  }

  Future<void> testPendingCancellation() async {
    if (reader == null || busy) return;
    setState(() => busy = true);
    delayedStarted = Completer<void>();
    delayedReply = Completer<Uint8List>();
    try {
      await player.invokeMethod<void>('pause');
      await player.invokeMethod<void>('testPending', reader!.length);
      await delayedStarted!.future.timeout(const Duration(seconds: 5));
      final timer = Stopwatch()..start();
      await player
          .invokeMethod<void>('stop')
          .timeout(const Duration(seconds: 3));
      timer.stop();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final result = await player.invokeMapMethod<String, dynamic>('state');
      if (mounted) {
        setState(
          () => status =
              'Delayed read: ${result?['testPending']}; stop=${timer.elapsedMilliseconds}ms',
        );
      }
    } catch (_) {
      if (mounted) setState(() => status = 'Delayed read cancellation failed');
    } finally {
      if (!(delayedReply?.isCompleted ?? true)) {
        delayedReply!.complete(Uint8List.fromList([0]));
      }
      delayedStarted = null;
      delayedReply = null;
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(player.invokeMethod<void>('pause'));
    }
  }

  Stream<List<int>> _source() async* {
    while (!cancelled) {
      final bytes = await input.invokeMethod<Uint8List>('next');
      if (bytes == null) return;
      if (slowImport) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      if (cancelled) break;
      if (marker == null && bytes.length >= 256) {
        marker = Uint8List.fromList(
          bytes.sublist(bytes.length - 128, bytes.length - 64),
        );
      }
      yield bytes;
    }
    throw const ImportCancelled();
  }

  Future<void> importAndPlay({bool slow = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      cancelled = false;
      slowImport = slow;
      status = 'Selecting media';
    });
    try {
      if (await input.invokeMethod<bool>('choose') != true) return;
      marker = null;
      await inspection.invokeMethod<int>('watch');
      await player.invokeMethod<void>('stop');
      gate.stop();
      await reader?.close();
      reader = null;
      final support = await getApplicationSupportDirectory();
      final dbFile = File('${support.path}/wp03-feasibility.db');
      final secrets = AndroidSecretStore();
      final db = await EncryptedStore(dbFile, secrets).open();
      db.close();
      final key = await secrets.read();
      if (key == null) throw StateError('Key unavailable');
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      setState(() => status = 'Importing synthetic MP4');
      final length = await importMediaInWorker(
        dbFile,
        key,
        id,
        _source(),
        cancelled: () => cancelled,
      );
      Future<void> discardCancelledImport() async {
        await removeMediaInWorker(dbFile.path, key, id);
      }

      if (cancelled) {
        await discardCancelledImport();
        throw const ImportCancelled();
      }
      reader = await MediaReader.start(dbFile, key, id);
      if (cancelled) {
        await reader?.close();
        reader = null;
        await discardCancelledImport();
        throw const ImportCancelled();
      }
      gate.start(id);
      await player.invokeMethod<void>('play', {
        'length': length,
        'session': id,
      });
      if (cancelled) {
        gate.stop();
        await player.invokeMethod<void>('stop');
        await reader?.close();
        reader = null;
        await discardCancelledImport();
        throw const ImportCancelled();
      }
      setState(() => status = 'Playing encrypted media ($length bytes)');
    } catch (_) {
      if (mounted) {
        setState(
          () => status = cancelled
              ? 'Import cancelled'
              : 'Media import or playback failed',
        );
      }
    } finally {
      await input.invokeMethod<void>('close');
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reopenLast() async {
    if (busy) return;
    var phase = 'stop';
    setState(() {
      busy = true;
      status = 'Opening encrypted media';
    });
    try {
      await player.invokeMethod<void>('stop');
      gate.stop();
      await reader?.close();
      reader = null;
      final support = await getApplicationSupportDirectory();
      phase = 'key';
      final dbFile = File('${support.path}/wp03-feasibility.db');
      final key = await AndroidSecretStore().read();
      if (key == null || !await dbFile.exists()) {
        throw StateError('No saved media');
      }
      phase = 'reader';
      reader = await MediaReader.start(dbFile, key, null);
      gate.start(reader!.asset);
      phase = 'player';
      await player.invokeMethod<void>('play', {
        'length': reader!.length,
        'session': reader!.asset,
      });
      if (mounted) setState(() => status = 'Reopened encrypted media');
    } catch (error) {
      if (mounted) {
        setState(
          () => status =
              'Could not reopen saved media ($phase: ${error.runtimeType})',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    player.setMethodCallHandler(null);
    unawaited(player.invokeMethod<void>('stop'));
    unawaited(reader?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('WP03 encrypted media probe')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                const Positioned.fill(
                  child: AndroidView(viewType: 'ruffle/wp03_surface'),
                ),
                const Positioned(
                  top: 24,
                  left: 24,
                  child: ColoredBox(
                    color: Colors.black87,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Flutter overlay',
                        style: TextStyle(color: Colors.white, fontSize: 24),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(status, key: const Key('status')),
          Wrap(
            children: [
              TextButton(
                onPressed: busy ? null : () => importAndPlay(),
                child: const Text('Import'),
              ),
              TextButton(
                onPressed: busy ? null : () => importAndPlay(slow: true),
                child: const Text('Slow import test'),
              ),
              TextButton(
                onPressed: busy ? null : reopenLast,
                child: const Text('Reopen'),
              ),
              TextButton(
                onPressed: () {
                  cancelled = true;
                  unawaited(input.invokeMethod<void>('cancel'));
                  if (busy) {
                    gate.stop();
                    unawaited(player.invokeMethod<void>('stop'));
                  }
                },
                child: const Text('Cancel import'),
              ),
              TextButton(
                onPressed: () => player.invokeMethod<void>('seek', 7000),
                child: const Text('Seek 7s'),
              ),
              TextButton(
                onPressed: () => player.invokeMethod<void>('seek', 1000),
                child: const Text('Seek 1s'),
              ),
              TextButton(
                onPressed: () => player.invokeMethod<void>('pause'),
                child: const Text('Pause'),
              ),
              TextButton(
                onPressed: () => player.invokeMethod<void>('resume'),
                child: const Text('Resume'),
              ),
              TextButton(
                onPressed: () => player.invokeMethod<void>('stop'),
                child: const Text('Stop'),
              ),
              TextButton(
                onPressed: () async {
                  final state = await player.invokeMapMethod<String, dynamic>(
                    'state',
                  );
                  final samples = [...?reader?.latencies]..sort();
                  final p95 = samples.isEmpty
                      ? 0
                      : samples[((samples.length - 1) * .95).floor()];
                  if (mounted) {
                    setState(
                      () => status =
                          '$state; workerReads=${reader?.readCount ?? 0} workerP95Window=${p95}us bytes=${reader?.bytesRead ?? 0}',
                    );
                  }
                },
                child: const Text('Metrics'),
              ),
              TextButton(
                onPressed: () async {
                  if (marker == null) return;
                  final result = await inspection
                      .invokeMapMethod<String, dynamic>('scan', marker);
                  if (mounted) {
                    setState(() => status = 'Private storage scan: $result');
                  }
                },
                child: const Text('Inspect storage'),
              ),
              TextButton(
                onPressed: testPendingCancellation,
                child: const Text('Test delayed read'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
