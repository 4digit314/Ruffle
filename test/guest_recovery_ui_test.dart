import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/registration/presentation/registration.dart';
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
  for (final restoredPending in [false, true]) {
    testWidgets(
      'restart confirmation clears pending screen state: $restoredPending',
      (tester) async {
        late Directory dir;
        late ApplicationDatabase db;
        late AdminSession session;
        final keys = Keys();
        await tester.runAsync(() async {
          dir = await Directory.systemTemp.createTemp(
            'ruffle-recovery-widget-',
          );
          session = AdminSession(Credential());
          await session.authenticate();
          db = await ApplicationDatabase.open(
            directory: dir,
            keys: keys,
            session: session,
            space: Space(),
          );
          await db.adminMutations.execute(
            (tx) => tx.execute(
              "INSERT INTO events VALUES ('e','Event','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
            ),
          );
          await db.guests.append(
            'e',
            'Private Synthetic',
            '00000000-0000-4000-8000-000000000001',
          );
          await db.close();
          db = await ApplicationDatabase.open(
            directory: dir,
            keys: keys,
            session: session,
            space: Space(),
          );
        });
        final container = ProviderContainer(
          overrides: [
            adminSessionProvider.overrideWith((ref) => session),
            applicationDatabaseProvider.overrideWith((ref) async => db),
          ],
        );
        if (restoredPending) {
          container.read(registrationPendingProvider.notifier).state = (
            eventId: 'e',
            name: 'Private Synthetic',
            token: '00000000-0000-4000-8000-000000000001',
          );
        }
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: restoredPending
                    ? const RegistrationPage(eventId: 'e')
                    : const RegistrationEvents(),
              ),
            ),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pump();
        }
        expect(find.text('A guest entry was saved.'), findsOneWidget);
        expect(find.textContaining('Private Synthetic'), findsNothing);
        expect(find.text('Continue'), findsOneWidget);
        await tester.tap(find.text('Continue'));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pump();
        }
        if (restoredPending) {
          expect(find.text('Retry entry'), findsNothing);
          expect(find.textContaining('Private Synthetic'), findsNothing);
          expect(container.read(registrationPendingProvider), isNull);
        } else {
          expect(find.text('Register guests'), findsOneWidget);
        }
        expect(
          await tester.runAsync(() => db.guests.pendingConfirmation()),
          isNull,
        );
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        await tester.runAsync(() async {
          await db.close();
          await dir.delete(recursive: true);
        });
      },
    );
  }
}
