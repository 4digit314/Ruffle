import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/events/application/event_service.dart';
import 'package:ruffle/features/events/domain/event_draft.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

class _Keys implements DatabaseKeyStore {
  String? key;
  @override
  Future<String?> read() async => key;
  @override
  Future<void> write(String value) async {
    key = value;
  }

  @override
  Future<void> syncDirectory(String path) async {}
}

class _Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String directory) async => 4000000000;
}

class _Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

void main() {
  test('empty location survives encrypted create and reload', () async {
    final directory = await Directory.systemTemp.createTemp(
      'ruffle-optional-location-',
    );
    final db = await EncryptedDatabase.open(
      File('${directory.path}/events.db'),
      _Keys(),
      space: _Space(),
    );
    final session = AdminSession(_Credential());
    addTearDown(() async {
      session.dispose();
      await db.close();
      await directory.delete(recursive: true);
    });
    await session.authenticate();
    final service = EventService(
      AdminMutationExecutor(db, session),
      now: () => DateTime.utc(2027),
    );
    final zones = EventTimeZones();
    const id = '22345678-1234-4abc-8def-123456789abc';
    await service.create(
      id,
      EventDraft(
        name: 'Synthetic optional location',
        organiser: 'Organiser',
        description: '',
        wallTime: DateTime.utc(2027, 1, 1, 23, 30),
        zoneId: 'UTC',
        selectedOffset: 0,
        countryCode: '',
        city: '',
        guestCapacity: 0,
        prizeCount: 1,
        tickets: TicketRanges.fromCount(101, 10),
        zones: zones,
      ),
    );
    final loaded = await service.load(id, zones);
    expect(loaded.draft.countryCode, isEmpty);
    expect(loaded.draft.city, isEmpty);
    expect(loaded.draft.wallTime, DateTime.utc(2027, 1, 1, 23, 30));
    await service.update(
      id,
      loaded.version,
      EventDraft(
        name: loaded.draft.name,
        organiser: loaded.draft.organiser,
        description: '',
        wallTime: loaded.draft.wallTime,
        zoneId: 'UTC',
        selectedOffset: 0,
        countryCode: 'unspecified',
        city: 'Venue ' * 30,
        guestCapacity: 0,
        prizeCount: 1,
        tickets: loaded.draft.tickets,
        zones: zones,
      ),
    );
    final updated = await service.load(id, zones);
    expect(updated.draft.countryCode, 'UNSPECIFIED');
    expect(updated.draft.city, ('Venue ' * 30).trim());
  });
  test(
    'admin create and versioned edit are atomic and enforce capacity',
    () async {
      final dir = await Directory.systemTemp.createTemp('ruffle-events-');
      final db = await EncryptedDatabase.open(
        File('${dir.path}/events.db'),
        _Keys(),
        space: _Space(),
      );
      final session = AdminSession(_Credential());
      addTearDown(() async {
        session.dispose();
        await db.close();
        await dir.delete(recursive: true);
      });
      final service = EventService(
        AdminMutationExecutor(db, session),
        now: () => DateTime.utc(2026),
      );
      final zones = EventTimeZones();
      EventDraft draft(String name, int capacity) => EventDraft(
        name: name,
        organiser: 'Organiser',
        description: '',
        wallTime: DateTime.utc(2026, 1, 1, 12),
        zoneId: 'UTC',
        selectedOffset: 0,
        countryCode: 'GB',
        city: 'London',
        guestCapacity: capacity,
        prizeCount: 1,
        tickets: TicketRanges.fromCount(101, 100),
        zones: zones,
      );
      expect(
        () => service.create(
          '12345678-1234-4abc-8def-123456789abc',
          draft('First', 1),
        ),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      await session.authenticate();
      await service.create(
        '12345678-1234-4abc-8def-123456789abc',
        draft('First', 1),
      );
      await service.create(
        '12345678-1234-4abc-8def-123456789abc',
        draft('First', 1),
      );
      await expectLater(
        service.create(
          '12345678-1234-4abc-8def-123456789abc',
          draft('Other', 1),
        ),
        throwsA(isA<EventWriteException>()),
      );
      await db.write(
        (tx) => tx.execute(
          "INSERT INTO guests VALUES ('guest','12345678-1234-4abc-8def-123456789abc','Guest','token',1,1)",
        ),
      );
      await expectLater(
        service.update(
          '12345678-1234-4abc-8def-123456789abc',
          0,
          draft('Second', 0),
        ),
        throwsA(isA<EventWriteException>()),
      );
      await service.update(
        '12345678-1234-4abc-8def-123456789abc',
        0,
        draft('Second', 1),
      );
      await service.create(
        '12345678-1234-4abc-8def-123456789abc',
        draft('First', 1),
      );
      final loaded = await service.load(
        '12345678-1234-4abc-8def-123456789abc',
        zones,
      );
      expect(loaded.draft.name, 'Second');
      expect(loaded.draft.organiser, 'Organiser');
      expect(loaded.draft.description, '');
      expect(loaded.draft.wallTime, DateTime.utc(2026, 1, 1, 12));
      expect(loaded.draft.zoneId, 'UTC');
      expect(loaded.draft.selectedOffset, 0);
      expect(loaded.draft.countryCode, 'GB');
      expect(loaded.draft.city, 'London');
      expect(loaded.draft.guestCapacity, 1);
      expect(loaded.draft.prizeCount, 1);
      expect(loaded.draft.tickets.ranges.single.end, 200);
      expect(loaded.version, 1);
      await expectLater(
        service.update(
          '12345678-1234-4abc-8def-123456789abc',
          0,
          draft('Stale', 1),
        ),
        throwsA(isA<EventWriteException>()),
      );
      final events = await db.write(
        (tx) => tx.select('SELECT name,version FROM events'),
      );
      expect(events.single['name'], 'Second');
      expect(events.single['version'], 1);
      expect(
        await db.write((tx) => tx.select('SELECT * FROM ticket_ranges')),
        hasLength(1),
      );
      expect(
        await db.write((tx) => tx.select('SELECT * FROM audit_entries')),
        hasLength(2),
      );
      await db.write(
        (tx) => tx.execute(
          "CREATE TRIGGER synthetic_range_failure BEFORE INSERT ON ticket_ranges WHEN NEW.ordinal=1 BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END",
        ),
      );
      final interrupted = EventDraft(
        name: 'Uncommitted',
        organiser: 'Organiser',
        description: '',
        wallTime: DateTime.utc(2026, 1, 1, 12),
        zoneId: 'UTC',
        selectedOffset: 0,
        countryCode: 'GB',
        city: 'London',
        guestCapacity: 1,
        prizeCount: 1,
        tickets: TicketRanges.fromRanges([
          const TicketRange(1, 2),
          const TicketRange(5, 6),
        ]),
        zones: zones,
      );
      await expectLater(
        service.update('12345678-1234-4abc-8def-123456789abc', 1, interrupted),
        throwsA(anything),
      );
      final intact = await service.load(
        '12345678-1234-4abc-8def-123456789abc',
        zones,
      );
      expect(intact.draft.name, 'Second');
      expect(intact.version, 1);
      expect(intact.draft.tickets.ranges.single.start, 101);
      await db.write(
        (tx) => tx.execute(
          "UPDATE events SET locked_at=1 WHERE id='12345678-1234-4abc-8def-123456789abc'",
        ),
      );
      await expectLater(
        service.update(
          '12345678-1234-4abc-8def-123456789abc',
          1,
          draft('Locked', 1),
        ),
        throwsA(
          isA<EventWriteException>().having(
            (e) => e.failure,
            'failure',
            EventWriteFailure.locked,
          ),
        ),
      );
    },
  );
}
