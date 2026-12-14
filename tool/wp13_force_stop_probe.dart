import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';
import 'package:ruffle/presentation/android_presentation_platform.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';
import 'package:ruffle/security/android_key_store.dart';

const _run = '00000000-0000-4000-8000-000000000001';
const _request = '00000000-0000-4000-8000-000000000002';
const _maximumPool = bool.fromEnvironment('RUFFLE_MAXIMUM_POOL');
const _interruptTransaction = bool.fromEnvironment(
  'RUFFLE_INTERRUPT_TRANSACTION',
);

class _Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String path) async => 4000000000;
}

// This entry point is built only into the isolated synthetic test application.
// The first launch commits a draw; the host force-stops it at the marker. The
// second launch checks Android keystore, encrypted DB and presentation recovery.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('Synthetic recovery check'))),
    ),
  );
  try {
    final dir = await getApplicationSupportDirectory();
    final db = await EncryptedDatabase.open(
      File('${dir.path}/synthetic-force-stop.db'),
      const AndroidDatabaseKeyStore(),
      space: _Space(),
    );
    final rows = await db.write(
      (tx) => tx.select('SELECT id FROM raffle_runs'),
    );
    if (rows.isEmpty) {
      await db.write((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('e','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        );
        await tx.execute(
          "INSERT INTO ticket_ranges VALUES ('e',0,?,?)",
          _maximumPool ? [1, 100000] : [101, 102],
        );
      });
      final clock = Stopwatch()..start();
      await RaffleStartService(
        db,
        now: () => DateTime.utc(2026),
      ).start('e', 0, _run);
      await db.write(
        (tx) => tx.execute(
          "INSERT INTO presentation_sessions VALUES ('session',?,'Running',1,0,1)",
          [_run],
        ),
      );
      await DrawService(
        db,
        now: () => DateTime.utc(2026),
        foreground: () => true,
        sample: (_) => 0,
      ).draw(
        runId: _run,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: _request,
      );
      debugPrint(
        'RUFFLE_FORCE_STOP_COMMITTED elapsed_ms=${clock.elapsedMilliseconds}',
      );
      if (_interruptTransaction) {
        await db.write((tx) async {
          await tx.execute(
            'DELETE FROM remaining_tickets WHERE run_id=? AND position=0',
            [_run],
          );
          debugPrint('RUFFLE_TRANSACTION_OPEN');
          await Completer<void>().future;
        });
      }
    } else {
      final coordinator = PresentationCoordinator(
        db,
        const AndroidPresentationPlatform(),
      );
      await coordinator.recover();
      final snapshot = await PresentationSnapshotService(db).read(_run);
      final retry =
          await DrawService(
            db,
            now: () => DateTime.utc(2026),
            foreground: () => coordinator.isForeground,
          ).draw(
            runId: _run,
            sessionId: 'session',
            expectedVersion: 0,
            requestId: _request,
          );
      final state = await db.write(
        (tx) async => (
          await tx.select(
            'SELECT COUNT(*) AS n,MIN(ticket_number) AS lo,MAX(ticket_number) AS hi FROM remaining_tickets WHERE run_id=?',
            [_run],
          ),
          await tx.select('SELECT id FROM draws WHERE run_id=?', [_run]),
        ),
      );
      if (snapshot == null ||
          snapshot.sessionMode != 'Recovery' ||
          snapshot.pendingDrawId != _request ||
          snapshot.pendingTicket != (_maximumPool ? 1 : 101) ||
          retry.ticket != (_maximumPool ? 1 : 101) ||
          retry.acknowledged ||
          state.$1.length != 1 ||
          state.$1.single['n'] != (_maximumPool ? 99999 : 1) ||
          state.$1.single['lo'] != (_maximumPool ? 2 : 102) ||
          state.$1.single['hi'] != (_maximumPool ? 100000 : 102) ||
          state.$2.length != 1) {
        throw StateError('Synthetic recovery verification failed');
      }
      debugPrint('RUFFLE_FORCE_STOP_RECOVERED');
    }
  } catch (error, stack) {
    debugPrint('RUFFLE_FORCE_STOP_FAILED: $error');
    debugPrintStack(stackTrace: stack);
  }
}
