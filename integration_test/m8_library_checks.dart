// Device-only functional phase. Its live-test timings are never ambient metrics.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/application/winter_clock.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';
import 'package:ruffle/features/media/presentation/media_assignments_screen.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/security/platform_credential.dart';
import 'package:ruffle/features/media/application/media_library.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/platform/media_playback.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/features/media/presentation/winter_scene.dart';

import '../tool/package_theme_posters_test.dart' as posters;
import 'event_management_ui_test.dart' as fixture;

void record(String name, [Map<String, dynamic> data = const {}]) =>
    debugPrintSynchronously('M8_EVENT ${jsonEncode({'event': name, ...data})}');

Future<void> checkLibrary(
  WidgetTester tester,
  Map<String, dynamic> smoke,
) async {
  final directory = await (await getTemporaryDirectory()).createTemp(
    'm8-library-',
  );
  final admin = AdminSession(fixture.Credential());
  await admin.authenticate();
  final db = await ApplicationDatabase.open(
    directory: directory,
    keys: fixture.Keys(),
    session: admin,
    space: fixture.Space(),
  );
  final container = ProviderContainer(
    overrides: [
      applicationDatabaseProvider.overrideWith((ref) async => db),
      adminSessionProvider.overrideWith((ref) => admin),
    ],
  );
  container.read(adminSessionProvider);
  String? session;
  Future<void> waitFor(Finder finder) async {
    for (var i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsOneWidget);
  }

  Future<void> prepared() async {
    for (var i = 0; i < 100; i++) {
      final hosts = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => posters.preparedHost(w.painter))
          .whereType<Object>()
          .toList();
      if (hosts.length == 1) {
        final dynamic host = hosts.single;
        if (host.imageCount == 21 && !host.cacheFailed) return;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    fail('Selected host did not prepare');
  }

  WinterClock clock() {
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .singleWhere((p) => posters.preparedHost(p) != null);
    final dynamic frame = painter;
    return frame.time as WinterClock;
  }

  Future<void> preview(
    ThemeEntry entry, {
    bool reduced = true,
    bool paused = false,
    bool revealing = false,
    int celebration = 0,
  }) => tester.pumpWidget(
    MaterialApp(
      home: BundledThemeScene(
        entry: entry,
        reducedMotion: reduced,
        paused: paused,
        revealing: revealing,
        celebration: celebration,
      ),
    ),
  );
  try {
    await db.presentationDefaults.save(
      expectedVersion: 0,
      brightness: 75,
      audio: 0,
      options: const PresentationOptions(
        sound: false,
        bluetoothReminder: false,
      ),
    );
    var decoded = 0;
    for (final entry in ThemeLibrary.entries) {
      final png = await rootBundle.load(entry.thumbnail);
      final codec = await ui.instantiateImageCodec(png.buffer.asUint8List());
      try {
        final image = (await codec.getNextFrame()).image;
        expect((image.width, image.height), (320, 200));
        image.dispose();
      } finally {
        codec.dispose();
      }
      await preview(entry);
      await prepared();
      expect(clock().isAnimating, isFalse);
      expect(find.byType(AndroidView), findsNothing);
      expect(tester.takeException(), isNull, reason: entry.key);
      decoded++;
      if (decoded % 24 == 0) record('libraryProgress', {'posters': decoded});
    }
    smoke['library191PostersAndStaticRenderers'] = decoded;
    await tester.pumpWidget(const SizedBox());
    for (final family in ThemeFamily.values.where(
      (f) => f != ThemeFamily.winter,
    )) {
      final entry = ThemeLibrary.defaults.firstWhere((e) => e.family == family);
      await preview(entry, reduced: false);
      await prepared();
      await waitFor(find.text('Skip intro'));
      await tester.tap(find.text('Skip intro'));
      await tester.pump(const Duration(milliseconds: 200));
      final time = clock();
      expect(time.introVisible.value, isFalse);
      final start = time.frame;
      await tester.pump(const Duration(seconds: 1));
      expect(time.frame, greaterThan(start));
      await preview(entry, reduced: false, paused: true);
      final pausedFrame = time.frame;
      await tester.pump(const Duration(seconds: 1));
      expect(time.frame, pausedFrame);
      await preview(entry, reduced: false, revealing: true);
      await tester.pump(const Duration(seconds: 1));
      expect(time.frame, pausedFrame);
      await preview(entry, reduced: false, celebration: 1);
      await tester.pump(const Duration(milliseconds: 500));
      expect(time.celebrationProgress, isNotNull);
      expect(time.frame, greaterThan(pausedFrame));
      record('capture', {'name': 'library-${family.name}'});
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
    smoke['librarySevenFamiliesIntroPauseRevealCelebration'] = true;
    await tester.pumpWidget(const SizedBox());
    const nativeControl = MethodChannel('ruffle/m8_test');
    await admin.authenticate();
    final videoData = await rootBundle.load('assets/media/drift.mp4');
    final thumb = await rootBundle.load('assets/media/still.png');
    final imported = await db.mediaLibrary.import(
      _BundledVideoFixture(
        videoData.buffer.asUint8List(),
        thumb.buffer.asUint8List(),
      ),
    );
    await db.mediaDefaults.replace(
      [DefaultEventMedia(role: 'background', position: 0, assetId: imported)],
      expectedVersion: 0,
      ownerId: 'home',
    );
    Future<void> video(PresentationMedia item, {bool paused = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: MediaSurface(
              key: ValueKey(item.assetId ?? item.bundledKey),
              db: db,
              runId: '',
              sessionId: '',
              paused: paused,
              entries: [item],
              options: const PresentationOptions(sound: false),
            ),
          ),
        );
    for (final item in [
      const PresentationMedia(0, null, 'ruffle.drift', 'bundled', null),
      const PresentationMedia(0, null, 'ruffle.aurora', 'bundled', null),
      PresentationMedia(0, imported, null, 'video', null),
    ]) {
      await video(item);
      MediaPlayback? player;
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final dynamic surface = tester.state(find.byType(MediaSurface));
        player = surface.player as MediaPlayback?;
        if (player?.hasRenderedFrame == true) break;
      }
      expect(player?.hasRenderedFrame, isTrue);
      await player!.seek(4000);
      await tester.pump(const Duration(milliseconds: 300));
      expect(await player.position(), greaterThanOrEqualTo(3500));
      await video(item, paused: true);
      await tester.pump(const Duration(milliseconds: 500));
      final dynamic pausedSurface = tester.state(find.byType(MediaSurface));
      expect(pausedSurface.player, isNull);
      final pausedPosition = pausedSurface.resumeMs as int;
      expect(pausedPosition, greaterThanOrEqualTo(3500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(pausedSurface.resumeMs, pausedPosition);
      await video(item);
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final dynamic surface = tester.state(find.byType(MediaSurface));
        player = surface.player as MediaPlayback?;
        if (player?.hasRenderedFrame == true) break;
      }
      expect(player?.hasRenderedFrame, isTrue);
      expect(
        await player!.position(),
        greaterThanOrEqualTo(pausedPosition - 250),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
    await expectLater(
      MediaHostApi().command('stale-handle', 'stop', 0, 0),
      throwsA(isA<PlatformException>()),
    );
    smoke['nativeBundledAndEncryptedImportedVideoSeekPauseResume'] = true;
    await admin.authenticate();
    await db.mediaDefaults.replace(
      const [],
      expectedVersion: 1,
      ownerId: 'home',
    );
    // Real production assignment screen and dialog, with isolated synthetic DB.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MediaAssignmentsScreen()),
      ),
    );
    await waitFor(find.text('Browse built-in themes'));
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Home background').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Browse built-in themes'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(DropdownButton<ThemeFamily>));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.text('France').last);
    await tester.tap(find.text('France').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(DropdownButton<ThemeLight>));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Sunset').last);
    await tester.pump(const Duration(milliseconds: 300));
    final selected = ThemeLibrary.entries.firstWhere(
      (e) => e.family == ThemeFamily.france && e.light == ThemeLight.sunset,
    );
    await tester.tap(find.text(selected.title));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Save media'));
    await tester.tap(find.text('Save media'));
    await waitFor(find.text('Media saved'));
    expect(
      (await db.presentationSnapshots.home()).media.single.bundledKey,
      selected.key,
    );
    smoke['homePickerSavedExactLightingKey'] = selected.key;
    await tester.pumpWidget(const SizedBox());
    await admin.authenticate();
    await db.mediaDefaults.replaceEventDefaults([
      for (final (i, entry) in ThemeLibrary.entries.indexed)
        DefaultEventMedia(
          role: 'background',
          position: i,
          bundledKey: entry.key,
        ),
    ], expectedVersion: 0);
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('lib','Synthetic library raffle','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('lib',0,101,103)");
    });
    final run = await db.enterPlay(
      (await db.playCatalog.lookup('lib'))!,
      newRequestId(),
    );
    final first = (await db.presentationSnapshots.read(run.id))!;
    session = first.sessionId;
    final keys = ThemeLibrary.entries.map((e) => e.key).toList();
    expect(first.media.map((m) => m.bundledKey), keys);
    await db.mediaDefaults.replaceEventDefaults(const [], expectedVersion: 1);
    expect(
      (await db.presentationSnapshots.read(run.id))!.media
          .map((m) => m.bundledKey),
      keys,
    );
    expect(
      (await db.presentationSnapshots.home()).media.single.bundledKey,
      selected.key,
    );
    await expectLater(
      db.mediaDefaults.replace(
        const [],
        expectedVersion: 0,
        ownerType: 'event',
        ownerId: 'lib',
      ),
      throwsStateError,
    );
    await db.presentation.stop(session!);
    session = null;
    final resumed = await db.enterPlay(
      (await db.playCatalog.lookup('lib'))!,
      newRequestId(),
    );
    session = (await db.presentationSnapshots.read(resumed.id))!.sessionId;
    expect(resumed.id, run.id);
    expect(
      (await db.presentationSnapshots.read(run.id))!.media
          .map((m) => m.bundledKey),
      keys,
    );
    smoke['all191FrozenKeysResumeAndHomePreserved'] = true;
    await db.presentation.stop(session!);
    session = null;
    await db.presentationDefaults.save(
      expectedVersion: (await db.presentationDefaults.read()).version,
      brightness: 75,
      audio: 0,
      options: const PresentationOptions(
        reducedMotion: true,
        sound: false,
        bluetoothReminder: false,
      ),
    );
    for (final family in ThemeFamily.values) {
      await admin.authenticate();
      final entry = ThemeLibrary.entries.firstWhere((e) => e.family == family);
      final eventId = 'visual-${family.name}';
      await db.adminMutations.execute((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES (?, 'Synthetic library winner','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
          [eventId, date],
        );
        await tx.execute("INSERT INTO ticket_ranges VALUES (?,0,101,103)", [
          eventId,
        ]);
      });
      final version = (await db.mediaDefaults.read()).version;
      await db.mediaDefaults.replaceEventDefaults([
        DefaultEventMedia(
          role: 'background',
          position: 0,
          bundledKey: entry.key,
        ),
      ], expectedVersion: version);
      final visual = await db.enterPlay(
        (await db.playCatalog.lookup(eventId))!,
        newRequestId(),
      );
      session = (await db.presentationSnapshots.read(visual.id))!.sessionId;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: PresentationScreen(
              key: ValueKey(visual.id),
              runId: visual.id,
            ),
          ),
        ),
      );
      await waitFor(find.text('Spin'));
      await prepared();
      await tester.ensureVisible(find.text('Spin'));
      await tester.tap(find.text('Spin'));
      await waitFor(find.text('Acknowledge result'));
      await tester.ensureVisible(find.text('Acknowledge result'));
      final saved = (await db.presentationSnapshots.read(visual.id))!;
      expect(saved.drawCount, 1);
      expect(saved.pendingDrawId, isNotNull);
      expect(clock().isAnimating, isFalse);
      record('capture', {'name': 'winner-${family.name}-200pct'});
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Acknowledge result'));
      await waitFor(find.text('Spin'));
      expect(
        (await db.presentationSnapshots.read(visual.id))!.pendingDrawId,
        isNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await db.presentation.stop(session!);
      session = null;
    }
    smoke['eightFamiliesWinnerOverlays200PercentAndAcknowledgement'] = true;
    if (const bool.fromEnvironment('RUFFLE_M8_ATTENDED_AUTH')) {
      final winter = ThemeLibrary.defaults.firstWhere(
        (e) => e.family == ThemeFamily.winter,
      );
      await preview(winter, reduced: false);
      await prepared();
      await tester.pump(const Duration(seconds: 2));
      record('lockReady');
      await Future<void>.delayed(const Duration(seconds: 1));
      final locked = (await nativeControl.invokeMapMethod<String, dynamic>(
        'snapshot',
      ))!;
      record('lockObserved', {'locked': locked['deviceLocked']});
      expect(locked['deviceLocked'], isTrue);
      expect((locked['views'] as List).single['active'], isFalse);
      for (
        var i = 0;
        i < 6000 && tester.binding.lifecycleState != AppLifecycleState.resumed;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(tester.binding.lifecycleState, AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      expect(
        (await nativeControl.invokeMapMethod<String, dynamic>(
          'snapshot',
        ))!['deviceLocked'],
        isFalse,
      );
      final snow =
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) => w is CustomPaint && w.painter is WinterHostPainter,
                    ),
                  )
                  .painter
              as WinterHostPainter;
      expect(snow.time.isAnimating, isTrue);
      smoke['physicalScreenLockUnlockHybridResume'] = true;
      await tester.pumpWidget(const SizedBox());
      record('authenticationReady');
      final real = AdminSession(const PlatformDeviceCredential());
      try {
        expect(await real.authenticate(), CredentialResult.success);
        expect(real.isAuthorized, isTrue);
        real.lock();
        expect(real.isAuthorized, isFalse);
        smoke['nativeAdminCredentialSuccessAndRelock'] = true;
      } finally {
        real.dispose();
      }
    } else {
      smoke['nativeAdminCredentialSuccessAndRelock'] =
          'Not requested in this run; see separate attended checkpoint';
    }
    await nativeControl.invokeMethod<void>(
      'saveReport',
      jsonEncode({'stage': 'libraryFunctionalCheckpoint', 'smoke': smoke}),
    );
    record('libraryComplete', {
      'posters': decoded,
      'families': 8,
      'frozenKeys': keys.length,
    });
  } finally {
    await tester.pumpWidget(const SizedBox());
    if (session != null) await db.presentation.stop(session);
    await db.close();
    container.dispose();
    await directory.delete(recursive: true);
  }
}

// Trusted, original bundled fixture: verifies staged bytes exactly. The later
// Android decoder exercises native playback; this does not certify a system picker.
class _BundledVideoFixture implements MediaImportSource {
  _BundledVideoFixture(this.bytes, this.thumbnail);
  final Uint8List bytes, thumbnail;
  int offset = 0;
  @override
  Future<MediaDescription> inspect() async => MediaDescription(
    kind: 'video',
    mime: 'video/mp4',
    byteLength: bytes.length,
    width: 1280,
    height: 720,
    durationMs: 8000,
    thumbnail: thumbnail,
  );
  @override
  Future<Uint8List?> next() async {
    if (offset == bytes.length) return null;
    final end = (offset + 256 * 1024).clamp(0, bytes.length);
    final chunk = Uint8List.sublistView(bytes, offset, end);
    offset = end;
    return chunk;
  }

  @override
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int, int) read,
  ) async {
    for (var start = 0; start < bytes.length; start += 256 * 1024) {
      final end = (start + 256 * 1024).clamp(0, bytes.length);
      expect(await read(start, end - start), bytes.sublist(start, end));
    }
    return inspect();
  }

  @override
  Future<void> close() async {}
}
