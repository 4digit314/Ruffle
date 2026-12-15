import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/media_playlist.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;
import 'presentation_coordinator_test.dart' as platform_fixture;

void main() {
  for (final immersiveSupported in [true, false]) {
    test(
      'home and event snapshots survive resume (immersive supported: $immersiveSupported)',
      () async {
        final dir = await Directory.systemTemp.createTemp('ruffle-m5-freeze-');
        final admin = AdminSession(fixture.Credential());
        await admin.authenticate();
        final device = platform_fixture.WindowDevice();
        if (!immersiveSupported) device.values.remove('immersive');
        final db = await ApplicationDatabase.open(
          directory: dir,
          keys: fixture.Keys(),
          session: admin,
          space: fixture.Space(),
          platform: device,
        );
        addTearDown(() async {
          await db.close();
          admin.dispose();
          await dir.delete(recursive: true);
        });
        final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
        await db.adminMutations.execute((tx) async {
          await tx.execute(
            "INSERT INTO events VALUES ('e','Synthetic','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
            [date],
          );
          await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,103)");
        });
        const options = PresentationOptions(
          mode: MediaSelectionMode.ordered,
          dwellMs: 3000,
          crop: false,
          reducedMotion: true,
          counterCorner: 'bottomLeft',
          landscape: false,
          sound: false,
          bluetoothReminder: false,
        );
        await db.presentationDefaults.save(
          expectedVersion: 0,
          brightness: 40,
          audio: 20,
          options: options,
        );
        await db.presentationDefaults.save(
          expectedVersion: 0,
          eventId: 'e',
          brightness: 50,
          audio: 30,
          options: options,
        );
        await db.mediaDefaults.replaceEventDefaults(const [
          DefaultEventMedia(
            role: 'background',
            position: 0,
            bundledKey: 'ruffle.drift',
          ),
          DefaultEventMedia(
            role: 'background',
            position: 1,
            bundledKey: 'ruffle.still',
            dwellMs: 5000,
          ),
        ], expectedVersion: 0);
        await db.mediaDefaults.replace(
          const [
            DefaultEventMedia(
              role: 'background',
              position: 0,
              bundledKey: 'ruffle.motion',
            ),
          ],
          expectedVersion: 0,
          ownerId: 'home',
        );
        const run = '00000000-0000-4000-8000-000000000005';
        await db.enterPlay((await db.playCatalog.lookup('e'))!, run);
        final first = (await db.presentationSnapshots.read(run))!;
        expect(first.options.toJson(), options.toJson());
        expect(first.audio, 30);
        expect(first.media.map((item) => item.bundledKey), [
          'ruffle.drift',
          'ruffle.still',
        ]);
        expect(device.values['brightness'], '0.5');
        expect(device.values['orientation'], '-1');
        await db.presentationDefaults.save(
          expectedVersion: 1,
          brightness: 90,
          audio: 90,
          options: const PresentationOptions(),
        );
        await db.mediaDefaults.replaceEventDefaults(
          const [],
          expectedVersion: 1,
        );
        expect(
          (await db.presentationSnapshots.home()).media.single.bundledKey,
          'ruffle.motion',
        );
        expect(
          (await db.presentationSnapshots.read(run))!.options.toJson(),
          options.toJson(),
        );
        final locked = await db.presentationDefaults.read(eventId: 'e');
        expect(locked.editable, isFalse);
        expect(locked.brightness, 50);
        await expectLater(
          db.presentationDefaults.save(
            expectedVersion: 1,
            eventId: 'e',
            brightness: 60,
            audio: 60,
          ),
          throwsStateError,
        );
        await expectLater(
          db.mediaDefaults.replace(
            const [],
            expectedVersion: 0,
            ownerType: 'event',
            ownerId: 'e',
          ),
          throwsStateError,
        );
        await db.presentation.pause(first.sessionId!);
        expect(device.values['brightness'], '-1.0');
        await db.presentation.resume(first.sessionId!);
        await db.presentation.prepareFromSnapshot(first.sessionId!);
        await db.presentation.begin(first.sessionId!);
        expect(device.values['brightness'], '0.5');
        await db.presentation.stop(first.sessionId!);
        expect(device.values, {
          'brightness': '-1.0',
          'keepAwake': 'false',
          if (immersiveSupported) 'immersive': '0',
          'orientation': '-1',
        });
        final resumed = await db.enterPlay(
          (await db.playCatalog.lookup('e'))!,
          '00000000-0000-4000-8000-000000000006',
        );
        expect(resumed.id, run);
        expect(resumed.resumed, isTrue);
        expect((await db.presentationSnapshots.read(run))!.audio, 30);
      },
    );
  }
}
