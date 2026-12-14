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
import 'package:ruffle/features/events/domain/event_draft.dart';
import 'package:ruffle/features/events/domain/event_time.dart';
import 'package:ruffle/features/events/domain/ticket_ranges.dart';
import 'package:ruffle/features/events/presentation/event_editor.dart';
import 'package:ruffle/security/admin_session.dart';

class Keys implements DatabaseKeyStore {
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
  testWidgets('management and clone work on the tablet with enlarged text', (
    tester,
  ) async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    final parent = await getTemporaryDirectory();
    final dir = await parent.createTemp('ruffle-wp11-ui-');
    final session = AdminSession(Credential());
    await session.authenticate();
    final db = await ApplicationDatabase.open(
      directory: dir,
      keys: Keys(),
      session: session,
      space: Space(),
    );
    const id = '12345678-1234-4abc-8def-123456789abc';
    final today = DateTime.now().toUtc();
    await db.events.create(
      id,
      EventDraft(
        name: 'Synthetic event',
        organiser: 'Synthetic organiser',
        description: '',
        wallTime: DateTime.utc(today.year, today.month, today.day, 12),
        zoneId: 'UTC',
        selectedOffset: 0,
        countryCode: 'GB',
        city: 'London',
        guestCapacity: 3,
        prizeCount: 1,
        tickets: TicketRanges.fromCount(1, 10),
        zones: EventTimeZones(),
      ),
    );
    const run = '00000000-0000-4000-8000-000000000011';
    const drawRequest = '00000000-0000-4000-8000-000000000012';
    await db.raffleStart.start(id, 0, run);
    await db.presentation.acquire('management-session', run, 1);
    await db.presentation.begin('management-session');
    final savedDraw = await db.draws.draw(
      runId: run,
      sessionId: 'management-session',
      expectedVersion: 0,
      requestId: drawRequest,
    );
    await db.presentation.stop('management-session');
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
      router.go('/events/$id');
      await tester.pumpAndSettle();
      for (var i = 0; i < 100 && find.text('Results').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.ensureVisible(find.text('Results'));
      await tester.tap(find.text('Results'));
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 100 &&
            find.text('Draw 1: ticket ${savedDraw.ticket}').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Draw 1: ticket ${savedDraw.ticket}'), findsOneWidget);
      expect(
        find.text('Saved result — awaiting acknowledgement'),
        findsOneWidget,
      );
      router.go('/events');
      await tester.pumpAndSettle();
      for (
        var i = 0;
        i < 30 && find.text('Synthetic event').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      debugPrint('WP11_SELECT');
      await tester.ensureVisible(find.text('Synthetic event'));
      await tester.tap(find.text('Synthetic event'));
      await tester.pumpAndSettle();
      debugPrint('WP11_CLOSE');
      await tester.ensureVisible(find.text('Close'));
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      debugPrint('WP11_CONFIRM');
      await tester.tap(find.widgetWithText(FilledButton, 'Close'));
      await tester.pumpAndSettle();
      debugPrint('WP11_CLOSED');
      expect((await db.events.listManagement()).single.lifecycle, 'Closed');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      Future<void> selectEvent() async {
        for (
          var i = 0;
          i < 30 && find.text('Synthetic event').evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.ensureVisible(find.text('Synthetic event'));
        await tester.tap(find.text('Synthetic event'));
        await tester.pumpAndSettle();
      }

      Future<void> perform(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, label));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }

      await selectEvent();
      await perform('Re-open');
      expect((await db.events.listManagement()).single.lifecycle, 'Open');
      await selectEvent();
      await perform('Archive');
      expect(await db.events.listManagement(), isEmpty);
      await tester.ensureVisible(find.text('Include archived'));
      await tester.tap(find.text('Include archived'));
      await tester.pumpAndSettle();
      await selectEvent();
      await perform('Unarchive');
      expect((await db.events.listManagement()).single.archived, isFalse);
      await selectEvent();
      await perform('Close');
      expect((await db.events.listManagement()).single.lifecycle, 'Closed');
      for (
        var i = 0;
        i < 30 && find.text('Synthetic event').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.ensureVisible(find.text('Synthetic event'));
      await tester.tap(find.text('Synthetic event'));
      await tester.pumpAndSettle();
      debugPrint('WP11_CLONE');
      await tester.ensureVisible(find.text('Clone'));
      await tester.tap(find.text('Clone'));
      await tester.pumpAndSettle();
      debugPrint('WP11_CLONE_LOADED');
      expect(find.text('Clone event'), findsOneWidget);
      expect(find.text('Synthetic event copy'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.widgetWithText(TextFormField, 'Date (YYYY-MM-DD)'),
            )
            .controller!
            .text,
        isEmpty,
      );
      Future<void> enter(String label, String value) async {
        final f = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(f);
        final field = tester.widget<TextFormField>(f);
        field.controller!.text = value;
        field.onChanged?.call(value);
        await tester.pumpAndSettle();
      }

      await enter('Date (YYYY-MM-DD)', '2027-02-01');
      final dateController = tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Date (YYYY-MM-DD)'),
          )
          .controller!;
      await enter('Start time (HH:mm)', '13:00');
      final timeController = tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Start time (HH:mm)'),
          )
          .controller!;
      FocusManager.instance.primaryFocus?.unfocus();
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
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Save event'),
      );
      await tester.pumpAndSettle();
      debugPrint(
        'WP11_VALUES date=${dateController.text} time=${timeController.text}',
      );
      debugPrint(
        'WP11_SAVE enabled=${tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save event')).onPressed != null}',
      );
      final saveOffset = tester.getCenter(
        find.text('Save event'),
        warnIfMissed: false,
      );
      debugPrint(
        'WP11_HIT at ${saveOffset.dx},${saveOffset.dy}: ${tester.hitTestOnBinding(saveOffset).path.map((entry) => entry.target.runtimeType.toString()).join(',')}',
      );
      await tester.tap(find.text('Save event'));
      await tester.pumpAndSettle();
      final events = await db.events.listManagement();
      expect(
        events.map((e) => e.name),
        containsAll(['Synthetic event', 'Synthetic event copy']),
      );
      final originalResults = (await db.results.read(run))!;
      expect(originalResults.draws.single.id, drawRequest);
      expect(originalResults.draws.single.acknowledged, isFalse);
      expect(originalResults.remainingPrizes, 0);
      expect(originalResults.canResume, isFalse);
      final clone = events.singleWhere(
        (event) => event.name == 'Synthetic event copy',
      );
      final cloneDetail = await db.events.detail(clone.id);
      expect(cloneDetail.drawCount, 0);
      expect(cloneDetail.guestCount, 0);
      expect(cloneDetail.fields['run_id'], isNull);
      expect(cloneDetail.fields['locked_at'], isNull);
      expect(tester.takeException(), isNull);
    } catch (error, stack) {
      debugPrint('WP11_FAILURE $error\n$stack');
      rethrow;
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
      await dir.delete(recursive: true);
      WidgetController.hitTestWarningShouldBeFatal = false;
    }
  });
}
