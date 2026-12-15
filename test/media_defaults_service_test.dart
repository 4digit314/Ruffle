import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;

void main() {
  test('default playlists require admin and replacement is atomic', () async {
    final directory = await Directory.systemTemp.createTemp(
      'ruffle-media-default-',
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
    final service = MediaDefaultsService(
      AdminMutationExecutor(db, session),
      now: () => DateTime.utc(2026),
    );
    const initial = [
      DefaultEventMedia(
        role: 'background',
        position: 0,
        bundledKey: 'ruffle.still',
        dwellMs: 10000,
      ),
    ];
    expect(
      () => service.replaceEventDefaults(initial, expectedVersion: 0),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
    await session.authenticate();
    await service.replaceEventDefaults(initial, expectedVersion: 0);
    await expectLater(
      service.replaceEventDefaults(const [
        DefaultEventMedia(role: 'background', position: 0, assetId: 'missing'),
      ], expectedVersion: 1),
      throwsA(anything),
    );
    var rows = await db.write(
      (tx) => tx.select(
        "SELECT bundled_asset_key FROM media_assignments WHERE owner_type='global' AND owner_id='event-default'",
      ),
    );
    expect(rows.single['bundled_asset_key'], 'ruffle.still');
    await expectLater(
      service.replaceEventDefaults(const [
        DefaultEventMedia(
          role: 'background',
          position: 1,
          bundledKey: 'invalid',
        ),
      ], expectedVersion: 1),
      throwsFormatException,
    );
    rows = await db.write(
      (tx) => tx.select(
        "SELECT bundled_asset_key FROM media_assignments WHERE owner_type='global' AND owner_id='event-default'",
      ),
    );
    expect(rows.single['bundled_asset_key'], 'ruffle.still');
    final current = await service.readEventDefaults();
    expect(current.version, 1);
    expect(current.entries.single.bundledKey, 'ruffle.still');
    await expectLater(
      service.replaceEventDefaults(const [], expectedVersion: 0),
      throwsStateError,
    );
    final outcomes = await Future.wait([
      service
          .replaceEventDefaults(initial, expectedVersion: 1)
          .then((_) => true, onError: (_) => false),
      service
          .replaceEventDefaults(const [], expectedVersion: 1)
          .then((_) => true, onError: (_) => false),
    ]);
    expect(outcomes.where((value) => value), hasLength(1));
    expect((await service.readEventDefaults()).version, 2);
    final audit = await db.write(
      (tx) => tx.select(
        "SELECT action FROM audit_entries WHERE action='media_defaults_replace'",
      ),
    );
    expect(audit, hasLength(2));
    session.lock();
    expect(
      () => service.replaceEventDefaults(const [], expectedVersion: 2),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
  });
}
