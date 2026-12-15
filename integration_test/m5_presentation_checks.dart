import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/media_playlist.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/features/raffle/presentation/raffle_wheel.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/platform/media_playback.dart';
import 'package:ruffle/security/admin_session.dart';

Future<void> checkPresentation(
  WidgetTester tester,
  ApplicationDatabase db,
  AdminSession admin,
  List<String> assets,
) async {
  const diagnostics = MethodChannel('ruffle/media_import');
  const platform = MethodChannel('ruffle/presentation');
  final originals = <String, String?>{};
  for (final capability in [
    'brightness',
    'keepAwake',
    'orientation',
    'immersive',
  ]) {
    originals[capability] = await platform.invokeMethod<String>('capture', {
      'capability': capability,
    });
  }
  final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
  await db.adminMutations.execute((tx) async {
    await tx.execute(
      "INSERT INTO events VALUES ('m5','Synthetic M5 presentation','org','',?,NULL,'UTC',0,'GB','city',0,1000,'Open',0,NULL,0,1,1)",
      [date],
    );
    await tx.execute("INSERT INTO ticket_ranges VALUES ('m5',0,1,100000)");
  });
  await db.presentationDefaults.save(
    expectedVersion: 0,
    brightness: 75,
    audio: 15,
    options: const PresentationOptions(
      mode: MediaSelectionMode.ordered,
      dwellMs: 3000,
      landscape: false,
    ),
  );
  await db.mediaDefaults.replace(
    [
      DefaultEventMedia(role: 'background', position: 0, assetId: assets[1]),
      DefaultEventMedia(role: 'background', position: 1, assetId: assets[0]),
      DefaultEventMedia(role: 'background', position: 2, assetId: assets[3]),
      const DefaultEventMedia(
        role: 'background',
        position: 3,
        bundledKey: 'ruffle.aurora',
      ),
      const DefaultEventMedia(
        role: 'background',
        position: 4,
        bundledKey: 'ruffle.motion',
      ),
      DefaultEventMedia(role: 'background', position: 5, assetId: assets[4]),
    ],
    expectedVersion: 0,
    ownerType: 'event',
    ownerId: 'm5',
  );
  final run = await db.enterPlay(
    (await db.playCatalog.lookup('m5'))!,
    newRequestId(),
  );
  final saved = (await db.presentationSnapshots.read(run.id))!;
  final session = saved.sessionId!;
  final container = ProviderContainer(
    overrides: [
      applicationDatabaseProvider.overrideWith((ref) async => db),
      adminSessionProvider.overrideWith((ref) => admin),
    ],
  );
  Future<void> waitFor(Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsOneWidget);
  }

  dynamic surface() => tester.state(find.byType(MediaSurface));
  Future<void> frame() async {
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if ((surface().player as MediaPlayback?)?.hasRenderedFrame == true) {
        return;
      }
    }
    fail('Background video did not render');
  }

  try {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: PresentationScreen(runId: run.id),
        ),
      ),
    );
    await waitFor(find.text('Spin'));
    await frame();
    await expectLater(
      MediaHostApi().command('stale-handle', 'stop', 0, 0),
      throwsA(isA<PlatformException>()),
    );
    final playback = surface().player as MediaPlayback;
    await playback.seek(4000);
    await tester.pump(const Duration(milliseconds: 500));
    expect(await MediaHostApi().position(), greaterThanOrEqualTo(3500));
    await playback.seek(0);
    final beforeMemory = (await diagnostics.invokeMethod<int>('memory'))!;
    // Native decode, encrypted reads, decorative wheel and cue overlap real draws.
    final timings = <int>[];
    final tickets = <int>{};
    final wheel = tester.state(find.byType(PresentationScreen)) as dynamic;
    wheel.wheel.repeat();
    for (var i = 0; i < 999; i++) {
      final before = (await db.presentationSnapshots.read(run.id))!;
      final clock = Stopwatch()..start();
      final winner = await db.draws.draw(
        runId: run.id,
        sessionId: session,
        expectedVersion: before.version,
        requestId: newRequestId(),
      );
      timings.add(clock.elapsedMicroseconds);
      expect(tickets.add(winner.ticket), isTrue);
      await db.draws.acknowledge(
        runId: run.id,
        sessionId: session,
        drawId: winner.id,
      );
      if (i % 100 == 0) {
        await MediaHostApi().celebrate(.05);
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    wheel.wheel.stop();
    final afterMemory = (await diagnostics.invokeMethod<int>('memory'))!;
    // A real UI Spin commits the final winner before reveal and sound.
    await wheel.perform(() async {});
    await tester.pump();
    await waitFor(find.text('Spin'));
    await tester.ensureVisible(find.text('Spin'));
    final finalClock = Stopwatch()..start();
    await tester.tap(find.text('Spin'));
    await waitFor(find.text('Acknowledge result'));
    timings.add(finalClock.elapsedMicroseconds);
    timings.sort();
    debugPrint(
      'M5_DRAW_LOAD count=${timings.length} pool=100000 p50_us=${timings[timings.length ~/ 2]} p95_us=${timings[(timings.length * .95).floor()]} max_us=${timings.last} pss_before_kib=$beforeMemory pss_after_kib=$afterMemory final_sample_includes_ui=true',
    );
    expect(timings[(timings.length * .95).floor()], lessThanOrEqualTo(250000));
    final pending = (await db.presentationSnapshots.read(run.id))!;
    expect(pending.drawCount, 1000);
    expect(find.text('${pending.pendingTicket}'), findsOneWidget);
    expect(find.byType(RaffleWheel), findsOneWidget);
    await tester.ensureVisible(find.text('Pause'));
    await tester.tap(find.text('Pause'));
    await waitFor(find.text('Resume'));
    expect(
      (await db.presentationSnapshots.read(run.id))!.pendingTicket,
      pending.pendingTicket,
    );
    await tester.tap(find.text('Resume'));
    await waitFor(find.text('Acknowledge result'));
    // Exercise the production native interruption callback while a winner is pending.
    await frame();
    await diagnostics.invokeMethod<void>('interruptPlayback');
    await waitFor(find.text('Resume'));
    expect(
      (await db.presentationSnapshots.read(run.id))!.pendingTicket,
      pending.pendingTicket,
    );
    await tester.tap(find.text('Resume'));
    await waitFor(find.text('Acknowledge result'));
    await tester.ensureVisible(find.text('Acknowledge result'));
    await tester.tap(find.text('Acknowledge result'));
    await waitFor(find.text('Complete'));
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Spin'))
          .onPressed,
      isNull,
    );
    // Check real playlist transitions: still, GIF, bundled video, code animation.
    for (var i = 0; i < 5; i++) {
      surface().advance();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    }
    // A decoder error leaves the still and cannot change durable draw identity.
    for (var i = 0; i < 6 && surface().current.position != 5; i++) {
      surface().advance();
      await tester.pump(const Duration(milliseconds: 500));
    }
    await frame();
    await (surface().player as MediaPlayback).seek(4000);
    final maximumSource = await db.playbackSources.openVideo(
      runId: run.id,
      sessionId: session,
      role: 'background',
      position: 5,
    );
    expect(
      await maximumSource.read(
        maximumSource.byteLength - 16,
        16,
        generation: maximumSource.generation,
      ),
      List.filled(16, 0),
    );
    maximumSource.close();
    debugPrint('M5_MAXIMUM_SEEK_PASS');
    for (var i = 0; i < 5 && surface().player == null; i++) {
      surface().advance();
      await tester.pump(const Duration(milliseconds: 500));
    }
    await frame();
    await diagnostics.invokeMethod<void>('failPlayback');
    await tester.pump(const Duration(milliseconds: 500));
    expect(surface().failed, isTrue);
    final results = await db.results.read(run.id);
    expect(results!.draws, hasLength(1000));
    expect(results.draws.map((item) => item.ticket).toSet(), hasLength(1000));
    expect(tester.takeException(), isNull);
    debugPrint(
      'M5_PRESENTATION_PASS draws=1000 pending_preserved=true text_scale=200',
    );
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await db.presentation.stop(session);
    for (final entry in originals.entries) {
      expect(
        await platform.invokeMethod<String>('capture', {
          'capability': entry.key,
        }),
        entry.value,
        reason: 'Restore ${entry.key}',
      );
    }
  }
}
