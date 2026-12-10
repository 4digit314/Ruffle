import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/events/domain/event_draft.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';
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
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'synthetic event saves and reloads on encrypted Android storage',
    (tester) async {
      final parent = await getTemporaryDirectory();
      final dir = await parent.createTemp('ruffle-event-integration-');
      final keys = _Keys();
      final session = AdminSession(_Credential());
      final zones = EventTimeZones();
      EventDraft draft(String name) => EventDraft(
        name: name,
        organiser: 'Synthetic organiser',
        description: 'Offline fixture',
        wallTime: DateTime.utc(2026, 10, 25, 1, 30),
        zoneId: 'Europe/London',
        selectedOffset: 0,
        countryCode: 'GB',
        city: 'London',
        guestCapacity: 0,
        prizeCount: 1,
        tickets: TicketRanges.fromRanges([
          const TicketRange(101, 200),
          const TicketRange(301, 350),
        ]),
        zones: zones,
      );
      try {
        await session.authenticate();
        var db = await ApplicationDatabase.open(
          directory: dir,
          keys: keys,
          session: session,
          space: _Space(),
        );
        await db.events.create(
          '12345678-1234-4abc-8def-123456789abc',
          draft('First'),
        );
        await db.events.update(
          '12345678-1234-4abc-8def-123456789abc',
          0,
          draft('Updated'),
        );
        await db.close();
        db = await ApplicationDatabase.open(
          directory: dir,
          keys: keys,
          session: session,
          space: _Space(),
        );
        final loaded = await db.events.load(
          '12345678-1234-4abc-8def-123456789abc',
          zones,
        );
        expect(loaded.draft.name, 'Updated');
        expect(loaded.draft.tickets.count, 150);
        expect(loaded.version, 1);
        await db.close();
      } finally {
        session.dispose();
        if (await dir.exists()) await dir.delete(recursive: true);
      }
    },
  );
}
