import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/admin_session.dart';

class Keys implements DatabaseKeyStore {
  String? key;
  bool unavailable = false;
  @override
  Future<String?> read() async {
    if (unavailable) throw StateError('unavailable');
    return key;
  }

  @override
  Future<void> write(String value) async {
    key = value;
  }

  @override
  Future<void> syncDirectory(String path) async {}
}

class Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String directory) async => 4 * 1024 * 1024 * 1024;
}

class Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

void main() {
  test('application database requires admin and preserves data when key is unavailable', () async {
    final dir = await Directory.systemTemp.createTemp('ruffle-app-db-');
    final keys = Keys();
    final session = AdminSession(Credential());
    addTearDown(() async {
      session.dispose();
      await dir.delete(recursive: true);
    });
    var db = await ApplicationDatabase.open(
      directory: dir,
      keys: keys,
      session: session,
      space: Space(),
    );
    Future<void> write() => db.adminMutations.execute(
      (tx) => tx.execute(
        "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('synthetic','admin',1,'{}')",
      ),
    );
    expect(write, throwsA(isA<AdminAuthenticationRequired>()));
    await session.authenticate();
    await write();
    await db.close();
    final file = File('${dir.path}${Platform.pathSeparator}ruffle.db');
    final before = await file.readAsBytes();
    keys.unavailable = true;
    await expectLater(
      ApplicationDatabase.open(
        directory: dir,
        keys: keys,
        session: session,
        space: Space(),
      ),
      throwsA(
        isA<StoreException>().having(
          (e) => e.failure,
          'failure',
          StoreFailure.keyUnavailable,
        ),
      ),
    );
    expect(await file.readAsBytes(), before);
    keys.unavailable = false;
    db = await ApplicationDatabase.open(
      directory: dir,
      keys: keys,
      session: session,
      space: Space(),
    );
    final rows = await db.adminMutations.execute(
      (tx) => tx.select('SELECT action FROM audit_entries'),
    );
    expect(rows.single['action'], 'synthetic');
    await db.close();
  });
}
