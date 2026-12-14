import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/presentation_defaults_service.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;

void main() {
  test('presentation defaults require admin, preserve other settings and reject stale edits', () async {
    final directory = await Directory.systemTemp.createTemp(
      'ruffle-presentation-default-',
    );
    final db = await EncryptedDatabase.open(
      File('${directory.path}/data.db'),
      fixture.Keys(),
      space: fixture.Space(),
    );
    final session = AdminSession(fixture.Credential());
    addTearDown(() async {
      session.dispose();
      await db.close();
      await directory.delete(recursive: true);
    });
    final service = PresentationDefaultsService(
      AdminMutationExecutor(db, session),
      now: () => DateTime.utc(2026),
    );
    expect(() => service.read(), throwsA(isA<AdminAuthenticationRequired>()));
    await session.authenticate();
    final initial = await service.read();
    expect(
      (initial.version, initial.brightness, initial.audio),
      (0, 75.0, 75.0),
    );
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO settings VALUES ('global','default',0,'{\"other\":true}')",
      ),
    );
    await service.save(expectedVersion: 0, brightness: 45, audio: 60);
    final saved = await service.read();
    expect((saved.version, saved.brightness, saved.audio), (1, 45.0, 60.0));
    final rows = await db.write(
      (tx) =>
          tx.select("SELECT validated_json FROM settings WHERE scope='global'"),
    );
    expect(
      (jsonDecode(rows.single['validated_json'] as String) as Map)['other'],
      isTrue,
    );
    await expectLater(
      service.save(expectedVersion: 0, brightness: 30, audio: 40),
      throwsStateError,
    );
    expect(
      () => service.save(expectedVersion: 1, brightness: double.nan, audio: 40),
      throwsFormatException,
    );
    final results = await Future.wait([
      service
          .save(expectedVersion: 1, brightness: 10, audio: 20)
          .then((_) => true, onError: (_) => false),
      service
          .save(expectedVersion: 1, brightness: 20, audio: 30)
          .then((_) => true, onError: (_) => false),
    ]);
    expect(results.where((value) => value), hasLength(1));
    expect((await service.read()).version, 2);
    final audit = await db.write(
      (tx) => tx.select(
        "SELECT action FROM audit_entries WHERE action='presentation_defaults_update'",
      ),
    );
    expect(audit, hasLength(2));
    session.lock();
    expect(() => service.read(), throwsA(isA<AdminAuthenticationRequired>()));
  });
}
