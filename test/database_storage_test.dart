import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/drift_connection.dart';
import 'package:ruffle/data/database/storage.dart';

class TestSpace implements DatabaseSpaceProbe {
  int available = 4 * 1024 * 1024 * 1024;
  bool fail = false;
  int calls = 0;
  @override
  Future<int> availableBytes(String directory) async {
    calls++;
    if (fail) throw StateError('space unavailable');
    return available;
  }
}

class TestKeys implements DatabaseKeyStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String key) async {
    value = key;
  }

  @override
  Future<void> syncDirectory(String path) async {}
}

class LeasedKeys extends TestKeys implements DatabaseOwnership {
  String? active;
  var acquired = 0;
  var released = 0;
  bool deny = false;
  @override
  Future<String?> acquireOwnership(String path) async {
    if (deny || active != null) return null;
    acquired++;
    return active = 'lease-$acquired';
  }

  @override
  Future<void> releaseOwnership(String path, String token) async {
    expect(token, active);
    active = null;
    released++;
  }
}

Future<bool> tryOtherOwner(String path, String key) => Isolate.run(() async {
  final keys = TestKeys()..value = key;
  try {
    final other = await EncryptedDatabase.open(
      File(path),
      keys,
      space: TestSpace(),
    );
    await other.close();
    return false;
  } on StoreException catch (error) {
    return error.failure == StoreFailure.busy;
  }
});

