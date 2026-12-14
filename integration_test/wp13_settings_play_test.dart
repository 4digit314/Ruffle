import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/play_catalog.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';
import 'package:ruffle/features/raffle/presentation/play.dart';
import 'package:ruffle/features/raffle/presentation/presentation_settings.dart';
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
  Future<int> availableBytes(String path) async => 4000000000;
}

class _Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

class _Platform implements PresentationPlatform {
  @override
  Future<String?> capture(String capability) async => null;
  @override
  Future<String> apply(String capability, String? value, String token) async =>
      'applied';
  @override
  Future<String> restore(
    String capability,
    String? original,
    String? applied,
    String token,
  ) async => 'unchanged';
  @override
  Future<void> releaseTransientResources() async {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'synthetic settings and guarded Play preparation at enlarged text',
    (tester) async {
      WidgetController.hitTestWarningShouldBeFatal = true;
      final directory = await (await getTemporaryDirectory()).createTemp(
        'ruffle-wp13-device-',
      );
      final session = AdminSession(_Credential());
      await session.authenticate();
      final database = await ApplicationDatabase.open(
        directory: directory,
        keys: _Keys(),
        session: session,
        space: _Space(),
      );
      final container = ProviderContainer(
        overrides: [
          applicationDatabaseProvider.overrideWith((ref) async => database),
        ],
      );
      try {
        final logicalSize =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  textScaler: const TextScaler.linear(2),
                  size: logicalSize,
                ),
                child: const Scaffold(body: PresentationSettings()),
              ),
            ),
          ),
        );
        for (
          var attempt = 0;
          attempt < 100 && find.text('Brightness: 75%').evaluate().isEmpty;
          attempt++
        ) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.text('Brightness: 75%'), findsOneWidget);
        final slider = find.byType(Slider).first;
        await tester.ensureVisible(slider);
        await tester.tapAt(tester.getCenter(slider));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Save defaults'));
        await tester.tap(find.text('Save defaults'));
        await tester.pumpAndSettle();
        final saved = await database.presentationDefaults.read();
        expect(saved.version, 1);
        expect(saved.brightness, inInclusiveRange(40, 60));
        const event = PlayEvent(
          'synthetic',
          'Synthetic raffle',
          '2026-12-14',
          0,
          PlayKind.start,
          null,
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  textScaler: const TextScaler.linear(2),
                  size: logicalSize,
                ),
                child: const Scaffold(
                  body: PlayPreparation(
                    event: event,
                    preview: PlayPreview(event, 100, 2, []),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Eligible tickets: 100'), findsOneWidget);
        final start = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Start raffle'),
        );
        expect(start.onPressed, isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        session.dispose();
        await database.close();
        await directory.delete(recursive: true);
        WidgetController.hitTestWarningShouldBeFatal = false;
      }
    },
  );
  testWidgets('synthetic draw retries survive reopening and explicit resume', (
    tester,
  ) async {
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-wp13-draw-',
    );
    final keys = _Keys();
    var database = await EncryptedDatabase.open(
      File('${directory.path}/draw.db'),
      keys,
      space: _Space(),
    );
    const run = '00000000-0000-4000-8000-000000000001';
    const first = '00000000-0000-4000-8000-000000000002';
    const second = '00000000-0000-4000-8000-000000000003';
    try {
      await database.write((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('synthetic','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        );
        await tx.execute(
          "INSERT INTO ticket_ranges VALUES ('synthetic',0,101,102)",
        );
      });
      await RaffleStartService(
        database,
        now: () => DateTime.utc(2026),
      ).start('synthetic', 0, run);
      var coordinator = PresentationCoordinator(database, _Platform());
      await coordinator.acquire('device-session', run, 1);
      await coordinator.begin('device-session');
      var draws = DrawService(
        database,
        now: () => DateTime.utc(2026),
        foreground: () => coordinator.isForeground,
      );
      final winner = await draws.draw(
        runId: run,
        sessionId: 'device-session',
        expectedVersion: 0,
        requestId: first,
      );
      await database.close();
      database = await EncryptedDatabase.open(
        File('${directory.path}/draw.db'),
        keys,
        space: _Space(),
      );
      coordinator = PresentationCoordinator(database, _Platform());
      await coordinator.recover();
      await coordinator.resume('device-session');
      await coordinator.begin('device-session');
      draws = DrawService(
        database,
        now: () => DateTime.utc(2026),
        foreground: () => coordinator.isForeground,
      );
      final retry = await draws.draw(
        runId: run,
        sessionId: 'device-session',
        expectedVersion: 0,
        requestId: first,
      );
      expect(retry.ticket, winner.ticket);
      await draws.acknowledge(
        runId: run,
        sessionId: 'device-session',
        drawId: first,
      );
      final next = await draws.draw(
        runId: run,
        sessionId: 'device-session',
        expectedVersion: 2,
        requestId: second,
      );
      expect({winner.ticket, next.ticket}, {101, 102});
      await draws.acknowledge(
        runId: run,
        sessionId: 'device-session',
        drawId: second,
      );
      await coordinator.stop('device-session');
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
