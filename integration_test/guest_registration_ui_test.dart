import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/data/database/storage.dart';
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
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('synthetic registration and admin privacy at tablet size', (
    tester,
  ) async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    final dir = await (await getTemporaryDirectory()).createTemp(
      'ruffle-wp12-synthetic-',
    );
    final session = AdminSession(Credential());
    await session.authenticate();
    final db = await ApplicationDatabase.open(
      directory: dir,
      keys: Keys(),
      session: session,
      space: Space(),
    );
    await db.adminMutations.execute(
      (tx) => tx.execute(
        "INSERT INTO events VALUES ('event','Synthetic raffle','org','','2026-12-31',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
      ),
    );
    final container = ProviderContainer(
      overrides: [
        adminSessionProvider.overrideWith((ref) => session),
        applicationDatabaseProvider.overrideWith((ref) async => db),
      ],
    );
    final router = container.read(routerProvider);
    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
          ),
        ),
      );
      router.go('/register/event');
      await tester.pumpAndSettle();
      expect(find.text('Synthetic raffle'), findsOneWidget);
      final input = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Guest name'),
      );
      input.controller!.text = 'Synthetic Alice';
      await tester.pump();
      await tester.ensureVisible(find.text('Add guest'));
      await tester.tap(find.text('Add guest'));
      await db.guests.summary('event');
      for (
        var i = 0;
        i < 30 && find.text('A guest entry was saved.').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('A guest entry was saved.'), findsOneWidget);
      expect(find.text('Synthetic Alice'), findsNothing);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('1 place remaining'), findsOneWidget);
      expect(find.text('Synthetic Alice'), findsNothing);
      router.go('/events/event/guests');
      await tester.pumpAndSettle();
      expect(find.text('Synthetic Alice'), findsOneWidget);
      await tester.tap(find.byTooltip('Correct name'));
      await tester.pumpAndSettle();
      session.lock();
      await tester.pumpAndSettle();
      expect(find.textContaining('Synthetic Alice'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
      await dir.delete(recursive: true);
      WidgetController.hitTestWarningShouldBeFatal = false;
    }
  });
}
