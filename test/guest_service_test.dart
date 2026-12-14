import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/data/database/schema.dart';
import 'package:ruffle/features/registration/application/guest_service.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:sqlite3/sqlite3.dart';

class Keys implements DatabaseKeyStore {
  String? key;
  @override
  Future<String?> read() async => key;
  @override
  Future<void> write(String value) async => key = value;
  @override
  Future<void> syncDirectory(String path) async {}
}

class Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String directory) async => 4000000000;
}

class Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

const a = '00000000-0000-4000-8000-000000000001';
const b = '00000000-0000-4000-8000-000000000002';
const c = '00000000-0000-4000-8000-000000000003';

void main() {
  late Directory dir;
  late EncryptedDatabase db;
  late AdminSession session;
  late GuestService service;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ruffle-guests-');
    db = await EncryptedDatabase.open(
      File('${dir.path}/test.db'),
      Keys(),
      space: Space(),
    );
    session = AdminSession(Credential());
    service = GuestService(
      db,
      AdminMutationExecutor(db, session),
      now: () => DateTime.utc(2026),
    );
    await db.write((tx) async {
      for (final id in ['e', 'other']) {
        await tx.execute(
          "INSERT INTO events VALUES (?, 'Synthetic event','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
          [id],
        );
      }
    });
  });
  tearDown(() async {
    session.dispose();
    await db.close();
    await dir.delete(recursive: true);
  });

  test('retry is idempotent, conflicts are rejected and duplicate names are allowed', () async {
    await service.append('e', ' Alice ', a);
    await service.append('e', 'Alice', a);
    await expectLater(
      service.append('e', 'Bob', a),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.conflict,
        ),
      ),
    );
    await expectLater(
      service.append('other', 'Alice', a),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.conflict,
        ),
      ),
    );
    await service.acknowledgeConfirmation(a);
    await service.append('e', 'Alice', b);
    expect((await service.summary('e')).remaining, 0);
    expect(
      await db.write((tx) => tx.select('SELECT id FROM guests')),
      hasLength(2),
    );
  });
  test('concurrent submissions cannot exceed capacity', () async {
    await db.write(
      (tx) => tx.execute("UPDATE events SET guest_capacity=1 WHERE id='e'"),
    );
    final results = await Future.wait([
      for (final token in [a, b])
        service
            .append('e', 'Name', token)
            .then((_) => true, onError: (_) => false),
    ]);
    expect(results.where((x) => x), hasLength(1));
    expect(
      await db.write((tx) => tx.select('SELECT id FROM guests')),
      hasLength(1),
    );
  });
  test('state and grapheme bounds are enforced', () async {
    await expectLater(service.append('e', ' ', a), throwsFormatException);
    await expectLater(service.append('e', 'x' * 129, a), throwsFormatException);
    await db.write(
      (tx) => tx.execute("UPDATE events SET lifecycle='Closed' WHERE id='e'"),
    );
    await expectLater(
      service.append('e', 'Name', a),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.closed,
        ),
      ),
    );
    await db.write(
      (tx) => tx.execute(
        "UPDATE events SET lifecycle='Open',locked_at=1 WHERE id='e'",
      ),
    );
    await expectLater(
      service.append('e', 'Name', a),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.locked,
        ),
      ),
    );
  });
  test('roster and corrections require admin and reject stale edits', () async {
    await service.append('e', 'Alice', a);
    expect(
      () => service.roster('e'),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
    expect(
      () => service.correct(
        'e',
        a,
        expectedName: 'Alice',
        expectedUpdatedAt: 0,
        requestId: c,
        name: 'Bob',
      ),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
    await session.authenticate();
    final guest = (await service.roster('e')).single;
    await service.correct(
      'e',
      guest.id,
      expectedName: guest.name,
      expectedUpdatedAt: guest.updatedAt,
      requestId: b,
      name: 'Bob',
    );
    await service.correct(
      'e',
      guest.id,
      expectedName: guest.name,
      expectedUpdatedAt: guest.updatedAt,
      requestId: b,
      name: 'Bob',
    );
    await expectLater(
      service.correct(
        'e',
        guest.id,
        expectedName: guest.name,
        expectedUpdatedAt: guest.updatedAt,
        requestId: b,
        name: 'Different',
      ),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.conflict,
        ),
      ),
    );
    await expectLater(
      service.correct(
        'e',
        guest.id,
        expectedName: guest.name,
        expectedUpdatedAt: guest.updatedAt,
        requestId: c,
        name: 'Other',
      ),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.stale,
        ),
      ),
    );
    await service.append('e', 'Alice', a);
    final edited = (await service.roster('e')).single;
    await service.correct(
      'e',
      edited.id,
      expectedName: edited.name,
      expectedUpdatedAt: edited.updatedAt,
      requestId: c,
    );
    await service.correct(
      'e',
      edited.id,
      expectedName: edited.name,
      expectedUpdatedAt: edited.updatedAt,
      requestId: c,
    );
    await service.append('e', 'Alice', a);
    expect(await service.roster('e'), isEmpty);
  });
  test('failed transaction rolls back guest and receipt', () async {
    await db.write(
      (tx) => tx.execute(
        "CREATE TRIGGER reject_guest_audit BEFORE INSERT ON audit_entries WHEN NEW.action='guest_append' BEGIN SELECT RAISE(ABORT, 'injected'); END",
      ),
    );
    await expectLater(service.append('e', 'Alice', a), throwsA(anything));
    expect(await db.write((tx) => tx.select('SELECT id FROM guests')), isEmpty);
    expect(
      await db.write(
        (tx) => tx.select('SELECT registration_token FROM guest_receipts'),
      ),
      isEmpty,
    );
  });
  test('failed correction rolls back both update and receipt', () async {
    await service.append('e', 'Alice', a);
    await session.authenticate();
    final guest = (await service.roster('e')).single;
    await db.write(
      (tx) => tx.execute(
        "CREATE TRIGGER reject_guest_edit BEFORE INSERT ON audit_entries WHEN NEW.action='guest_edit' BEGIN SELECT RAISE(ABORT, 'injected'); END",
      ),
    );
    await expectLater(
      service.correct(
        'e',
        guest.id,
        expectedName: guest.name,
        expectedUpdatedAt: guest.updatedAt,
        requestId: b,
        name: 'Bob',
      ),
      throwsA(anything),
    );
    expect((await service.roster('e')).single.name, 'Alice');
    expect(
      await db.write(
        (tx) => tx.select('SELECT request_id FROM guest_correction_receipts'),
      ),
      isEmpty,
    );
  });
  test('participant projections never contain roster names', () async {
    await service.append('e', 'Private synthetic name', a);
    expect((await service.summary('e')).name, 'Synthetic event');
    final events = await service.listEvents();
    expect(
      events.map((e) => e.name),
      isNot(contains('Private synthetic name')),
    );
  });

  test('v6 migration preserves guests and rolls back on schema conflict', () {
    final legacy = sqlite3.openInMemory();
    addTearDown(legacy.close);
    migrateDatabase(legacy);
    legacy.execute('DROP TABLE IF EXISTS draw_intents');
    legacy.execute('DROP TABLE pending_guest_confirmation');
    legacy.execute('UPDATE database_meta SET schema_version=6');
    legacy.execute('PRAGMA user_version=6');
    legacy.execute(
      "INSERT INTO events VALUES ('e','Event','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
    );
    legacy.execute(
      "INSERT INTO guests VALUES ('g','e','Original','legacy',1,1)",
    );
    legacy.execute(
      "INSERT INTO guest_receipts VALUES ('legacy','e','Original')",
    );
    legacy.execute('CREATE TABLE pending_guest_confirmation (invalid INTEGER)');
    expect(() => migrateDatabase(legacy), throwsA(isA<SqliteException>()));
    expect(legacy.select('PRAGMA user_version').single.values.single, 6);
    expect(legacy.select('SELECT name FROM guests').single['name'], 'Original');
    legacy.execute('DROP TABLE IF EXISTS draw_intents');
    legacy.execute('DROP TABLE pending_guest_confirmation');
    migrateDatabase(legacy);
    expect(legacy.select('PRAGMA user_version').single.values.single, 8);
    expect(legacy.select('SELECT * FROM pending_guest_confirmation'), isEmpty);
    expect(
      legacy
          .select('SELECT original_name FROM guest_receipts')
          .single['original_name'],
      'Original',
    );
  });

  test('wrong confirmation token cannot clear another saved entry', () async {
    await service.append('e', 'Synthetic guest', a);
    await service.acknowledgeConfirmation(b);
    expect(await service.pendingConfirmation(), a);
    await expectLater(
      service.append('e', 'Other guest', b),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.pending,
        ),
      ),
    );
    await service.acknowledgeConfirmation(a);
    await service.append('e', 'Other guest', b);
    expect(await service.pendingConfirmation(), b);
    await service.acknowledgeConfirmation(b);
    await expectLater(
      service.append('e', 'Third guest', c),
      throwsA(
        isA<GuestException>().having(
          (e) => e.failure,
          'failure',
          GuestFailure.capacity,
        ),
      ),
    );
  });

  test('v5 migration backfills immutable receipts for legacy rows', () {
    final legacy = sqlite3.openInMemory();
    addTearDown(legacy.close);
    migrateDatabase(legacy);
    legacy.execute('DROP TABLE IF EXISTS draw_intents');
    legacy.execute('DROP TABLE pending_guest_confirmation');
    legacy.execute('DROP TABLE guest_receipts');
    legacy.execute('DROP TABLE guest_correction_receipts');
    legacy.execute('UPDATE database_meta SET schema_version=5');
    legacy.execute('PRAGMA user_version=5');
    legacy.execute(
      "INSERT INTO events VALUES ('e','Event','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
    );
    legacy.execute(
      "INSERT INTO guests VALUES ('g','e','Original','legacy',1,1)",
    );
    migrateDatabase(legacy);
    legacy.execute("UPDATE guests SET name='Corrected' WHERE id='g'");
    legacy.execute("DELETE FROM guests WHERE id='g'");
    expect(
      legacy
          .select(
            "SELECT original_name FROM guest_receipts WHERE registration_token='legacy'",
          )
          .single['original_name'],
      'Original',
    );
    expect(
      () => legacy.execute("DELETE FROM guest_receipts"),
      throwsA(isA<SqliteException>()),
    );
  });
}
