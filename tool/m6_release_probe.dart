import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/playback_sources.dart';
import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';
import 'package:ruffle/presentation/android_presentation_platform.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';
import 'package:ruffle/security/android_key_store.dart';
import 'package:ruffle/platform/media_playback.dart';

const runId = '00000000-0000-4000-8000-000000000061';
const requestId = '00000000-0000-4000-8000-000000000062';
const sentinel = 'm6-encrypted-media-sentinel-6927813';
const tempSentinel = 'm6-temp-sentinel-6927813';

class WrongKeys implements DatabaseKeyStore {
  @override
  Future<String?> read() async => 'f' * 64;
  @override
  Future<void> write(String key) async =>
      throw StateError('Unexpected key write');
  @override
  Future<void> syncDirectory(String path) async {}
}

Future<String> digest(File file) async =>
    sha256.convert(await file.readAsBytes()).toString();

Future<void> rejectedUnchanged(File file, DatabaseKeyStore keys) async {
  final before = await digest(file);
  var rejected = false;
  try {
    final unexpected = await EncryptedDatabase.open(file, keys);
    await unexpected.close();
  } on StoreException {
    rejected = true;
  }
  if (!rejected || before != await digest(file)) {
    throw StateError('Negative open accepted or changed encrypted bytes');
  }
}

Future<void> inspectStorage(
  Directory root,
  EncryptedDatabase db,
  File file,
) async {
  final video = (await rootBundle.load('assets/media/drift.mp4')).buffer
      .asUint8List();
  final videoSignature = String.fromCharCodes(video.sublist(0, 32));
  if (!await File('${file.path}-wal').exists()) throw StateError('No live WAL');
  await db.write((tx) async {
    if ((await tx.select('PRAGMA temp_store')).single.values.single != 2) {
      throw StateError('Temporary storage is not memory-only');
    }
    await tx.execute('CREATE TEMP TABLE m6_temp(value TEXT NOT NULL)');
    await tx.execute(
      "WITH RECURSIVE n(x) AS (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<2048) INSERT INTO m6_temp SELECT '$tempSentinel' || hex(randomblob(1024)) FROM n",
    );
    await tx.execute('CREATE INDEX m6_temp_index ON m6_temp(value)');
    var inspected = 0;
    await for (final entry in root.parent.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entry is File) {
        if (await entry.length() > 64 * 1024 * 1024) {
          throw StateError('Uninspected large app file');
        }
        final contents = String.fromCharCodes(await entry.readAsBytes());
        if (contents.contains(sentinel) ||
            contents.contains(tempSentinel) ||
            contents.startsWith('SQLite format 3') ||
            contents.contains(videoSignature)) {
          throw StateError('Persistent plaintext sentinel or SQLite header');
        }
        inspected++;
      }
    }
    for (final entry in Directory(
      '/proc/self/fd',
    ).listSync(followLinks: false)) {
      if (entry is Link) {
        try {
          if ((await entry.target()).toLowerCase().contains('etilqs')) {
            throw StateError('Disk SQLite temporary descriptor');
          }
        } on FileSystemException catch (error) {
          if (error.osError?.errorCode != 2) rethrow;
        }
      }
    }
    await tx.execute('DROP TABLE m6_temp');
    debugPrint(
      'M6_RELEASE_STORAGE_PASS inspected_files=$inspected active_wal=true temp_store=memory',
    );
  });
}

Future<void> inspectDuringPlayback(
  Directory root,
  EncryptedDatabase db,
  File file,
) async {
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: AndroidView(
          viewType: 'ruffle/media_surface',
          creationParamsCodec: StandardMessageCodec(),
        ),
      ),
    ),
  );
  final player = MediaPlayback();
  try {
    await player.configure(loop: true, crop: false);
    final source =
        await PlaybackSources(
          db,
          foreground: () => true,
          epoch: () => 0,
        ).openVideo(
          runId: runId,
          sessionId: 'session',
          role: 'background',
          position: 0,
        );
    await player.play(source);
    for (var i = 0; i < 100 && !player.hasRenderedFrame; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!player.hasRenderedFrame) {
      throw StateError('Release encrypted video did not render');
    }
    await player.seek(4000);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (await player.position() < 3500) {
      throw StateError('Release encrypted video seek failed');
    }
    await inspectStorage(root, db, file);
    debugPrint(
      'M6_RELEASE_VIDEO_PASS encrypted_source=true rendered_frame=true seek=true',
    );
  } finally {
    await player.stop();
    player.dispose();
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Synthetic M6 release recovery check')),
        ),
      ),
    );
  }
}

