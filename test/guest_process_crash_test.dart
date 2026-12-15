import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/registration/application/guest_service.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

const token = '00000000-0000-4000-8000-000000000001';
const second = '00000000-0000-4000-8000-000000000002';

class Keys implements DatabaseKeyStore {
  @override
  Future<String?> read() async => 'a' * 64;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> syncDirectory(String path) async {}
}

class Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String path) async => 4000000000;
}

class Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

Future<void> copyTree(Directory source, Directory target) async {
  await target.create(recursive: true);
  await for (final entity in source.list(recursive: true, followLinks: false)) {
    final relative = entity.path.substring(source.path.length + 1);
    final destination = '${target.path}${Platform.pathSeparator}$relative';
    if (entity is Directory) {
      await Directory(destination).create(recursive: true);
    } else if (entity is File) {
      await File(destination).parent.create(recursive: true);
      await entity.copy(destination);
    }
  }
}

void main() {
  for (final phase in ['before_commit', 'after_commit']) {
    test('abrupt process exit $phase preserves atomic recovery', () async {
      final dir = await Directory.systemTemp.createTemp('ruffle-crash-');
      addTearDown(() => dir.delete(recursive: true));
      final flutter =
          Platform.environment['RUFFLE_FLUTTER_COMMAND'] ?? 'flutter';
      // Isolate Flutter's native-asset build directory from the parent test.
      final project = await Directory('${dir.path}/project').create();
      await copyTree(Directory('lib'), Directory('${project.path}/lib'));
      await copyTree(Directory('assets'), Directory('${project.path}/assets'));
      await Directory('${project.path}/tool').create();
      await File('tool/guest_crash_fixture_test.dart')
          .copy('${project.path}/tool/guest_crash_fixture_test.dart');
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
          'tool/guest_crash_fixture_test.dart',
        ],
        workingDirectory: project.path,
        environment: {
          'RUFFLE_CRASH_DIRECTORY': dir.path,
          'RUFFLE_CRASH_PHASE': phase,
        },
        runInShell: Platform.isWindows,
      );
      expect(child.exitCode, isNot(0));
      expect('${child.stdout}${child.stderr}', contains('RUFFLE_CRASH_READY'));
      final db = await EncryptedDatabase.open(
        File('${dir.path}/fixture.db'),
        Keys(),
        space: Space(),
      );
      final session = AdminSession(Credential());
      addTearDown(() async {
        session.dispose();
        await db.close();
      });
      final service = GuestService(
        db,
        AdminMutationExecutor(db, session),
        now: () => DateTime.utc(2026),
      );
      final guests = await db.write((tx) => tx.select('SELECT id FROM guests'));
      if (phase == 'before_commit') {
        expect(guests, isEmpty);
        expect(await service.pendingConfirmation(), isNull);
        await service.append('e', 'Synthetic guest', token);
      } else {
        expect(guests, hasLength(1));
        expect(await service.pendingConfirmation(), token);
        await service.append('e', 'Synthetic guest', token);
        await expectLater(
          service.append('e', 'Other guest', second),
          throwsA(
            isA<GuestException>().having(
              (e) => e.failure,
              'failure',
              GuestFailure.pending,
            ),
          ),
        );
      }
      expect(await service.pendingConfirmation(), token);
      expect(
        await db.write((tx) => tx.select('SELECT id FROM guests')),
        hasLength(1),
      );
      await service.acknowledgeConfirmation(token);
      expect(await service.pendingConfirmation(), isNull);
      await service.append('e', 'Other guest', second);
      expect(
        await db.write((tx) => tx.select('SELECT id FROM guests')),
        hasLength(2),
      );
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
