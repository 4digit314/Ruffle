import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/play_catalog.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';

import 'guest_service_test.dart' as fixture;

void main() {
  test('catalog separates today and past resume without guest data', () async {
    final directory = await Directory.systemTemp.createTemp('ruffle-play-');
    final db = await EncryptedDatabase.open(
      File('${directory.path}/data.db'),
      fixture.Keys(),
      space: fixture.Space(),
    );
    addTearDown(() async {
      await db.close();
      await directory.delete(recursive: true);
    });
    await db.write((tx) async {
      for (final id in ['today', 'past', 'run', 'closed']) {
        final day = id == 'today' || id == 'closed'
            ? '2026-01-02'
            : '2026-01-01';
        final state = id == 'closed' ? 'Closed' : 'Open';
        await tx.execute(
          "INSERT INTO events VALUES (?, ?, 'org','','$day','23:59','Pacific/Auckland',0,'GB','city',1,1,?,0,NULL,0,1,1)",
          [id, id, state],
        );
        await tx.execute('INSERT INTO ticket_ranges VALUES (?,0,1,1)', [id]);
      }
      await tx.execute(
        "INSERT INTO guests VALUES ('guest','today','Private person','token',1,1)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','today','background',0,NULL,'synthetic-bundled',10000)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('global','event-default','background',0,NULL,'overridden',10000)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('global','event-default','sound',0,NULL,'default-sound',NULL)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('global','home','sound',0,NULL,'home-only',NULL)",
      );
    });
    var instant = DateTime.utc(2026, 1, 1);
    final service = RaffleStartService(db, now: () => instant);
    await service.start('run', 0, '00000000-0000-4000-8000-000000000001');
    instant = DateTime.utc(2026, 1, 1, 12);
    final catalog = PlayCatalog(db, now: () => instant);
    final page = await catalog.list();
    expect(page.events.map((e) => e.id), containsAll(['today', 'run']));
    expect(page.events.map((e) => e.id), isNot(contains('past')));
    expect(page.events.map((e) => e.id), isNot(contains('closed')));
    expect(
      page.events.singleWhere((e) => e.id == 'today').kind,
      PlayKind.start,
    );
    expect(page.events.singleWhere((e) => e.id == 'run').kind, PlayKind.resume);
    expect(page.events.map((e) => e.name), isNot(contains('Private person')));
    final preview = await catalog.preview('today');
    expect(preview?.ticketCount, 1);
    expect(preview?.prizeCount, 1);
    expect(preview?.media.map((item) => item.bundledKey), [
      'synthetic-bundled',
      'default-sound',
    ]);
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('global','event-default','new-role',0,NULL,'added-after-start',NULL)",
      );
    });
    final resumed = await catalog.preview('run');
    expect(resumed?.media.map((item) => item.bundledKey), [
      'overridden',
      'default-sound',
    ]);
    expect(
      (await catalog.preview('today'))?.media.map((item) => item.bundledKey),
      contains('added-after-start'),
    );
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('asset','image',0,'image/png','Ready',1)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','today','celebration',0,'asset',NULL,NULL)",
      );
    });
    final withAsset = await catalog.preview('today');
    expect(
      withAsset?.media.singleWhere((item) => item.assetId == 'asset').mime,
      'image/png',
    );
    await db.write((tx) async {
      await tx.execute('DROP TRIGGER ready_asset_immutable');
      await tx.execute('DROP TRIGGER assigned_asset_stays_ready');
      await tx.execute(
        "UPDATE media_assets SET state='Failed' WHERE id='asset'",
      );
    });
    expect(await catalog.preview('today'), isNull);
    expect(
      (await db.write(
        (tx) => tx.select("SELECT locked_at FROM events WHERE id='today'"),
      )).single['locked_at'],
      isNull,
    );
    expect(await catalog.preview('past'), isNull);
    expect((await catalog.lookup('today'))?.kind, PlayKind.start);
    expect((await catalog.lookup('run'))?.kind, PlayKind.resume);
    expect(await catalog.lookup('past'), isNull);
    expect(await catalog.lookup('closed'), isNull);
    instant = DateTime.utc(2026, 1, 3);
    expect(await catalog.lookup('today'), isNull);
    expect((await catalog.lookup('run'))?.kind, PlayKind.resume);
  });
}
