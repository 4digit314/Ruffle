import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/play_catalog.dart';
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
}
