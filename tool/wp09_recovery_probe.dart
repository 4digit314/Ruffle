import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/presentation/android_presentation_platform.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';
import 'package:ruffle/security/android_key_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  try {
    final dir = await getApplicationSupportDirectory();
    final db = await EncryptedDatabase.open(
      File('${dir.path}/wp09-recovery.db'),
      const AndroidDatabaseKeyStore(),
    );
    final coordinator = PresentationCoordinator(
      db,
      const AndroidPresentationPlatform(),
    );
    final sessions = await db.write(
      (tx) => tx.select('SELECT id FROM presentation_sessions'),
    );
    if (sessions.isEmpty) {
      await db.write((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('synthetic-event','test','test','','2026-01-01',NULL,'UTC',NULL,'GB','test',10,1,'Open',0,NULL,0,1,1)",
        );
        await tx.execute(
          "INSERT INTO raffle_runs VALUES ('synthetic-run','synthetic-event',1,1,0,NULL,1,'hash','{}',0,1)",
        );
        await tx.execute(
          "INSERT INTO draws VALUES ('synthetic-draw','synthetic-run',0,1,'synthetic-request',1,NULL)",
        );
        await tx.execute(
          "UPDATE raffle_runs SET draw_count=1,pending_draw_id='synthetic-draw' WHERE id='synthetic-run'",
        );
      });
      await coordinator.acquire('synthetic-session', 'synthetic-run', 1);
      await coordinator.apply(
        'synthetic-session',
        'brightness',
        '0.75',
        'synthetic-token',
      );
      debugPrint('WP09 RECOVERY ACTIVE');
      await Future<void>.delayed(const Duration(minutes: 2));
      debugPrint('WP09 RECOVERY FAIL: force-stop not received');
    } else {
      await coordinator.recover();
      final state = await db.write(
        (tx) async => (
          await tx.select(
            "SELECT mode,is_foreground,recovery_required FROM presentation_sessions WHERE id='synthetic-session'",
          ),
          await tx.select(
            "SELECT draw_count,pending_draw_id FROM raffle_runs WHERE id='synthetic-run'",
          ),
          await tx.select(
            "SELECT ticket_number,reveal_ack_at FROM draws WHERE id='synthetic-draw'",
          ),
          await tx.select(
            "SELECT phase FROM presentation_restore WHERE session_id='synthetic-session' AND capability='brightness'",
          ),
        ),
      );
      if (state.$1.single['mode'] != 'Recovery' ||
          state.$1.single['is_foreground'] != 0 ||
          state.$1.single['recovery_required'] != 0 ||
          state.$2.single['draw_count'] != 1 ||
          state.$2.single['pending_draw_id'] != 'synthetic-draw' ||
          state.$3.single['ticket_number'] != 1 ||
          state.$3.single['reveal_ack_at'] != null ||
          state.$4.single['phase'] != 'complete') {
        throw StateError('Persisted recovery mismatch');
      }
      await coordinator.resume('synthetic-session');
      await coordinator.pause('synthetic-session');
      await coordinator.resume('synthetic-session');
      await coordinator.stop('synthetic-session');
      final run = await db.write(
        (tx) => tx.select(
          "SELECT draw_count,pending_draw_id FROM raffle_runs WHERE id='synthetic-run'",
        ),
      );
      if (run.single['draw_count'] != 1 ||
          run.single['pending_draw_id'] != 'synthetic-draw') {
        throw StateError('Stop altered winner');
      }
      debugPrint('WP09 RECOVERY PASS');
    }
    await db.close();
  } catch (error) {
    debugPrint('WP09 RECOVERY FAIL: $error');
  }
}
