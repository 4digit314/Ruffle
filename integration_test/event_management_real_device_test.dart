import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/features/events/domain/event_draft.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/security/platform_credential.dart';

import 'event_management_ui_test.dart' as fixture;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Galaxy credential and keyboard validation', (tester) async {
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-wp11-real-',
    );
    final keys = fixture.Keys();
    final bootstrap = AdminSession(fixture.Credential());
    await bootstrap.authenticate();
    var db = await ApplicationDatabase.open(
      directory: directory,
      keys: keys,
      session: bootstrap,
      space: fixture.Space(),
    );
    const id = '12345678-1234-4abc-8def-123456789abc';
    await db.events.create(
      id,
      EventDraft(
        name: 'Synthetic credential event',
        organiser: 'Synthetic organiser',
        description: '',
        wallTime: DateTime.utc(2027, 1, 1, 12),
        zoneId: 'UTC',
        selectedOffset: 0,
        countryCode: 'GB',
        city: 'London',
        guestCapacity: 1,
        prizeCount: 1,
        tickets: TicketRanges.fromCount(1, 10),
        zones: EventTimeZones(),
      ),
    );
    await db.adminMutations.execute(
      (tx) =>
          tx.execute("UPDATE events SET lifecycle='Closed' WHERE id=?", [id]),
    );
    await db.close();
    bootstrap.dispose();
    final session = AdminSession(const PlatformDeviceCredential());
    db = await ApplicationDatabase.open(
      directory: directory,
      keys: keys,
      session: session,
      space: fixture.Space(),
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
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      router.go('/events');
      await tester.pumpAndSettle();
      debugPrint('WP11_CREDENTIAL_INITIAL_READY');
      await tester.tap(find.text('Unlock admin'));
      for (var i = 0; i < 240 && !session.isAuthorized; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        session.isAuthorized,
        isTrue,
        reason: 'Device credential was not accepted',
      );
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 30 && find.text('Synthetic credential event').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.ensureVisible(find.text('Synthetic credential event'));
      await tester.tap(find.text('Synthetic credential event'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Re-open'));
      await tester.tap(find.text('Re-open'));
      await tester.pumpAndSettle();
      debugPrint('WP11_CREDENTIAL_REOPEN_READY');
      await tester.tap(find.widgetWithText(FilledButton, 'Re-open'));
      for (var i = 0; i < 240; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        if (session.isAuthorized &&
            (await db.events.listManagement()).single.lifecycle == 'Open') {
          break;
        }
      }
      expect((await db.events.listManagement()).single.lifecycle, 'Open');
      debugPrint('WP11_CREDENTIAL_REOPEN_DONE');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 30 && find.text('Synthetic credential event').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.ensureVisible(find.text('Synthetic credential event'));
      await tester.tap(find.text('Synthetic credential event'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Clone'));
      await tester.tap(find.text('Clone'));
      await tester.pumpAndSettle();
      final field = find.widgetWithText(TextFormField, 'Event name');
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      final controller = tester.widget<TextFormField>(field).controller!;
      controller.clear();
      await tester.pumpAndSettle();
      debugPrint('WP11_KEYBOARD_READY');
      for (var i = 0; i < 240 && controller.text.trim().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        controller.text.trim(),
        isNotEmpty,
        reason: 'Synthetic name was not entered through the device keyboard',
      );
      debugPrint('WP11_KEYBOARD_DONE');
    } catch (error, stack) {
      debugPrint('WP11_REAL_FAILURE $error\\n$stack');
      rethrow;
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
      session.dispose();
      await directory.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('RUFFLE_MANUAL_DEVICE'));
}
