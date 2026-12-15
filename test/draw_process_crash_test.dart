import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/raffle_results.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';

import 'guest_process_crash_test.dart' as fixture;
import 'presentation_coordinator_test.dart' as platform_fixture;

const run = '00000000-0000-4000-8000-000000000001';
const request = '00000000-0000-4000-8000-000000000002';

void main() {
  test('actual draw and acknowledgement survive process exits at transaction boundaries', () async {
    final root = await Directory.systemTemp.createTemp('ruffle-draw-crash-');
    addTearDown(() => root.delete(recursive: true));
    final flutter = Platform.environment['RUFFLE_FLUTTER_COMMAND'] ?? 'flutter';
    final project = await Directory('${root.path}/project').create();
    await fixture.copyTree(Directory('lib'), Directory('${project.path}/lib'));
    await fixture.copyTree(
      Directory('assets'),
      Directory('${project.path}/assets'),
    );
    await Directory('${project.path}/tool').create();
    await File('tool/draw_crash_fixture_test.dart')
        .copy('${project.path}/tool/draw_crash_fixture_test.dart');
    for (final file in ['pubspec.yaml', 'pubspec.lock']) {
      await File(file).copy('${project.path}/$file');
    }
    final packages = await Process.run(
      flutter,
      ['pub', 'get', '--offline'],
      workingDirectory: project.path,
      runInShell: Platform.isWindows,
    );
    expect(
      packages.exitCode,
      0,
      reason: '${packages.stdout}${packages.stderr}',
    );
    for (final stage in [
      ...DrawCheckpoint.values.map((point) => point.name),
      'afterAcknowledgement',
    ]) {
      final dir = await Directory('${root.path}/$stage').create();
      final child = await Process.run(
        flutter,
        [
          'test',
          '--no-pub',
          '--reporter',
          'expanded',
          'tool/draw_crash_fixture_test.dart',
        ],
        workingDirectory: project.path,
        environment: {
          'RUFFLE_DRAW_CRASH_DIRECTORY': dir.path,
          'RUFFLE_DRAW_CRASH_STAGE': stage,
        },
        runInShell: Platform.isWindows,
      );
      expect(child.exitCode, isNot(0));
      expect(
        await File('${dir.path}/checkpoint.txt').readAsString(),
        stage,
        reason: '${child.stdout}${child.stderr}',
      );
      final db = await EncryptedDatabase.open(
        File('${dir.path}/fixture.db'),
        fixture.Keys(),
        space: fixture.Space(),
      );
      try {
        final committed =
            stage == 'afterCommit' || stage == 'afterAcknowledgement';
        final acknowledged = stage == 'afterAcknowledgement';
        final coordinator = PresentationCoordinator(
          db,
          platform_fixture.Device(),
        );
        await coordinator.recover();
        final results = (await RaffleResultsService(db).read(run))!;
        expect(results.draws.length, committed ? 1 : 0, reason: stage);
        expect(results.remainingPrizes, committed ? 1 : 2);
        if (committed) {
          expect(results.draws.single.ticket, 101);
          expect(results.draws.single.acknowledged, acknowledged);
        }
        final pool = await db.write(
          (tx) => tx.select(
            'SELECT position,ticket_number FROM remaining_tickets WHERE run_id=? ORDER BY position',
            [run],
          ),
        );
        expect(
          pool.map((row) => row['ticket_number']),
          committed ? [102] : [101, 102],
        );
        expect(pool.map((row) => row['position']), committed ? [0] : [0, 1]);
        final mode = await db.write(
          (tx) => tx.select(
            'SELECT mode FROM presentation_sessions WHERE id=?',
            ['session'],
          ),
        );
        expect(mode.single['mode'], 'Recovery');
        await coordinator.resume('session');
        await coordinator.begin('session');
        final service = DrawService(
          db,
          now: () => DateTime.utc(2026),
          foreground: () => true,
          sample: (_) => 0,
        );
        final result = await service.draw(
          runId: run,
          sessionId: 'session',
          expectedVersion: 0,
          requestId: request,
        );
        expect(result.ticket, 101);
        expect(result.acknowledged, acknowledged);
        expect((await RaffleResultsService(db).read(run))!.draws, hasLength(1));
      } finally {
        await db.close();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 6)));
}
