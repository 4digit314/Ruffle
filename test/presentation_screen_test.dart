import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_recovery_ui_test.dart' as fixtures;

void main() {
  testWidgets(
    'active presentation shows a committed result and acknowledges it',
    (tester) async {
      late Directory dir;
      late ApplicationDatabase db;
      late AdminSession admin;
      const run = '00000000-0000-4000-8000-000000000001';
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp(
          'ruffle-presentation-widget-',
        );
        admin = AdminSession(fixtures.Credential());
        await admin.authenticate();
        db = await ApplicationDatabase.open(
          directory: dir,
          keys: fixtures.Keys(),
          session: admin,
          space: fixtures.Space(),
        );
        final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
        await db.adminMutations.execute((tx) async {
          await tx.execute(
            "INSERT INTO events VALUES ('e','Synthetic','org','',?,NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
            [date],
          );
          await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,101)");
        });
        await db.raffleStart.start('e', 0, run);
        await db.presentation.acquire('session', run, 1);
        await db.presentation.begin('session');
      });
      final container = ProviderContainer(
        overrides: [
          applicationDatabaseProvider.overrideWith((ref) async => db),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
        admin.dispose();
        await dir.delete(recursive: true);
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: PresentationScreen(runId: run)),
        ),
      );
      Future<void> waitFor(Finder target) async {
        for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump();
        }
        expect(target, findsOneWidget);
      }

      await waitFor(find.text('Spin'));
      await tester.tap(find.text('Spin'));
      await tester.pump();
      await waitFor(find.text('Acknowledge result'));
      expect(find.text('101'), findsOneWidget);
      await tester.tap(find.text('Acknowledge result'));
      await tester.pump();
      await waitFor(find.text('Spin'));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Spin'))
            .onPressed,
        isNull,
      );
      expect(find.text('101'), findsNothing);
    },
  );
}
