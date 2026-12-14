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

import 'event_management_ui_test.dart' as fixture;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('manual TalkBack exploration of synthetic event management', (
    tester,
  ) async {
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-wp11-a11y-',
    );
    final session = AdminSession(fixture.Credential());
    await session.authenticate();
    final db = await ApplicationDatabase.open(
      directory: directory,
      keys: fixture.Keys(),
      session: session,
      space: fixture.Space(),
    );
    await db.events.create(
      '12345678-1234-4abc-8def-123456789abc',
      EventDraft(
        name: 'Synthetic accessibility event',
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
    final container = ProviderContainer(
      overrides: [
        adminSessionProvider.overrideWith((ref) => session),
        applicationDatabaseProvider.overrideWith((ref) async => db),
      ],
    );
    final router = container.read(routerProvider);
    var done = false;
    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            builder: (context, child) => Stack(
              children: [
                child!,
                Positioned(
                  right: 20,
                  bottom: 20,
                  child: FilledButton(
                    onPressed: () {
                      done = true;
                    },
                    child: const Text('Finish accessibility check'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      router.go('/events');
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 30 && find.text('Synthetic accessibility event').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Synthetic accessibility event'), findsOneWidget);
      debugPrint('WP11_TALKBACK_READY');
      for (var i = 0; i < 360 && !done; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        done,
        isTrue,
        reason: 'Accessibility exploration was not completed',
      );
      debugPrint('WP11_TALKBACK_FINISHED');
    } catch (error, stack) {
      debugPrint('WP11_TALKBACK_FAILURE $error\\n$stack');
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
