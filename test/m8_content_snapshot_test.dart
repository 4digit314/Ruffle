import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;
import 'presentation_coordinator_test.dart' as platform_fixture;

void main() {
  test(
    'winter keys freeze in a run without replacing assigned home media',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'ruffle-m8-snapshot-',
      );
      final admin = AdminSession(fixture.Credential());
      await admin.authenticate();
      final db = await ApplicationDatabase.open(
        directory: directory,
        keys: fixture.Keys(),
        session: admin,
        space: fixture.Space(),
        platform: platform_fixture.WindowDevice(),
      );
      addTearDown(() async {
        await db.close();
        admin.dispose();
        await directory.delete(recursive: true);
      });
      final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      await db.adminMutations.execute((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('e','Synthetic','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
          [date],
        );
        await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,103)");
      });
      await db.mediaDefaults.replaceEventDefaults([
        for (final preset in WinterPreset.values)
          DefaultEventMedia(
            role: 'background',
            position: preset.index,
            bundledKey: preset.key,
          ),
      ], expectedVersion: 0);
      await db.mediaDefaults.replace(
        const [
          DefaultEventMedia(
            role: 'background',
            position: 0,
            bundledKey: 'ruffle.still',
          ),
        ],
        expectedVersion: 0,
        ownerId: 'home',
      );
      const run = '00000000-0000-4000-8000-000000000008';
      await db.enterPlay((await db.playCatalog.lookup('e'))!, run);
      final first = (await db.presentationSnapshots.read(run))!;
      final expected = WinterPreset.values.map((p) => p.key).toList();
      expect(first.media.map((m) => m.bundledKey), expected);
      await db.mediaDefaults.replaceEventDefaults(const [], expectedVersion: 1);
      expect(
        (await db.presentationSnapshots.read(run))!.media
            .map((m) => m.bundledKey),
        expected,
      );
      expect(
        (await db.presentationSnapshots.home()).media.single.bundledKey,
        'ruffle.still',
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
      await db.presentation.stop(first.sessionId!);
      final resumed = await db.enterPlay(
        (await db.playCatalog.lookup('e'))!,
        '00000000-0000-4000-8000-000000000009',
      );
      expect(resumed.id, run);
      expect(
        (await db.presentationSnapshots.read(run))!.media
            .map((m) => m.bundledKey),
        expected,
      );
    },
  );
}
