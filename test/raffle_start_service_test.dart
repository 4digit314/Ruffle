import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';

import 'guest_service_test.dart' as fixture;

const request = '00000000-0000-4000-8000-000000000001';
const otherRequest = '00000000-0000-4000-8000-000000000002';

void main() {
  late Directory dir;
  late EncryptedDatabase db;
  late RaffleStartService service;
  var instant = DateTime.utc(2026, 1, 1);
  setUp(() async {
    instant = DateTime.utc(2026, 1, 1);
    dir = await Directory.systemTemp.createTemp('ruffle-start-');
    db = await EncryptedDatabase.open(
      File('${dir.path}/test.db'),
      fixture.Keys(),
      space: fixture.Space(),
    );
    service = RaffleStartService(db, now: () => instant);
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('e','Synthetic','org','','2026-01-01','23:59','UTC',0,'GB','city',1,1,'Open',0,NULL,0,1,1)",
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,103)");
      await tx.execute(
        "INSERT INTO guests VALUES ('g','e','Private synthetic name','guest-token',1,1)",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','e','background',0,NULL,'bundled',1000)",
      );
      await tx.execute(
        "INSERT INTO settings VALUES ('global','default',0,'{\"brightness\":75}')",
      );
    });
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test(
    'Android readiness rejects unsupported media without locking the event',
    () async {
      await expectLater(
        service.start('e', 0, request, requireAndroidPlayback: true),
        throwsA(
          isA<StartException>().having(
            (e) => e.failure,
            'failure',
            StartFailure.invalidConfiguration,
          ),
        ),
      );
      final state = await db.write(
        (tx) => tx.select("SELECT locked_at,version FROM events WHERE id='e'"),
      );
      expect(state.single['locked_at'], isNull);
      expect(state.single['version'], 0);
      expect(
        await db.write((tx) => tx.select('SELECT id FROM raffle_runs')),
        isEmpty,
      );
      await db.write(
        (tx) => tx.execute(
          "DELETE FROM media_assignments WHERE owner_type='event' AND owner_id='e'",
        ),
      );
      expect(
        (await service.start('e', 0, request, requireAndroidPlayback: true)).id,
        request,
      );
    },
  );

  test(
    'start freezes configuration and retries preserve the same run and pool',
    () async {
      final first = await service.start('e', 0, request);
      expect(first.resumed, isFalse);
      final rows = await db.write(
        (tx) => tx.select('SELECT * FROM raffle_runs'),
      );
      final snapshot = jsonDecode(
        rows.single['snapshot_json'] as String,
      ) as Map<String, dynamic>;
      expect(snapshot['ranges'], [
        [101, 103],
      ]);
      expect(snapshot['media'], hasLength(1));
      expect(snapshot['settings'], {'brightness': 75, 'audio': 75});
      expect(jsonEncode(snapshot), isNot(contains('Private synthetic name')));
      final pool = await db.write(
        (tx) => tx.select(
          'SELECT position,ticket_number FROM remaining_tickets ORDER BY position',
        ),
      );
      expect(pool.map((e) => e['ticket_number']), [101, 102, 103]);
      expect(
        (await db.write(
          (tx) => tx.select('SELECT locked_at,version FROM events'),
        )).single['version'],
        1,
      );
      instant = DateTime.utc(2027);
      expect((await service.start('e', 0, request)).resumed, isTrue);
      expect((await service.start('e', 1, otherRequest)).id, request);
      expect(
        await db.write(
          (tx) => tx.select(
            'SELECT position,ticket_number FROM remaining_tickets ORDER BY position',
          ),
        ),
        pool,
      );
      await expectLater(
        service.start('e', 1, request),
        throwsA(
          isA<StartException>().having(
            (e) => e.failure,
            'failure',
            StartFailure.requestConflict,
          ),
        ),
      );
    },
  );

  test(
    'failure while inserting the pool rolls back run, lock, and audit',
    () async {
      await db.write(
        (tx) => tx.execute(
          "CREATE TRIGGER reject_ticket BEFORE INSERT ON remaining_tickets WHEN NEW.ticket_number=102 BEGIN SELECT RAISE(ABORT,'synthetic failure'); END",
        ),
      );
      await expectLater(service.start('e', 0, request), throwsA(anything));
      expect(
        await db.write((tx) => tx.select('SELECT id FROM raffle_runs')),
        isEmpty,
      );
      expect(
        await db.write(
          (tx) => tx.select('SELECT position FROM remaining_tickets'),
        ),
        isEmpty,
      );
      expect(
        await db.write((tx) => tx.select('SELECT sequence FROM audit_entries')),
        isEmpty,
      );
      expect(
        (await db.write(
          (tx) => tx.select('SELECT locked_at,version FROM events'),
        )).single['locked_at'],
        isNull,
      );
      await db.write((tx) => tx.execute('DROP TRIGGER reject_ticket'));
      expect((await service.start('e', 0, request)).resumed, isFalse);
    },
  );

  test('stale and past unstarted events do not lock', () async {
    await expectLater(
      service.start('e', 1, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.stale,
        ),
      ),
    );
    instant = DateTime.utc(2026, 1, 2);
    await expectLater(
      service.start('e', 0, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.dateIneligible,
        ),
      ),
    );
    expect(
      (await db.write((tx) => tx.select('SELECT locked_at FROM events')))
          .single['locked_at'],
      isNull,
    );
  });

  test('future unstarted events cannot start early', () async {
    instant = DateTime.utc(2025, 12, 31, 23, 59);
    await expectLater(
      service.start('e', 0, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.dateIneligible,
        ),
      ),
    );
    expect(
      (await db.write((tx) => tx.select('SELECT locked_at FROM events')))
          .single['locked_at'],
      isNull,
    );
  });

  test('simultaneous starts create one run and reject reused tokens', () async {
    final results = await Future.wait([
      service.start('e', 0, request),
      service.start('e', 0, otherRequest),
    ]);
    expect(results.map((e) => e.id).toSet(), hasLength(1));
    expect(results.where((e) => !e.resumed), hasLength(1));
    expect(
      await db.write((tx) => tx.select('SELECT id FROM raffle_runs')),
      hasLength(1),
    );
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO events VALUES ('other','Synthetic','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',1,1,'Open',0,NULL,0,1,1)",
      ),
    );
    final used = results.first.id;
    await expectLater(
      service.start('other', 0, used),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.requestConflict,
        ),
      ),
    );
  });

  test('event-local date applies and resume rejects a damaged pool', () async {
    instant = DateTime.utc(2026, 1, 1, 12);
    await db.write(
      (tx) => tx.execute(
        "UPDATE events SET event_date='2026-01-02', zone_id='Pacific/Auckland' WHERE id='e'",
      ),
    );
    await service.start('e', 0, request);
    await db.write(
      (tx) => tx.execute(
        'DELETE FROM remaining_tickets WHERE run_id=? AND position=1',
        [request],
      ),
    );
    await expectLater(
      service.start('e', 0, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.corrupt,
        ),
      ),
    );
  });

  test(
    'effective settings and media remain frozen when global defaults change',
    () async {
      await db.write(
        (tx) => tx.execute(
          "INSERT INTO settings VALUES ('event','e',0,'{\"brightness\":50}')",
        ),
      );
      await service.start('e', 0, request);
      final before = (await db.write(
        (tx) => tx.select('SELECT snapshot_json FROM raffle_runs'),
      )).single['snapshot_json'];
      final snapshot = jsonDecode(before as String) as Map<String, dynamic>;
      expect(snapshot['settings'], {'brightness': 50, 'audio': 75});
      await db.write(
        (tx) => tx.execute(
          "UPDATE settings SET validated_json='{\"brightness\":20}' WHERE scope='global'",
        ),
      );
      expect(
        (await db.write(
          (tx) => tx.select('SELECT snapshot_json FROM raffle_runs'),
        )).single['snapshot_json'],
        before,
      );
      expect((await service.start('e', 0, request)).resumed, isTrue);
    },
  );

  test(
    'resume rejects out-of-range ticket even when pool remains dense',
    () async {
      await service.start('e', 0, request);
      await db.write(
        (tx) => tx.execute(
          'UPDATE remaining_tickets SET ticket_number=999 WHERE run_id=? AND position=1',
          [request],
        ),
      );
      await expectLater(
        service.start('e', 0, request),
        throwsA(
          isA<StartException>().having(
            (e) => e.failure,
            'failure',
            StartFailure.corrupt,
          ),
        ),
      );
    },
  );

  test('retry reports a damaged receipt as corruption', () async {
    await service.start('e', 0, request);
    await db.write((tx) async {
      await tx.execute('DROP TRIGGER run_snapshot_immutable');
      await tx.execute(
        "UPDATE raffle_runs SET snapshot_json='broken' WHERE id=?",
        [request],
      );
    });
    await expectLater(
      service.start('e', 0, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.corrupt,
        ),
      ),
    );
  });

  test(
    'resume rejects an unacknowledged draw without a pending pointer',
    () async {
      await service.start('e', 0, request);
      await db.write((tx) async {
        await tx.execute(
          'DELETE FROM remaining_tickets WHERE run_id=? AND position=2',
          [request],
        );
        await tx.execute(
          "INSERT INTO draws VALUES ('draw',?,0,103,'draw-request',1,NULL)",
          [request],
        );
        await tx.execute('UPDATE raffle_runs SET draw_count=1 WHERE id=?', [
          request,
        ]);
      });
      await expectLater(
        service.start('e', 0, request),
        throwsA(
          isA<StartException>().having(
            (e) => e.failure,
            'failure',
            StartFailure.corrupt,
          ),
        ),
      );
    },
  );

  test('invalid effective presentation levels roll back first Play', () async {
    await db.write(
      (tx) => tx.execute(
        "UPDATE settings SET validated_json='{\"brightness\":101}' WHERE scope='global'",
      ),
    );
    await expectLater(
      service.start('e', 0, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.invalidConfiguration,
        ),
      ),
    );
    final state = (await db.write(
      (tx) => tx.select(
        'SELECT locked_at,(SELECT count(*) FROM raffle_runs) AS runs FROM events WHERE id=?',
        ['e'],
      ),
    )).single;
    expect(state['locked_at'], isNull);
    expect(state['runs'], 0);
  });

  test('resume rejects damaged frozen media references', () async {
    await service.start('e', 0, request);
    await db.write((tx) async {
      await tx.execute('DROP TRIGGER assignments_locked_delete');
      await tx.execute(
        "DELETE FROM media_assignments WHERE owner_type='event' AND owner_id='e'",
      );
    });
    await expectLater(
      service.start('e', 0, request),
      throwsA(
        isA<StartException>().having(
          (e) => e.failure,
          'failure',
          StartFailure.corrupt,
        ),
      ),
    );
  });

  test('recovery handles the maximum number of disjoint ranges', () async {
    await db.write((tx) async {
      await tx.execute("DELETE FROM ticket_ranges WHERE event_id='e'");
      for (var i = 0; i < 1000; i++) {
        final start = i * 101 + 1;
        await tx.execute('INSERT INTO ticket_ranges VALUES (?, ?, ?, ?)', [
          'e',
          i,
          start,
          start + 99,
        ]);
      }
    });
    await service.start('e', 0, request);
    final clock = Stopwatch()..start();
    expect((await service.start('e', 0, request)).resumed, isTrue);
    clock.stop();
    // Host-only observation; this does not establish device performance.
    // ignore: avoid_print
    print(
      'WP13 synthetic 1000-range recovery: ${clock.elapsedMilliseconds} ms',
    );
  });

  test(
    'inherits global event media by role and freezes all inherited entries',
    () async {
      await db.write((tx) async {
        await tx.execute(
          "DELETE FROM media_assignments WHERE owner_type='event' AND owner_id='e'",
        );
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('global','event-default','background',0,NULL,'first',10000)",
        );
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('global','event-default','background',1,NULL,'second',10000)",
        );
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('global','event-default','celebration',0,NULL,'global-sound',NULL)",
        );
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('event','e','celebration',0,NULL,'event-sound',NULL)",
        );
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('global','home','background',0,NULL,'home-only',10000)",
        );
      });
      await service.start('e', 0, request);
      final before =
          (await db.write(
                (tx) => tx.select('SELECT snapshot_json FROM raffle_runs'),
              )).single['snapshot_json']
              as String;
      final media =
          (jsonDecode(before) as Map<String, dynamic>)['media']
              as List<dynamic>;
      expect(media.map((item) => item['bundled_asset_key']), [
        'first',
        'second',
        'event-sound',
      ]);
      await db.write(
        (tx) => tx.execute(
          "UPDATE media_assignments SET bundled_asset_key='changed' WHERE owner_type='global' AND owner_id='event-default'",
        ),
      );
      expect(
        (await db.write(
          (tx) => tx.select('SELECT snapshot_json FROM raffle_runs'),
        )).single['snapshot_json'],
        before,
      );
      expect((await service.start('e', 0, request)).resumed, isTrue);
    },
  );

  test(
    'failure after inheritance rolls back copied assignments and lock',
    () async {
      await db.write((tx) async {
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('global','event-default','celebration',0,NULL,'global-sound',NULL)",
        );
        await tx.execute(
          "CREATE TRIGGER reject_inherited_start BEFORE INSERT ON raffle_runs BEGIN SELECT RAISE(ABORT,'synthetic failure'); END",
        );
      });
      await expectLater(service.start('e', 0, request), throwsA(anything));
      final rows = await db.write(
        (tx) => tx.select(
          "SELECT role FROM media_assignments WHERE owner_type='event' AND owner_id='e' ORDER BY role",
        ),
      );
      expect(rows.map((row) => row['role']), ['background']);
      expect(
        (await db.write(
          (tx) => tx.select("SELECT locked_at FROM events WHERE id='e'"),
        )).single['locked_at'],
        isNull,
      );
    },
  );

  test('initialises the maximum pool without losing tickets', () async {
    await db.write(
      (tx) => tx.execute(
        "UPDATE ticket_ranges SET start_number=1,end_number=100000 WHERE event_id='e'",
      ),
    );
    final clock = Stopwatch()..start();
    await service.start('e', 0, request);
    clock.stop();
    final result = (await db.write(
      (tx) => tx.select(
        'SELECT count(*) AS n,min(position) AS lo,max(position) AS hi FROM remaining_tickets',
      ),
    )).single;
    expect(result['n'], 100000);
    expect(result['lo'], 0);
    expect(result['hi'], 99999);
    // Host-only measurement; device performance remains an explicit gate.
    // ignore: avoid_print
    print(
      'WP13 synthetic 100000-ticket start: ${clock.elapsedMilliseconds} ms',
    );
  });
}
