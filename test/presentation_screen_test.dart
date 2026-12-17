import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_recovery_ui_test.dart' as fixtures;
import 'presentation_coordinator_test.dart' as platform_fixture;

void main() {
  for (final size in [
    const Size(320, 700),
    const Size(800, 1280),
    const Size(1280, 800),
  ]) {
    testWidgets(
      '200% text at $size: keyboard draw and accessible committed winner',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        try {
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
              platform: platform_fixture.WindowDevice(),
            );
            final date = DateTime.now().toUtc().toIso8601String().substring(
              0,
              10,
            );
            await db.adminMutations.execute((tx) async {
              await tx.execute(
                "INSERT INTO events VALUES ('e','Synthetic','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
                [date],
              );
              await tx.execute(
                "INSERT INTO ticket_ranges VALUES ('e',0,101,102)",
              );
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
              child: MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(2),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: const PresentationScreen(runId: run),
              ),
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
          // Touch users may press Escape before a button ever receives focus.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Stop presentation?'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(find.text('Spin'), findsOneWidget);
          final untouched = await tester.runAsync(() => db.results.read(run));
          expect(untouched!.draws, isEmpty);
          await tester.ensureVisible(find.text('Spin'));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          Focus.of(tester.element(find.text('Spin'))).requestFocus();
          await tester.pump();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await tester.pump();
          await waitFor(find.text('Acknowledge result'));
          final pending = await tester.runAsync(() => db.results.read(run));
          final winningTicket = pending!.draws.single.ticket;
          expect(find.text('$winningTicket'), findsOneWidget);
          await tester.ensureVisible(find.text('$winningTicket'));
          await tester.pump();
          expect(
            tester.getSemantics(
              find.bySemanticsLabel('Winning ticket $winningTicket'),
            ),
            matchesSemantics(
              label: 'Winning ticket $winningTicket',
              isLiveRegion: true,
              textDirection: TextDirection.ltr,
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Stop presentation?'), findsOneWidget);
          final cancelFocus = Focus.of(tester.element(find.text('Cancel')));
          for (var i = 0; i < 10 && !cancelFocus.hasPrimaryFocus; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
          }
          expect(cancelFocus.hasPrimaryFocus, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('Stop presentation?'), findsNothing);
          expect(find.text('$winningTicket'), findsOneWidget);
          final afterCancel = await tester.runAsync(() => db.results.read(run));
          expect(afterCancel!.draws.single.ticket, winningTicket);
          await tester.ensureVisible(find.text('Acknowledge result'));
          Focus.of(tester.element(find.text('Acknowledge result')))
              .requestFocus();
          await tester.pump();
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(find.text('Acknowledge result'), findsOneWidget);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await tester.pump();
          await waitFor(find.text('Spin'));
          expect(
            tester
                .widget<FilledButton>(find.widgetWithText(FilledButton, 'Spin'))
                .onPressed,
            isNotNull,
          );
          expect(find.text('$winningTicket'), findsNothing);
          await tester.ensureVisible(find.text('Spin'));
          Focus.of(tester.element(find.text('Spin'))).requestFocus();
          await tester.pump();
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(find.text('Acknowledge result'), findsNothing);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          final result = await tester.runAsync(() => db.results.read(run));
          expect(result!.draws, hasLength(1));
          for (final activation in [
            LogicalKeyboardKey.space,
            LogicalKeyboardKey.enter,
          ]) {
            await tester.pump(const Duration(seconds: 9));
            expect(find.text('Pause'), findsNothing);
            final controlsFocus = Focus.of(
              tester.element(find.text('Controls')),
            );
            for (var i = 0; i < 10 && !controlsFocus.hasPrimaryFocus; i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pump();
            }
            expect(controlsFocus.hasPrimaryFocus, isTrue);
            await tester.sendKeyEvent(activation);
            await tester.pump();
            expect(find.text('Pause'), findsOneWidget);
          }
          await tester.ensureVisible(find.text('Spin'));
          await tester.tap(find.text('Spin'));
          await waitFor(find.text('Acknowledge result'));
          final second = await tester.runAsync(() => db.results.read(run));
          final interruptedTicket = second!.draws.last.ticket;
          // Route loss must preserve a pending winner even after its cue ends.
          // Duplicate native notifications must not acknowledge or redraw it.
          for (var i = 0; i < 2; i++) {
            await tester.runAsync(() async {
              await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
                'ruffle/media_interruption',
                const StandardMethodCodec().encodeMethodCall(
                  const MethodCall('pause'),
                ),
                (_) {},
              );
            });
            await waitFor(find.text('Resume'));
          }
          expect(find.text('Acknowledge result'), findsNothing);
          expect(
            find.text('Audio interrupted. Check speaker routing, then Resume.'),
            findsOneWidget,
          );
          expect(find.text('$interruptedTicket'), findsOneWidget);
          final interrupted = await tester.runAsync(() => db.results.read(run));
          expect(interrupted!.draws, hasLength(2));
          expect(interrupted.draws.last.ticket, interruptedTicket);
          await tester.ensureVisible(find.text('Resume'));
          await tester.tap(find.text('Resume'));
          await waitFor(find.text('Acknowledge result'));
          expect(find.text('$interruptedTicket'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }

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
            "INSERT INTO events VALUES ('e','Synthetic','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
            [date],
          );
          await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,102)");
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
      Focus.of(tester.element(find.text('Spin'))).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await waitFor(find.text('Acknowledge result'));
      final pending = await tester.runAsync(() => db.results.read(run));
      final winningTicket = pending!.draws.single.ticket;
      expect(find.text('$winningTicket'), findsOneWidget);
      Focus.of(tester.element(find.text('Acknowledge result'))).requestFocus();
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('Acknowledge result'), findsOneWidget);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await waitFor(find.text('Spin'));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Spin'))
            .onPressed,
        isNotNull,
      );
      expect(find.text('$winningTicket'), findsNothing);
      expect(
        tester.widget<MediaSurface>(find.byType(MediaSurface)).celebration,
        1,
      );
      Focus.of(tester.element(find.text('Spin'))).requestFocus();
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.text('Acknowledge result'), findsNothing);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      final result = await tester.runAsync(() => db.results.read(run));
      expect(result!.draws, hasLength(1));
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [const Size(600, 800), const Size(800, 1280)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
              home: const PresentationScreen(runId: run),
            ),
          ),
        );
        await waitFor(find.text('Spin'));
        await tester.ensureVisible(find.text('Spin'));
        await tester.pump();
        expect(find.text('Spin').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
