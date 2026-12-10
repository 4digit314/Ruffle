import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/registration/presentation/guest_roster.dart';
import 'package:ruffle/security/admin_session.dart';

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

void main() {
  for (final remove in [false, true]) {
    testWidgets('admin lock redacts ${remove ? 'remove' : 'edit'} dialog', (
      tester,
    ) async {
      late Directory dir;
      late AdminSession session;
      late ApplicationDatabase db;
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('ruffle-roster-widget-');
        session = AdminSession(Credential());
        await session.authenticate();
        db = await ApplicationDatabase.open(
          directory: dir,
          keys: Keys(),
          session: session,
          space: Space(),
        );
        await db.adminMutations.execute((tx) async {
          await tx.execute(
            "INSERT INTO events VALUES ('e','Event','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
          );
        });
        await db.guests.append(
          'e',
          'Private Synthetic',
          '00000000-0000-4000-8000-000000000001',
        );
      });
      final container = ProviderContainer(
        overrides: [
          adminSessionProvider.overrideWith((ref) => session),
          applicationDatabaseProvider.overrideWith((ref) async => db),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: GuestRoster(eventId: 'e')),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.tap(
        find.byTooltip(remove ? 'Remove guest' : 'Correct name'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      session.lock();
      await tester.pumpAndSettle();
      expect(find.text('Admin access locked.'), findsWidgets);
      expect(find.textContaining('Private Synthetic'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, remove ? 'Remove' : 'Save'),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.runAsync(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
    });
  }
}
