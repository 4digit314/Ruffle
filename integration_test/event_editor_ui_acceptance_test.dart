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
import 'package:ruffle/features/events/presentation/event_editor.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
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
    'offline editor saves and edits at tablet orientations and enlarged text',
    (tester) async {
      WidgetController.hitTestWarningShouldBeFatal = true;
      addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
      final parent = await getTemporaryDirectory();
      final dir = await parent.createTemp('ruffle-ui-acceptance-');
      final session = AdminSession(_Credential());
      await session.authenticate();
      final db = await ApplicationDatabase.open(
        directory: dir,
        keys: _Keys(),
        session: session,
        space: _Space(),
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
        router.go('/events/new');
        await tester.pumpAndSettle();
        const orientation = String.fromEnvironment('ACCEPTANCE_ORIENTATION');
        if (orientation == 'portrait') {
          expect(
            tester.view.physicalSize.height,
            greaterThan(tester.view.physicalSize.width),
          );
        } else if (orientation == 'landscape') {
          expect(
            tester.view.physicalSize.width,
            greaterThan(tester.view.physicalSize.height),
          );
        } else {
          fail('Specify the expected tablet orientation');
        }
        Future<void> enter(String label, String value) async {
          final finder = find.widgetWithText(TextFormField, label);
          await tester.ensureVisible(finder);
          final field = tester.widget<TextFormField>(finder);
          field.controller!.text = value;
          field.onChanged?.call(value);
          await tester.pumpAndSettle();
        }

        await enter('Event name', 'Synthetic tablet event');
        await enter('Organiser', 'Synthetic organiser');
        await enter('Date (YYYY-MM-DD)', '2026-12-31');
        await enter('Start time (HH:mm)', '12:30');
        await enter('IANA time zone, e.g. Europe/London', 'Europe/London');
        await enter('Country code', 'GB');
        await enter('City', 'London');
        await enter('First ticket number', '101');
        await enter('Ticket count', '100');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Save event'),
          350,
          scrollable: find
              .descendant(
                of: find.byType(EventEditor),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(find.text('Save event'));
        await tester.pumpAndSettle();
        final records = await db.events.listEditable();
        // The database read waits for the serialized save before checking UI.
        await tester.pumpAndSettle();
        expect(
          records.map((event) => event.name),
          contains('Synthetic tablet event'),
        );
        for (
          var i = 0;
          i < 20 && find.text('Synthetic tablet event').evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('Synthetic tablet event'), findsOneWidget);
        await tester.tap(find.text('Synthetic tablet event'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        await enter('Event name', 'Synthetic tablet updated');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Save event'),
          350,
          scrollable: find
              .descendant(
                of: find.byType(EventEditor),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(find.text('Save event'));
        await tester.pumpAndSettle();
        for (
          var i = 0;
          i < 20 && router.routeInformationProvider.value.uri.path != '/events';
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final updated = await db.events.load(
          records.single.id,
          EventTimeZones(),
        );
        expect(updated.draft.name, 'Synthetic tablet updated');
        expect(router.routeInformationProvider.value.uri.path, '/events');
        expect(find.text('Synthetic tablet updated'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        await db.close();
        await dir.delete(recursive: true);
      }
    },
  );
}
