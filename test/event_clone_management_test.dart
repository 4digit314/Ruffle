import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/events/application/event_service.dart';
import 'package:ruffle/features/events/domain/event_draft.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

import 'event_lifecycle_service_test.dart' as fixture;

void main() {
  test('clone snapshot is unsaved and copies media atomically without history', () async {
    final directory = await Directory.systemTemp.createTemp(
      'ruffle-wp11-clone-',
    );
    final db = await EncryptedDatabase.open(
      File('${directory.path}/events.db'),
      fixture.Keys(),
      space: fixture.Space(),
    );
    final session = AdminSession(fixture.Credential());
    addTearDown(() async {
      session.dispose();
      await db.close();
      await directory.delete(recursive: true);
    });
    await session.authenticate();
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('source','100% ÉCOLE Sale','Organiser','','2026-01-01','12:00','UTC',0,'GB','London',10,1,'Open',0,NULL,0,1,1)",
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('source',0,1,10)");
      await tx.execute(
        "INSERT INTO guests VALUES ('guest','source','Synthetic','token',1,1)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','source','background',0,NULL,'bundled',1000)",
      );
      await tx.execute(
        "UPDATE events SET lifecycle='Closed', archived=1, locked_at=123 WHERE id='source'",
      );
      await tx.execute(
        "INSERT INTO raffle_runs VALUES ('source-run','source',1,1,1,NULL,1,'hash','{}',1,1)",
      );
      await tx.execute(
        "INSERT INTO draws VALUES ('source-draw','source-run',0,7,'source-request',2,3)",
      );
    });
    final service = EventService(
      AdminMutationExecutor(db, session),
      now: () => DateTime.utc(2026, 1, 1),
    );
    final template = await service.cloneTemplate('source');
    expect(template.fields['name'], '100% ÉCOLE Sale');
    expect(template.ranges.single.end, 10);
    expect(template.media.single.bundledAssetKey, 'bundled');
    expect(
      await db.write((tx) => tx.select('SELECT * FROM events')),
      hasLength(1),
    );
    expect(await service.listManagement(search: '%'), isEmpty);
    expect(
      await service.listManagement(search: 'école', includeArchived: true),
      hasLength(1),
    );
    expect(
      await service.listManagement(search: '%', includeArchived: true),
      hasLength(1),
    );
    expect(
      await service.listManagement(search: '_', includeArchived: true),
      isEmpty,
    );
    expect(
      await service.listManagement(search: '%', includeArchived: true),
      hasLength(1),
    );
    expect(
      await service.listManagement(
        includeArchived: true,
        lifecycle: 'Closed',
        dateFilter: 'Today',
      ),
      hasLength(1),
    );
    expect(
      await service.listManagement(includeArchived: true, lifecycle: 'Open'),
      isEmpty,
    );
    expect(
      await service.listManagement(includeArchived: true, dateFilter: 'Past'),
      isEmpty,
    );
    expect(
      await service.listManagement(
        includeArchived: true,
        dateFilter: 'Upcoming',
      ),
      isEmpty,
    );
    final zones = EventTimeZones();
    final draft = EventDraft(
      name: '100% Sale copy',
      organiser: 'Organiser',
      description: '',
      wallTime: DateTime.utc(2026, 2, 1, 12),
      zoneId: 'UTC',
      selectedOffset: 0,
      countryCode: 'GB',
      city: 'London',
      guestCapacity: 10,
      prizeCount: 1,
      tickets: TicketRanges.fromRanges(template.ranges),
      zones: zones,
    );
    const id = '12345678-1234-4abc-8def-123456789abc';
    await service.create(id, draft, media: template.media);
    await service.create(id, draft, media: template.media);
    final event = (await db.write(
      (tx) => tx.select(
        'SELECT lifecycle,archived,locked_at FROM events WHERE id=?',
        [id],
      ),
    )).single;
    expect(event['lifecycle'], 'Open');
    expect(event['archived'], 0);
    expect(event['locked_at'], isNull);
    expect(
      await db.write(
        (tx) => tx.select('SELECT * FROM guests WHERE event_id=?', [id]),
      ),
      isEmpty,
    );
    expect(
      await db.write(
        (tx) => tx.select('SELECT * FROM raffle_runs WHERE event_id=?', [id]),
      ),
      isEmpty,
    );
    expect(
      await db.write(
        (tx) => tx.select(
          "SELECT * FROM media_assignments WHERE owner_type='event' AND owner_id=?",
          [id],
        ),
      ),
      hasLength(1),
    );
    expect(
      await db.write(
        (tx) => tx.select(
          'SELECT d.id FROM draws d JOIN raffle_runs r ON r.id=d.run_id WHERE r.event_id=?',
          [id],
        ),
      ),
      isEmpty,
    );
    expect(
      await db.write(
        (tx) => tx.select('SELECT id FROM draws WHERE id=?', ['source-draw']),
      ),
      hasLength(1),
    );
    expect(await service.listManagement(search: 'sale'), hasLength(1));
    // A queued create must use the caller's media at invocation time for both
    // the receipt and the persisted assignments, even if the list changes.
    final entered = Completer<void>();
    final release = Completer<void>();
    final blocker = db.write((tx) async {
      entered.complete();
      await release.future;
    });
    await entered.future;
    final mutableMedia = [...template.media];
    const queuedId = '12345678-1234-4abc-8def-123456789abd';
    final queuedCreate = service.create(queuedId, draft, media: mutableMedia);
    mutableMedia.clear();
    release.complete();
    await blocker;
    await queuedCreate;
    await service.create(queuedId, draft, media: template.media);
    expect(
      await db.write(
        (tx) => tx.select(
          "SELECT * FROM media_assignments WHERE owner_type='event' AND owner_id=?",
          [queuedId],
        ),
      ),
      hasLength(1),
    );

    session.lock();
    expect(
      () => service.cloneTemplate('source'),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
  });
}
