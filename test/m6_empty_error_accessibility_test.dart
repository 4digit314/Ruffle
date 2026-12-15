import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/presentation/play.dart';
import 'package:ruffle/features/registration/presentation/guest_roster.dart';
import 'package:ruffle/features/registration/presentation/registration.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_recovery_ui_test.dart' as fixture;

void main() {
  for (final failed in [false, true]) {
    for (final screen in ['Play', 'registration', 'roster']) {
      final registration = screen == 'registration';
      final roster = screen == 'roster';
      testWidgets(
        '200% narrow $screen ${failed ? 'storage failure' : 'empty state'}',
        (tester) async {
          tester.view.physicalSize = const Size(320, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final semantics = tester.ensureSemantics();
          Directory? directory;
          ApplicationDatabase? database;
          final admin = AdminSession(fixture.Credential());
          ProviderContainer? container;
          try {
            if (roster) {
              await tester.runAsync(admin.authenticate);
            }
            if (!failed) {
              await tester.runAsync(() async {
                directory = await Directory.systemTemp.createTemp(
                  'ruffle-m6-empty-',
                );
                database = await ApplicationDatabase.open(
                  directory: directory!,
                  keys: fixture.Keys(),
                  session: admin,
                  space: fixture.Space(),
                );
              });
            }
            container = ProviderContainer(
              overrides: [
                if (roster) adminSessionProvider.overrideWith((ref) => admin),
                applicationDatabaseProvider.overrideWith((ref) async {
                  if (failed) {
                    throw const StoreException(StoreFailure.keyUnavailable);
                  }
                  return database!;
                }),
              ],
            );
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: const TextScaler.linear(2)),
                    child: child!,
                  ),
                  home: Scaffold(
                    body: roster
                        ? const GuestRoster(eventId: 'e')
                        : registration
                        ? const RegistrationEvents()
                        : const PlayEvents(),
                  ),
                ),
              ),
            );
            final message = roster
                ? (failed ? 'Roster unavailable.' : 'No guests on this page.')
                : failed
                ? (registration
                      ? 'Registration is unavailable.'
                      : 'Events are unavailable.')
                : (registration
                      ? 'No open events on this page.'
                      : 'No playable events on this page.');
            for (
              var i = 0;
              i < 100 && find.text(message).evaluate().isEmpty;
              i++
            ) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)),
              );
              await tester.pump();
            }
            expect(find.text(message), findsOneWidget);
            if (roster && !failed) {
              await tester.ensureVisible(find.text('Next'));
              await tester.pump();
            }
            expect(find.text('Prepare'), findsNothing);
            expect(find.text('Start raffle'), findsNothing);
            expect(find.text('Spin'), findsNothing);
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            expect(tester.takeException(), isNull);
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            semantics.dispose();
            container?.dispose();
            await tester.runAsync(() async {
              await database?.close();
              if (directory != null) await directory!.delete(recursive: true);
            });
            if (!roster) admin.dispose();
          }
        },
      );
    }
  }
}
