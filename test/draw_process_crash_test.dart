import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';

import 'guest_process_crash_test.dart' as fixture;

const run = '00000000-0000-4000-8000-000000000001';
const request = '00000000-0000-4000-8000-000000000002';

void main() {
  test(
    'committed draw survives abrupt process termination and retry',
    () async {
      final dir = await Directory.systemTemp.createTemp('ruffle-draw-crash-');
      addTearDown(() => dir.delete(recursive: true));
      final flutter =
          Platform.environment['RUFFLE_FLUTTER_COMMAND'] ?? 'flutter';
      final project = await Directory('${dir.path}/project').create();
      await fixture.copyTree(
        Directory('lib'),
        Directory('${project.path}/lib'),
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
        environment: {'RUFFLE_DRAW_CRASH_DIRECTORY': dir.path},
        runInShell: Platform.isWindows,
      );
      expect(child.exitCode, isNot(0));
      expect(
        '${child.stdout}${child.stderr}',
        contains('RUFFLE_DRAW_COMMITTED'),
      );
      final db = await EncryptedDatabase.open(
        File('${dir.path}/fixture.db'),
        fixture.Keys(),
        space: fixture.Space(),
      );
      addTearDown(db.close);
      final service = DrawService(
        db,
        now: () => DateTime.utc(2026),
        foreground: () => false,
      );
      final result = await service.draw(
        runId: run,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: request,
      );
      expect(result.ticket, 101);
      expect(result.acknowledged, isFalse);
      final state = await db.write(
        (tx) async => (
          await tx.select(
            'SELECT draw_count,pending_draw_id FROM raffle_runs WHERE id=?',
            [run],
          ),
          await tx.select(
            'SELECT ticket_number FROM remaining_tickets WHERE run_id=?',
            [run],
          ),
          await tx.select('SELECT id FROM draws WHERE run_id=?', [run]),
        ),
      );
      expect(state.$1.single['draw_count'], 1);
      expect(state.$1.single['pending_draw_id'], request);
      expect(state.$2.single['ticket_number'], 102);
      expect(state.$3, hasLength(1));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