void main() {
  late Directory directory;
  late File file;
  late TestKeys keys;
  late TestSpace space;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('ruffle-wp07-');
    file = File('${directory.path}/data.db');
    keys = TestKeys();
    space = TestSpace();
  });
  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test(
    'writer callback and returned future have documented zone behavior',
    () async {
      final store = await EncryptedDatabase.open(file, keys, space: space);
      addTearDown(store.close);
      final key = Object();
      Object? actionValue;
      Object? continuationValue;
      await runZoned(() async {
        await store.write((tx) async {
          actionValue = Zone.current[key];
          await tx.select('SELECT 1');
        });
        continuationValue = Zone.current[key];
      }, zoneValues: {key: 'caller context'});
      expect(actionValue, isNull);
      expect(continuationValue, 'caller context');
    },
  );

  test('long database work does not block the caller event loop', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    addTearDown(store.close);
    final entered = Completer<void>();
    var finished = false;
    final work = store.write((tx) async {
      entered.complete();
      await tx.select(
        'WITH RECURSIVE n(x) AS (VALUES(0) UNION ALL SELECT x+1 FROM n WHERE x<1000000) SELECT sum(x) FROM n',
      );
      finished = true;
    });
    await entered.future;
    final tick = Completer<bool>();
    Timer.run(() => tick.complete(finished));
    expect(await tick.future, isFalse);
    await work;
    expect(finished, isTrue);
  });

  test(
    'Drift persists encrypted data and wrong or missing keys do not replace it',
    () async {
      var store = await EncryptedDatabase.open(file, keys, space: space);

      await store.write(
        (tx) => tx.execute(
          "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('sentinel-secret','admin',1,'{}')",
        ),
      );

      await store.close();

      final bytes = await file.readAsBytes();
      expect(String.fromCharCodes(bytes), isNot(contains('sentinel-secret')));
      final key = keys.value;
      keys.value = null;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: space),
        throwsA(isA<StoreException>()),
      );
      expect(await file.readAsBytes(), bytes);
      keys.value = '1' * 64;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: space),
        throwsA(isA<StoreException>()),
      );
      expect(await file.readAsBytes(), bytes);
      keys.value = key;
      store = await EncryptedDatabase.open(file, keys, space: space);
      final rows = await store.write(
        (tx) => tx.select('SELECT action FROM audit_entries'),
      );
      expect(rows.single['action'], 'sentinel-secret');
      await store.close();
    },
  );

  test(
    'platform lease survives failed admission and releases on close',
    () async {
      final leased = LeasedKeys();
      final first = await EncryptedDatabase.open(file, leased, space: space);
      expect(leased.active, isNotNull);
      await expectLater(
        EncryptedDatabase.open(file, leased, space: space),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.busy,
          ),
        ),
      );
      expect(leased.released, 0);
      await first.close();
      expect(leased.active, isNull);
      expect(leased.released, 1);
      final reopened = await EncryptedDatabase.open(file, leased, space: space);
      await reopened.close();
      expect(leased.released, 2);
    },
  );

  test(
    'denied lease and wrong key preserve database and release only owned lease',
    () async {
      final leased = LeasedKeys();
      final first = await EncryptedDatabase.open(file, leased, space: space);
      await first.close();
      final bytes = await file.readAsBytes();
      leased.deny = true;
      await expectLater(
        EncryptedDatabase.open(file, leased, space: space),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.busy,
          ),
        ),
      );
      expect(leased.released, 1);
      expect(await file.readAsBytes(), bytes);
      leased.deny = false;
      final correct = leased.value;
      leased.value = '1' * 64;
      await expectLater(
        EncryptedDatabase.open(file, leased, space: space),
        throwsA(isA<StoreException>()),
      );
      expect(leased.active, isNull);
      expect(leased.released, 2);
      expect(await file.readAsBytes(), bytes);
      leased.value = correct;
      final reopened = await EncryptedDatabase.open(file, leased, space: space);
      await reopened.close();
      expect(leased.released, 3);
    },
  );

  test('single owner is enforced across isolates', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    expect(await tryOtherOwner(file.path, keys.value!), isTrue);
    await store.close();
    expect(await tryOtherOwner(file.path, keys.value!), isFalse);
  });

  test('serialized Drift transactions enforce quota and rollback', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    final results = await Future.wait([
      store
          .reserveMedia(
            id: 'a',
            kind: 'video',
            mime: 'video/mp4',
            bytes: mediaQuotaBytes,
            createdAt: 1,
          )
          .then((_) => true, onError: (_) => false),
      store
          .reserveMedia(
            id: 'b',
            kind: 'video',
            mime: 'video/mp4',
            bytes: 1,
            createdAt: 1,
          )
          .then((_) => true, onError: (_) => false),
    ]);
    expect(results, [true, false]);
    late DriftTransaction escaped;
    await expectLater(
      store.write<void>((tx) async {
        escaped = tx;
        await tx.execute(
          "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('rollback','admin',1,'{}')",
        );
        throw StateError('injected');
      }),
      throwsStateError,
    );
    expect(() => escaped.execute('SELECT 1'), throwsStateError);
    expect(
      (await store.write(
        (tx) => tx.select('SELECT count(*) AS n FROM audit_entries'),
      )).single['n'],
      0,
    );
    await expectLater(
      store.write(
        (tx) => tx.execute(
          "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('b','video',1,'video/mp4','Ready',1)",
        ),
      ),
      throwsA(anything),
    );
    await store.close();
  });

  test(
    'reader pins revision and discards invalidated in-flight responses',
    () async {
      final store = await EncryptedDatabase.open(file, keys, space: space);
      await store.reserveMedia(
        id: 'a',
        kind: 'image',
        mime: 'image/png',
        bytes: 3,
        createdAt: 1,
      );
      await store.write((tx) async {
        await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
          'a',
          0,
          Uint8List.fromList([1, 2, 3]),
        ]);
        await tx.execute("UPDATE media_assets SET state='Ready' WHERE id='a'");
      });
      final handle = await store.openMediaReader('a');
      expect(await handle.readChunk(0, generation: handle.generation), [
        1,
        2,
        3,
      ]);
      final oldGeneration = handle.generation;
      final pending = handle.readChunk(0, generation: oldGeneration);
      final nextGeneration = handle.invalidate();
      await expectLater(pending, throwsA(isA<MediaReadInvalidated>()));
      await expectLater(
        handle.readChunk(0, generation: oldGeneration),
        throwsA(isA<MediaReadInvalidated>()),
      );
      expect(await handle.readChunk(0, generation: nextGeneration), [1, 2, 3]);
      final missing = handle.readChunk(99, generation: nextGeneration);
      final afterMissing = handle.invalidate();
      await expectLater(missing, throwsA(isA<MediaReadInvalidated>()));
      expect(await handle.readChunk(0, generation: afterMissing), [1, 2, 3]);
      await expectLater(
        store.write(
          (tx) =>
              tx.execute("UPDATE media_chunks SET bytes=? WHERE asset_id='a'", [
                Uint8List.fromList([9]),
              ]),
        ),
        throwsA(anything),
      );
      await expectLater(
        store.write(
          (tx) => tx.execute("UPDATE media_assets SET revision=2 WHERE id='a'"),
        ),
        throwsA(anything),
      );
      final lateRead = handle.readChunk(0, generation: afterMissing);
      final closing = store.close();
      await expectLater(lateRead, throwsA(isA<MediaReadInvalidated>()));
      await closing;
    },
  );

  test('bounded media ranges cross chunks and invalidate on seek', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    addTearDown(store.close);
    final input = Uint8List.fromList(
      List.generate(MediaReadHandle.chunkSize + 17, (i) => i % 251),
    );
    await store.reserveMedia(
      id: 'range',
      kind: 'video',
      mime: 'video/mp4',
      bytes: input.length,
      createdAt: 1,
    );
    await store.write((tx) async {
      await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
        'range',
        0,
        input.sublist(0, MediaReadHandle.chunkSize),
      ]);
      await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
        'range',
        1,
        input.sublist(MediaReadHandle.chunkSize),
      ]);
      await tx.execute(
        "UPDATE media_assets SET state='Ready' WHERE id='range'",
      );
    });
    final handle = await store.openMediaReader('range');
    expect(handle.byteLength, input.length);
    expect(handle.mime, 'video/mp4');
    final generation = handle.generation;
    expect(
      await handle.readRange(
        MediaReadHandle.chunkSize - 4,
        10,
        generation: generation,
      ),
      input.sublist(
        MediaReadHandle.chunkSize - 4,
        MediaReadHandle.chunkSize + 6,
      ),
    );
    expect(
      await handle.readRange(input.length - 3, 10, generation: generation),
      input.sublist(input.length - 3),
    );
    expect(
      await handle.readRange(input.length, 10, generation: generation),
      isEmpty,
    );
    await expectLater(
      handle.readRange(-1, 1, generation: generation),
      throwsRangeError,
    );
    await expectLater(
      handle.readRange(
        0,
        MediaReadHandle.chunkSize + 1,
        generation: generation,
      ),
      throwsRangeError,
    );
    final pending = handle.readRange(0, 1, generation: generation);
    handle.invalidate();
    await expectLater(pending, throwsA(isA<MediaReadInvalidated>()));
    handle.close();
    await expectLater(
      handle.readRange(0, 0, generation: handle.generation),
      throwsA(isA<MediaReadInvalidated>()),
    );
  });

  test('bounded media ranges reject truncated ready chunks', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    addTearDown(store.close);
    await store.reserveMedia(
      id: 'short',
      kind: 'video',
      mime: 'video/mp4',
      bytes: 10,
      createdAt: 1,
    );
    await store.write((tx) async {
      await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
        'short',
        0,
        Uint8List.fromList([1, 2]),
      ]);
      await tx.execute(
        "UPDATE media_assets SET state='Ready' WHERE id='short'",
      );
    });
    final handle = await store.openMediaReader('short');
    await expectLater(
      handle.readRange(0, 1, generation: handle.generation),
      throwsStateError,
    );
  });

  test('quota includes transitions from failed to importing', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    await store.reserveMedia(
      id: 'full',
      kind: 'video',
      mime: 'video/mp4',
      bytes: mediaQuotaBytes,
      createdAt: 1,
    );
    await store.write(
      (tx) => tx.execute(
        "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('failed','video',1,'video/mp4','Failed',1)",
      ),
    );
    await expectLater(
      store.write(
        (tx) => tx.execute(
          "UPDATE media_assets SET state='Importing' WHERE id='failed'",
        ),
      ),
      throwsA(anything),
    );
    expect(
      (await store.write(
        (tx) => tx.select("SELECT state FROM media_assets WHERE id='failed'"),
      )).single['state'],
      'Failed',
    );
    await store.close();
  });

  test('encrypted writer blocks replacement of a locked event', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    const values =
        "('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,1,0,1,1)";
    await store.write((tx) => tx.execute('INSERT INTO events VALUES $values'));
    await expectLater(
      store.write(
        (tx) => tx.execute('INSERT OR REPLACE INTO events VALUES $values'),
      ),
      throwsA(anything),
    );
    expect(
      (await store.write(
        (tx) => tx.select("SELECT locked_at FROM events WHERE id='e'"),
      )).single['locked_at'],
      1,
    );
    await store.close();
  });

  test('encrypted version 1 database upgrades without losing data', () async {
    var store = await EncryptedDatabase.open(file, keys, space: space);
    await store.write((tx) async {
      await tx.execute('DROP TRIGGER media_chunk_reservation_insert');
      await tx.execute('DROP TRIGGER media_chunk_reservation_update');
      await tx.execute('DROP TRIGGER media_reservation_not_below_chunks');
      await tx.execute('DROP TRIGGER failed_asset_has_no_chunks');
      await tx.execute('DROP TRIGGER run_no_delete');
      await tx.execute('DROP TRIGGER reveal_ack_monotonic');
      await tx.execute('DROP TRIGGER run_snapshot_immutable');
      await tx.execute(
        "CREATE TRIGGER run_snapshot_immutable BEFORE UPDATE OF event_id, eligible_count, prize_count, algorithm_version, eligibility_hash, snapshot_json, started_at ON raffle_runs BEGIN SELECT RAISE(ABORT, 'run snapshot is immutable'); END",
      );
      await tx.execute('DROP TRIGGER thumbnail_quota_insert');
      await tx.execute('DROP TRIGGER thumbnail_quota_update');
      await tx.execute('DROP TRIGGER failed_asset_has_no_thumbnails');
      await tx.execute('DROP TABLE IF EXISTS draw_intents');
      await tx.execute('DROP TABLE pending_guest_confirmation');
      await tx.execute('DROP TABLE guest_receipts');
      await tx.execute('DROP TABLE guest_correction_receipts');
      await tx.execute('UPDATE database_meta SET schema_version=1');
      await tx.execute('PRAGMA user_version=1');
      await tx.execute(
        "INSERT INTO events VALUES ('e','synthetic','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
      );
      await tx.execute(
        "INSERT INTO raffle_runs VALUES ('r','e',1,1,0,NULL,1,'hash','{}',0,1)",
      );
    });
    await store.close();
    store = await EncryptedDatabase.open(file, keys, space: space);
    expect(
      (await store.write((tx) => tx.select('PRAGMA user_version')))
          .single
          .values
          .single,
      8,
    );
    expect(
      (await store.write((tx) => tx.select('SELECT name FROM events')))
          .single['name'],
      'synthetic',
    );
    await expectLater(
      store.write(
        (tx) => tx.execute("UPDATE raffle_runs SET id='changed' WHERE id='r'"),
      ),
      throwsA(anything),
    );
    await store.close();
  });

  test(
    'staging bytes cannot exceed their reservation or hide in failed assets',
    () async {
      final store = await EncryptedDatabase.open(file, keys, space: space);
      await store.reserveMedia(
        id: 'a',
        kind: 'image',
        mime: 'image/png',
        bytes: 3,
        createdAt: 1,
      );
      await store.write(
        (tx) => tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
          'a',
          0,
          Uint8List.fromList([1, 2]),
        ]),
      );
      await expectLater(
        store.write(
          (tx) => tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
            'a',
            1,
            Uint8List.fromList([3, 4]),
          ]),
        ),
        throwsA(anything),
      );
      await expectLater(
        store.write(
          (tx) => tx.execute(
            "UPDATE media_chunks SET bytes=? WHERE asset_id='a' AND chunk_index=0",
            [
              Uint8List.fromList([1, 2, 3, 4]),
            ],
          ),
        ),
        throwsA(anything),
      );
      await store.write(
        (tx) =>
            tx.execute('INSERT OR REPLACE INTO media_chunks VALUES (?,?,?)', [
              'a',
              0,
              Uint8List.fromList([1, 2, 3]),
            ]),
      );
      await expectLater(
        store.write(
          (tx) =>
              tx.execute("UPDATE media_assets SET byte_length=1 WHERE id='a'"),
        ),
        throwsA(anything),
      );
      await expectLater(
        store.write(
          (tx) =>
              tx.execute("UPDATE media_assets SET state='Failed' WHERE id='a'"),
        ),
        throwsA(anything),
      );
      await store.write((tx) async {
        await tx.execute("DELETE FROM media_chunks WHERE asset_id='a'");
        await tx.execute("UPDATE media_assets SET state='Failed' WHERE id='a'");
      });
      await expectLater(
        store.write(
          (tx) => tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
            'a',
            0,
            Uint8List.fromList([1]),
          ]),
        ),
        throwsA(anything),
      );
      await store.close();
    },
  );

  test('corrupted encrypted data is not silently recreated', () async {
    final store = await EncryptedDatabase.open(file, keys, space: space);
    await store.close();
    final bytes = await file.readAsBytes();
    bytes[100] ^= 0x80;
    await file.writeAsBytes(bytes, flush: true);
    await expectLater(
      EncryptedDatabase.open(file, keys, space: space),
      throwsA(isA<StoreException>()),
    );
    expect(await file.readAsBytes(), bytes);
  });

  test(
    'initial migration requires measurable free space before creating a stage',
    () async {
      space.available = migrationSpaceReserve(0) - 1;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: space),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.storageFull,
          ),
        ),
      );
      expect(await file.exists(), isFalse);
      expect(await File('${file.path}.bootstrap').exists(), isFalse);
      space.fail = true;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: space),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.storageUnavailable,
          ),
        ),
      );
      expect(await File('${file.path}.bootstrap').exists(), isFalse);
    },
  );

  test(
    'upgrade preflight fails closed and preserves the old database',
    () async {
      var store = await EncryptedDatabase.open(file, keys, space: space);
      await store.write((tx) async {
        await tx.execute('DROP TRIGGER thumbnail_quota_insert');
        await tx.execute('DROP TRIGGER thumbnail_quota_update');
        await tx.execute('DROP TRIGGER failed_asset_has_no_thumbnails');
        await tx.execute('DROP TABLE IF EXISTS draw_intents');
        await tx.execute('DROP TABLE pending_guest_confirmation');
        await tx.execute('DROP TABLE guest_receipts');
        await tx.execute('DROP TABLE guest_correction_receipts');
        await tx.execute('UPDATE database_meta SET schema_version=3');
        await tx.execute('PRAGMA user_version=3');
        await tx.execute(
          "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('retained','admin',1,'{}')",
        );
      });
      await store.close();
      final original = await file.readAsBytes();
      space.available = 0;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: space),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.storageFull,
          ),
        ),
      );
      expect(await file.readAsBytes(), original);
      space.fail = true;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: space),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.storageUnavailable,
          ),
        ),
      );
      expect(await file.readAsBytes(), original);
      space.fail = false;
      space.available = migrationSpaceReserve(await file.length());
      store = await EncryptedDatabase.open(file, keys, space: space);
      expect(
        (await store.write((tx) => tx.select('PRAGMA user_version')))
            .single
            .values
            .single,
        8,
      );
      expect(
        (await store.write(
          (tx) => tx.select('SELECT action FROM audit_entries'),
        )).single['action'],
        'retained',
      );
      await store.close();
    },
  );

  test('current database opens without a migration space check', () async {
    var store = await EncryptedDatabase.open(file, keys, space: space);
    await store.close();
    space.fail = true;
    final calls = space.calls;
    store = await EncryptedDatabase.open(file, keys, space: space);
    expect(space.calls, calls);
    await store.close();
  });
}
