import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/features/raffle/presentation/presentation_settings.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;

void main() {
  testWidgets('administrator can change and persist presentation defaults', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ruffle-settings-ui-'),
    ))!;
    final session = AdminSession(fixture.Credential());
    final db = (await tester.runAsync(() async {
      await session.authenticate();
      return ApplicationDatabase.open(
        directory: directory,
        keys: fixture.Keys(),
        session: session,
        space: fixture.Space(),
      );
    }))!;
    addTearDown(() async {
      session.dispose();
      await db.close();
      await directory.delete(recursive: true);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          applicationDatabaseProvider.overrideWith((ref) async => db),
        ],
        child: const MaterialApp(home: Scaffold(body: PresentationSettings())),
      ),
    );
    for (var i = 0; i < 50 && find.text('Settings').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('brightness')),
      300,
    );
    expect(find.text('Brightness: 75%'), findsOneWidget);
    tester.widget<Slider>(find.byKey(const ValueKey('brightness'))).onChanged!(
      40,
    );
    await tester.pump();
    expect(find.text('Brightness: 40%'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Save defaults'), 300);
    await tester.tap(find.text('Save defaults'));
    await tester.pump();
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      final saved = await tester.runAsync(() => db.presentationDefaults.read());
      if (saved?.version == 1) break;
    }
    final saved = (await tester.runAsync(
      () => db.presentationDefaults.read(),
    ))!;
    expect(saved.brightness, 40);
    expect(saved.audio, 75);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
