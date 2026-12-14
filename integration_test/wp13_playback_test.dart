import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/presentation/play.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/features/raffle/presentation/results_screen.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/platform/media_playback.dart';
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
  testWidgets('synthetic encrypted video plays while a raffle is drawn', (
    tester,
  ) async {
    const encoded = String.fromEnvironment('RUFFLE_SYNTHETIC_MP4');
    expect(
      encoded,
      isNotEmpty,
      reason: 'A generated synthetic MP4 fixture is required',
    );
    final bytes = Uint8List.fromList(zlib.decode(base64Decode(encoded)));
    expect(bytes.length, greaterThan(MediaReadHandle.chunkSize));
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-wp13-player-',
    );
    final admin = AdminSession(_Credential());
    await admin.authenticate();
    final keys = _Keys();
    var db = await ApplicationDatabase.open(
      directory: directory,
      keys: keys,
      session: admin,
      space: _Space(),
    );
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('synthetic','Synthetic playback','org','',?,NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute(
        "INSERT INTO ticket_ranges VALUES ('synthetic',0,101,101)",
      );
      await tx.execute(
        "INSERT INTO media_assets(id,kind,byte_length,mime,state,created_at) VALUES('video','video',?,'video/mp4','Importing',1)",
        [bytes.length],
      );
      for (var i = 0; i * MediaReadHandle.chunkSize < bytes.length; i++) {
        final start = i * MediaReadHandle.chunkSize;
        final end = (start + MediaReadHandle.chunkSize).clamp(0, bytes.length);
        await tx.execute('INSERT INTO media_chunks VALUES (?,?,?)', [
          'video',
          i,
          Uint8List.sublistView(bytes, start, end),
        ]);
      }
      await tx.execute(
        "UPDATE media_assets SET state='Ready' WHERE id='video'",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','synthetic','background',0,'video',NULL,1000)",
      );
    });
    final router = GoRouter(
      initialLocation: '/play/synthetic/prepare',
      routes: [
        GoRoute(
          path: '/play/:id/prepare',
          builder: (_, state) =>
              PlayPreparationLoader(eventId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/presentation/:id',
          builder: (_, state) =>
              PresentationScreen(runId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/play',
          builder: (_, _) => const Scaffold(body: Text('Play list')),
        ),
        GoRoute(
          path: '/results/:runId',
          builder: (_, state) => Scaffold(
            body: ResultsScreen(runId: state.pathParameters['runId']!),
          ),
        ),
      ],
    );
    var firstOpen = true;
    final container = ProviderContainer(
      overrides: [
        adminSessionProvider.overrideWith((ref) => admin),
        routerProvider.overrideWith((ref) => router),
        applicationDatabaseProvider.overrideWith((ref) async {
          if (firstOpen) {
            firstOpen = false;
            return db;
          }
          db = await ApplicationDatabase.open(
            directory: directory,
            keys: keys,
            session: admin,
            space: _Space(),
          );
          await db.presentation.recover();
          return db;
        }),
      ],
    );
    final lifecycleChanges = <bool>[];
    final lifecycleSubscription = container.listen<bool>(
      applicationForegroundProvider,
      (_, next) => lifecycleChanges.add(next),
    );
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 150 && finder.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(finder, findsOneWidget);
    }

    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RuffleApp(),
        ),
      );
      await waitFor(find.text('Start raffle'));
      for (var i = 0; i < 50; i++) {
        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Start raffle'),
        );
        if (button.onPressed != null) break;
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Start raffle'),
            )
            .onPressed,
        isNotNull,
      );
      final originalEvent = (await db.playCatalog.lookup('synthetic'))!;
      await tester.tap(find.text('Start raffle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start raffle').last);
      await waitFor(find.text('Spin'));
      await waitFor(find.bySemanticsLabel('Background video playing'));
      final event = (await db.playCatalog.lookup('synthetic'))!;
      final snapshot = (await db.presentationSnapshots.read(event.runId!))!;
      final retry = await db.enterPlay(originalEvent, event.runId!);
      expect(retry.id, event.runId);
      expect(retry.resumed, isTrue);
      final source = await db.playbackSources.openVideo(
        runId: event.runId!,
        sessionId: snapshot.sessionId!,
        role: 'background',
        position: 0,
      );
      final crossing = await source.read(
        MediaReadHandle.chunkSize - 8,
        16,
        generation: source.generation,
      );
      expect(
        crossing,
        bytes.sublist(
          MediaReadHandle.chunkSize - 8,
          MediaReadHandle.chunkSize + 8,
        ),
      );
      source.close();
      final dynamic surface = tester.state(find.byType(MediaSurface));
      final playback = surface.player as MediaPlayback;
      for (var i = 0; i < 50 && !playback.hasRenderedFrame; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(playback.hasRenderedFrame, isTrue);
      await playback.seek(4000);
      var position = 0;
      for (var i = 0; i < 50 && position < 3500; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        position = await MediaHostApi().position();
      }
      expect(position, greaterThanOrEqualTo(3500));
      await tester.pump(const Duration(seconds: 1));
      expect(playback.playbackState, 'ready');
      const manualTalkBack = bool.fromEnvironment('RUFFLE_MANUAL_TALKBACK');
      if (manualTalkBack) {
        final oldPropagation =
            tester.binding.shouldPropagateDevicePointerEvents;
        tester.binding.shouldPropagateDevicePointerEvents = true;
        addTearDown(() {
          tester.binding.shouldPropagateDevicePointerEvents = oldPropagation;
        });
        // No synthetic control activation in this branch: the operator uses
        // TalkBack, while the test checks the resulting durable state.
        debugPrint('RUFFLE_TALKBACK_READY');
        Future<void> manualWait(Finder finder, String marker) async {
          for (var i = 0; i < 6000 && finder.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(finder, findsOneWidget);
          debugPrint(marker);
        }

        await manualWait(
          find.text('Acknowledge result'),
          'RUFFLE_TALKBACK_DRAW',
        );
        expect(find.text('101'), findsOneWidget);
        await manualWait(find.text('Spin'), 'RUFFLE_TALKBACK_ACK');
        final saved = (await db.presentationSnapshots.read(event.runId!))!;
        expect(saved.drawCount, 1);
        expect(saved.pendingDrawId, isNull);
        await manualWait(find.text('Resume'), 'RUFFLE_TALKBACK_PAUSE');
        await manualWait(find.text('Pause'), 'RUFFLE_TALKBACK_RESUME');
        await manualWait(
          find.text('Stop presentation'),
          'RUFFLE_TALKBACK_STOP_DIALOG',
        );
        await manualWait(find.text('Results'), 'RUFFLE_TALKBACK_STOPPED');
        final stopped = (await db.presentationSnapshots.read(event.runId!))!;
        expect(stopped.drawCount, 1);
        expect(stopped.sessionId, isNull);
        return;
      }
      const playbackSeconds = int.fromEnvironment('RUFFLE_PLAYBACK_SECONDS');
      var advancingSamples = 0;
      var previousPosition = await MediaHostApi().position();
      for (var second = 0; second < playbackSeconds; second++) {
        await tester.pump(const Duration(seconds: 1));
        expect(playback.playbackState, 'ready');
        final current = await MediaHostApi().position();
        if (current != previousPosition) advancingSamples++;
        previousPosition = current;
      }
      if (playbackSeconds > 0) {
        expect(advancingSamples, greaterThan(playbackSeconds * 0.9));
        debugPrint(
          'RUFFLE_SUSTAINED_PLAYBACK seconds=$playbackSeconds advancing=$advancingSamples',
        );
      }
      const osLifecycle = bool.fromEnvironment('RUFFLE_OS_LIFECYCLE');
      if (osLifecycle) {
        // The host test runner sends Home and returns this isolated app.
        debugPrint('RUFFLE_READY_FOR_OS_BACKGROUND');
        for (var i = 0; i < 300 && !lifecycleChanges.contains(false); i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(lifecycleChanges, contains(false));
      } else {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(container.read(applicationForegroundProvider), isFalse);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
      await waitFor(find.text('Resume'));
      expect(container.read(applicationForegroundProvider), isTrue);
      expect(find.text('Spin'), findsNothing);
      await tester.tap(find.text('Resume'));
      await waitFor(find.bySemanticsLabel('Background video playing'));
      await tester.tap(find.text('Pause'));
      await waitFor(find.text('Resume'));
      await tester.tap(find.text('Resume'));
      await waitFor(find.bySemanticsLabel('Background video playing'));
      await waitFor(find.text('Spin'));
      await tester.tap(find.text('Spin'));
      await waitFor(find.text('Acknowledge result'));
      expect(find.text('101'), findsOneWidget);
      await tester.tap(find.text('Acknowledge result'));
      await waitFor(find.text('Spin'));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Spin'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Stop'));
      await waitFor(find.text('Stop presentation'));
      await tester.tap(find.text('Stop presentation'));
      await waitFor(find.text('Results'));
      expect(find.text('Draw 1: ticket 101'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      lifecycleSubscription.close();
      router.dispose();
      container.dispose();
      await db.close();
      admin.dispose();
      await directory.delete(recursive: true);
    }
  });
}
