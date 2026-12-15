import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/playback_sources.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/platform/media_playback.dart';

import 'guest_service_test.dart' as fixtures;
import 'presentation_coordinator_test.dart' as platform_fixture;

class _SeekFailureHost extends MediaHostApi {
  String? handle;
  int stops = 0;
  @override
  Future<int> command(
    String handle,
    String operation,
    int value,
    int generation,
  ) async {
    if (operation == 'seek') throw StateError('Synthetic native failure');
    if (operation == 'stop') stops++;
    return 0;
  }

  @override
  Future<void> play(String handle, int length, int generation) async {
    this.handle = handle;
  }

  @override
  Future<void> seek(int positionMs, int generation) async {
    throw StateError('Synthetic native failure');
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('frozen video reads are bounded to a live presentation lease', () async {
    final dir = await Directory.systemTemp.createTemp(
      'ruffle-playback-source-',
    );
    final db = await EncryptedDatabase.open(
      File('${dir.path}/media.db'),
      fixtures.Keys(),
      space: fixtures.Space(),
    );
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    final bytes = Uint8List.fromList(
      List.generate(MediaReadHandle.chunkSize + 3, (i) => i % 251),
    );
    await db.reserveMedia(
      id: 'video',
      kind: 'video',
      mime: 'video/mp4',
      bytes: bytes.length,
      createdAt: 1,
    );
    await db.reserveMedia(
      id: 'other',
      kind: 'video',
      mime: 'video/mp4',
      bytes: 1,
      createdAt: 1,
    );
    await db.write((tx) async {
      await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
        'video',
        0,
        bytes.sublist(0, MediaReadHandle.chunkSize),
      ]);
      await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
        'video',
        1,
        bytes.sublist(MediaReadHandle.chunkSize),
      ]);
      await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
        'other',
        0,
        Uint8List.fromList([4]),
      ]);
      await tx.execute(
        "UPDATE media_assets SET state='Ready' WHERE id IN ('video','other')",
      );
      await tx.execute(
        "INSERT INTO events VALUES ('e','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,1,1)");
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','e','background',0,'video',NULL,1000)",
      );
    });
    const run = '00000000-0000-4000-8000-000000000001';
    await RaffleStartService(
      db,
      now: () => DateTime.utc(2026),
    ).start('e', 0, run);
    final coordinator = PresentationCoordinator(db, platform_fixture.Device());
    await coordinator.acquire('session', run, 1);
    await coordinator.begin('session');
    final sources = PlaybackSources(
      db,
      foreground: () => coordinator.isForeground,
      epoch: () => coordinator.mediaEpoch,
    );
    await expectLater(
      sources.openVideo(
        runId: run,
        sessionId: 'session',
        role: 'background',
        position: 1,
      ),
      throwsStateError,
    );
    await expectLater(
      sources.openVideo(
        runId: run,
        sessionId: 'wrong',
        role: 'background',
        position: 0,
      ),
      throwsStateError,
    );
    final source = await sources.openVideo(
      runId: run,
      sessionId: 'session',
      role: 'background',
      position: 0,
    );
    expect(source.byteLength, bytes.length);
    expect(source.mime, 'video/mp4');
    var generation = source.generation;
    expect(
      await source.read(
        MediaReadHandle.chunkSize - 2,
        5,
        generation: generation,
      ),
      bytes.sublist(MediaReadHandle.chunkSize - 2),
    );
    final pending = source.read(0, 3, generation: generation);
    generation = source.invalidate();
    await expectLater(pending, throwsA(isA<MediaReadInvalidated>()));
    expect(
      await source.read(0, 3, generation: generation),
      bytes.sublist(0, 3),
    );
    final activeReads = [
      for (var i = 0; i < 4; i++) source.read(0, 3, generation: generation),
    ];
    await expectLater(
      source.read(0, 3, generation: generation),
      throwsStateError,
    );
    final pausing = coordinator.pause('session');
    for (final read in activeReads) {
      await expectLater(read, throwsStateError);
    }
    await pausing;
    await coordinator.resume('session');
    await coordinator.begin('session');
    await expectLater(
      source.read(0, 3, generation: generation),
      throwsStateError,
    );
    final resumed = await sources.openVideo(
      runId: run,
      sessionId: 'session',
      role: 'background',
      position: 0,
    );
    expect(
      await resumed.read(0, 3, generation: resumed.generation),
      bytes.sublist(0, 3),
    );
    final host = _SeekFailureHost();
    final playback = MediaPlayback(host: host);
    await playback.play(resumed);
    await playback.state(host.handle!, 'ready');
    await playback.state('stale-handle', 'frame');
    expect(playback.hasRenderedFrame, isFalse);
    await playback.state(host.handle!, 'frame');
    expect(playback.hasRenderedFrame, isTrue);
    await expectLater(playback.seek(1), throwsStateError);
    expect(playback.playbackState, 'error');
    expect(playback.hasRenderedFrame, isFalse);
    expect(host.stops, 1);
    await expectLater(
      playback.read(host.handle!, resumed.generation, 0, 1),
      throwsStateError,
    );
    playback.dispose();
    resumed.close();
    await expectLater(
      resumed.read(0, 1, generation: resumed.generation),
      throwsStateError,
    );
    source.close();
  });
}
