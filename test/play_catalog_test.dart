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
    expect((await catalog.lookup('today'))?.kind, PlayKind.start);
    expect((await catalog.lookup('run'))?.kind, PlayKind.resume);
    expect(await catalog.lookup('past'), isNull);
    expect(await catalog.lookup('closed'), isNull);
    instant = DateTime.utc(2026, 1, 3);
    expect(await catalog.lookup('today'), isNull);
    expect((await catalog.lookup('run'))?.kind, PlayKind.resume);
  });
}
