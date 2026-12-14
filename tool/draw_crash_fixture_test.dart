import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';

class _Keys implements DatabaseKeyStore {
  @override
  Future<String?> read() async => 'a' * 64;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> syncDirectory(String path) async {}
}

class _Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String path) async => 4000000000;
}

const run = '00000000-0000-4000-8000-000000000001';
const request = '00000000-0000-4000-8000-000000000002';

void main() {
  test('commit draw then terminate process', () async {
    final directory = Platform.environment['RUFFLE_DRAW_CRASH_DIRECTORY']!;
    final db = await EncryptedDatabase.open(
      File('$directory/fixture.db'),
      _Keys(),
      space: _Space(),
    );
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('e','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,102)");
    });
    await RaffleStartService(
      db,
      now: () => DateTime.utc(2026),
    ).start('e', 0, run);
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO presentation_sessions VALUES ('session',?,'Running',1,0,1)",
        [run],
      ),
    );
    final stage =
        Platform.environment['RUFFLE_DRAW_CRASH_STAGE'] ?? 'afterCommit';
    void terminate() {
      File('$directory/checkpoint.txt').writeAsStringSync(stage, flush: true);
      exit(73);
    }

    final service = DrawService(
      db,
      now: () => DateTime.utc(2026),
      foreground: () => true,
      sample: (_) => 0,
      checkpoint: (point) {
        if (point.name == stage) terminate();
      },
    );
    await service.draw(
      runId: run,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: request,
    );
    if (stage == 'afterAcknowledgement') {
      await service.acknowledge(
        runId: run,
        sessionId: 'session',
        drawId: request,
      );
      terminate();
    }
    fail('Unknown crash stage');
  });
}