Future<void> keyChecks(Directory root, File file) async {
  const keys = AndroidDatabaseKeyStore();
  await rejectedUnchanged(file, WrongKeys());
  final envelope = File('${root.path}/database-key-envelope-v1');
  final original = await envelope.readAsBytes();
  final held = File('${root.path}/m6-held-encrypted-envelope');
  if (await held.exists()) throw StateError('Unexpected held envelope');
  await envelope.rename(held.path);
  try {
    await rejectedUnchanged(file, keys);
    if (await envelope.exists()) {
      throw StateError('Missing envelope was replaced');
    }
  } finally {
    await held.rename(envelope.path);
  }
  final altered = Uint8List.fromList(original)..[original.length - 1] ^= 0x80;
  await envelope.writeAsBytes(altered, flush: true);
  try {
    await rejectedUnchanged(file, keys);
    if (await digest(envelope) != sha256.convert(altered).toString()) {
      throw StateError('Tampered envelope was replaced');
    }
  } finally {
    await envelope.writeAsBytes(original, flush: true);
  }
  final copy = await file.copy('${file.parent.path}/corrupt-copy.db');
  final corrupted = await copy.readAsBytes();
  corrupted[100] ^= 0x80;
  await copy.writeAsBytes(corrupted, flush: true);
  try {
    await rejectedUnchanged(copy, keys);
  } finally {
    await copy.delete();
  }
  debugPrint(
    'M6_RELEASE_KEYS_PASS wrong_key=true missing_envelope=true tampered_native_envelope=true corrupted_page=true',
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: Center(child: Text('Synthetic M6 release recovery check')),
      ),
    ),
  );
  try {
    final root = await getApplicationSupportDirectory();
    if (!root.path.contains('/com.example.ruffle.m6release/')) {
      throw StateError('Isolated M6 release package required');
    }
    final directory = await Directory('${root.path}/m6-synthetic').create();
    final file = File('${directory.path}/acceptance.db');
    const keys = AndroidDatabaseKeyStore();
    var db = await EncryptedDatabase.open(file, keys);
    final exists = await db.write(
      (tx) => tx.select('SELECT id FROM raffle_runs'),
    );
    if (exists.isEmpty) {
      final video = (await rootBundle.load('assets/media/drift.mp4')).buffer
          .asUint8List();
      await db.reserveMedia(
        id: 'm6-video',
        kind: 'video',
        mime: 'video/mp4',
        bytes: video.length,
        createdAt: 1,
      );
      await db.write((tx) async {
        for (var offset = 0; offset < video.length; offset += 256 * 1024) {
          await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
            'm6-video',
            offset ~/ (256 * 1024),
            Uint8List.sublistView(
              video,
              offset,
              (offset + 256 * 1024).clamp(0, video.length),
            ),
          ]);
        }
        await tx.execute(
          "UPDATE media_assets SET state='Ready' WHERE id='m6-video'",
        );
      });
      await db.reserveMedia(
        id: 'm6-media',
        kind: 'image',
        mime: 'image/png',
        bytes: sentinel.length,
        createdAt: 1,
      );
      await db.write((tx) async {
        await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
          'm6-media',
          0,
          Uint8List.fromList(sentinel.codeUnits),
        ]);
        await tx.execute(
          "UPDATE media_assets SET state='Ready' WHERE id='m6-media'",
        );
        await tx.execute(
          "INSERT INTO events VALUES ('m6','Synthetic release','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        );
        await tx.execute("INSERT INTO ticket_ranges VALUES ('m6',0,1,100000)");
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('event','m6','background',0,'m6-video',NULL,NULL)",
        );
      });
      final clock = Stopwatch()..start();
      await RaffleStartService(
        db,
        now: () => DateTime.utc(2026),
      ).start('m6', 0, runId);
      clock.stop();
      debugPrint(
        'M6_RELEASE_INITIALISE pool=100000 elapsed_us=${clock.elapsedMicroseconds}',
      );
      if (clock.elapsedMilliseconds > 5000) {
        throw StateError('Initialisation exceeds target');
      }
      await db.write(
        (tx) => tx.execute(
          "INSERT INTO presentation_sessions VALUES ('session',?,'Running',1,0,1)",
          [runId],
        ),
      );
      await DrawService(
        db,
        now: () => DateTime.utc(2026),
        foreground: () => true,
        sample: (_) => 0,
      ).draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: requestId,
      );
      await inspectDuringPlayback(root, db, file);
      await db.close();
      await keyChecks(root, file);
      db = await EncryptedDatabase.open(file, keys);
      await db.write((tx) async {
        await tx.execute(
          'DELETE FROM remaining_tickets WHERE run_id=? AND position=0',
          [runId],
        );
        debugPrint('M6_RELEASE_TRANSACTION_OPEN');
        await Completer<void>().future;
      });
    } else {
      final coordinator = PresentationCoordinator(
        db,
        const AndroidPresentationPlatform(),
      );
      await coordinator.recover();
      final saved = (await PresentationSnapshotService(db).read(runId))!;
      final retry =
          await DrawService(
            db,
            now: () => DateTime.utc(2026),
            foreground: () => true,
          ).draw(
            runId: runId,
            sessionId: 'session',
            expectedVersion: 0,
            requestId: requestId,
          );
      final pool = await db.write(
        (tx) => tx.select(
          'SELECT COUNT(*) AS n, MIN(position) AS lo, MAX(position) AS hi FROM remaining_tickets WHERE run_id=?',
          [runId],
        ),
      );
      final draws = await db.write(
        (tx) => tx.select('SELECT ticket_number FROM draws WHERE run_id=?', [
          runId,
        ]),
      );
      if (saved.sessionMode != 'Recovery' ||
          saved.pendingDrawId != requestId ||
          saved.pendingTicket != 1 ||
          retry.ticket != 1 ||
          retry.acknowledged ||
          saved.drawCount != 1 ||
          pool.single['n'] != 99999 ||
          pool.single['lo'] != 0 ||
          pool.single['hi'] != 99998 ||
          draws.length != 1) {
        throw StateError('Force-stop recovery invariant failed');
      }
      final media = await db.openMediaReader('m6-media');
      if (String.fromCharCodes(
            await media.readChunk(0, generation: media.generation),
          ) !=
          sentinel) {
        throw StateError('Encrypted media lost');
      }
      media.close();
      await inspectStorage(root, db, file);
      await db.close();
      debugPrint(
        'M6_RELEASE_RECOVERED_PASS pool=99999 draws=1 pending_ticket=1 same_request=true',
      );
    }
  } catch (error, stack) {
    debugPrint('M6_RELEASE_FAILED $error');
    debugPrintStack(stackTrace: stack);
  }
}
