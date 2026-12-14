import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';

class Keys implements DatabaseKeyStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String key) async {
    value = key;
  }

  @override
  Future<void> syncDirectory(String path) async {}
}

class Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String path) async => 4 * 1024 * 1024 * 1024;
}

class WindowDevice implements PresentationPlatform {
  final values = <String, String>{
    'brightness': '-1.0',
    'keepAwake': 'false',
    'immersive': '0',
    'orientation': '-1',
  };
  @override
  Future<String?> capture(String capability) async => values[capability];
  @override
  Future<String> apply(String capability, String? value, String token) async {
    values[capability] = value!;
    return 'applied';
  }

  @override
  Future<String> restore(
    String capability,
    String? original,
    String? applied,
    String token,
  ) async {
    if (values[capability] != applied) return 'unchanged';
    values[capability] = original!;
    return 'restored';
  }

  @override
  Future<void> releaseTransientResources() async {}
}

class Device implements PresentationPlatform {
  String? current = 'original';
  bool crashApply = false;
  bool denied = false;
  String? failureCapability;
  final restoreCalls = <String>[];
  int releases = 0;
  @override
  Future<String?> capture(String capability) async => current;
  @override
  Future<String> apply(String capability, String? value, String token) async {
    current = value;
    if (crashApply) throw StateError('interrupted');
    return 'applied';
  }

  @override
  Future<String> restore(
    String capability,
    String? original,
    String? applied,
    String token,
  ) async {
    restoreCalls.add(capability);
    if (capability == failureCapability) {
      throw StateError('restore unavailable');
    }
    if (denied) return 'denied';
    if (current != applied) return 'unchanged';
    current = original;
    return 'restored';
  }

  @override
  Future<void> releaseTransientResources() async {
    releases++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late EncryptedDatabase db;
  late Keys keys;
  late Device device;
  late PresentationCoordinator coordinator;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('wp09-');
    keys = Keys();
    db = await EncryptedDatabase.open(
      File('${dir.path}/test.db'),
      keys,
      space: Space(),
    );
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
      );
      await tx.execute(
        "INSERT INTO raffle_runs VALUES ('r','e',1,1,0,NULL,1,'hash','{}',0,1)",
      );
    });
    device = Device();
    coordinator = PresentationCoordinator(db, device);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });
  test('lease blocks another session across background until stop', () async {
    await coordinator.acquire('one', 'r', 1);
    await coordinator.apply('one', 'brightness', 'override', 'token');
    expect(device.current, 'override');
    await coordinator.background();
    expect(device.current, 'original');
    expect(device.releases, 1);
    await coordinator.recover();
    await expectLater(coordinator.acquire('two', 'r', 2), throwsStateError);
    await coordinator.resume('one');
    await coordinator.apply('one', 'brightness', 'new', 'token2');
    await coordinator.stop('one');
    expect(device.current, 'original');
    await coordinator.acquire('two', 'r', 3);
  });
  test('recovery restores uncertain apply and does not change run', () async {
    await coordinator.acquire('one', 'r', 1);
    device.crashApply = true;
    await expectLater(
      coordinator.apply('one', 'brightness', 'override', 'token'),
      throwsStateError,
    );
    await db.close();
    db = await EncryptedDatabase.open(
      File('${dir.path}/test.db'),
      keys,
      space: Space(),
    );
    final restarted = PresentationCoordinator(db, device);
    await restarted.recover();
    expect(device.current, 'original');
    final rows = await db.write(
      (tx) => tx.select(
        'SELECT draw_count,pending_draw_id FROM raffle_runs WHERE id=?',
        ['r'],
      ),
    );
    expect(rows.single['draw_count'], 0);
    expect(rows.single['pending_draw_id'], isNull);
  });
  test('denied restore remains pending and can be retried', () async {
    await coordinator.acquire('one', 'r', 1);
    await coordinator.apply('one', 'dnd', 'override', 'token');
    device.denied = true;
    await expectLater(coordinator.stop('one'), throwsStateError);
    await expectLater(coordinator.acquire('two', 'r', 2), throwsStateError);
    device.denied = false;
    await coordinator.stop('one');
    expect(device.current, 'original');
  });
  test('resume preserves settings changed while paused', () async {
    await coordinator.acquire('one', 'r', 1);
    await coordinator.apply('one', 'brightness', 'override', 'token');
    await coordinator.background();
    device.current = 'user changed';
    await coordinator.recover();
    await coordinator.resume('one');
    await expectLater(
      coordinator.apply('one', 'brightness', 'override', 'token2'),
      throwsStateError,
    );
    expect(device.current, 'user changed');
    await coordinator.stop('one');
    expect(device.current, 'user changed');
  });
  test(
    'one failed restore does not prevent restoring other capabilities',
    () async {
      await coordinator.acquire('one', 'r', 1);
      await coordinator.apply('one', 'a', 'override', 'token-a');
      await coordinator.apply('one', 'b', 'override', 'token-b');
      device.failureCapability = 'a';
      await expectLater(coordinator.stop('one'), throwsStateError);
      expect(device.restoreCalls, containsAll(['a', 'b']));
      final rows = await db.write(
        (tx) => tx.select(
          'SELECT capability,phase,result_code FROM presentation_restore WHERE session_id=? ORDER BY capability',
          ['one'],
        ),
      );
      expect(rows[0]['phase'], 'restore_pending');
      expect(rows[0]['result_code'], 'failed');
      expect(rows[1]['phase'], 'complete');
      device.failureCapability = null;
      await coordinator.stop('one');
    },
  );
  test('pause and resume preserve committed pending winner and hold the lease', () async {
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO draws VALUES ('d','r',0,1,'request',1,NULL)",
      );
      await tx.execute(
        "UPDATE raffle_runs SET draw_count=1,pending_draw_id='d' WHERE id='r'",
      );
    });
    await coordinator.acquire('one', 'r', 1);
    await coordinator.apply('one', 'brightness', 'override', 'token');
    await coordinator.pause('one');
    expect(device.current, 'original');
    await expectLater(coordinator.acquire('two', 'r', 2), throwsStateError);
    await expectLater(
      coordinator.apply('one', 'brightness', 'override', 'token2'),
      throwsStateError,
    );
    await coordinator.resume('one');
    await coordinator.apply('one', 'brightness', 'override', 'token2');
    await coordinator.stop('one');
    final rows = await db.write(
      (tx) => tx.select(
        "SELECT draw_count,pending_draw_id FROM raffle_runs WHERE id='r'",
      ),
    );
    expect(rows.single['draw_count'], 1);
    expect(rows.single['pending_draw_id'], 'd');
    expect(device.current, 'original');
  });
  test(
    'closed and archived events cannot acquire or resume a presentation',
    () async {
      await db.write(
        (tx) => tx.execute("UPDATE events SET lifecycle='Closed' WHERE id='e'"),
      );
      await expectLater(coordinator.acquire('one', 'r', 1), throwsStateError);
      await db.write(
        (tx) => tx.execute(
          "UPDATE events SET lifecycle='Open',archived=1 WHERE id='e'",
        ),
      );
      await expectLater(coordinator.acquire('one', 'r', 1), throwsStateError);
      await db.write(
        (tx) => tx.execute("UPDATE events SET archived=0 WHERE id='e'"),
      );
      await coordinator.acquire('one', 'r', 1);
      await coordinator.pause('one');
      await db.write(
        (tx) => tx.execute("UPDATE events SET lifecycle='Closed' WHERE id='e'"),
      );
      await expectLater(coordinator.resume('one'), throwsStateError);
      await db.write(
        (tx) => tx.execute(
          "UPDATE events SET lifecycle='Open',archived=1 WHERE id='e'",
        ),
      );
      await expectLater(coordinator.resume('one'), throwsStateError);
      await db.write(
        (tx) => tx.execute("UPDATE events SET archived=0 WHERE id='e'"),
      );
      await coordinator.resume('one');
      await coordinator.stop('one');
    },
  );
  test('running lease can begin only from foreground preparation', () async {
    await coordinator.acquire('one', 'r', 1);
    await coordinator.begin('one');
    final rows = await db.write(
      (tx) => tx.select('SELECT mode FROM presentation_sessions WHERE id=?', [
        'one',
      ]),
    );
    expect(rows.single['mode'], 'Running');
    await expectLater(coordinator.begin('one'), throwsStateError);
    await coordinator.pause('one');
    await expectLater(coordinator.begin('one'), throwsStateError);
    await coordinator.resume('one');
    await coordinator.begin('one');
    await coordinator.background();
    expect(coordinator.isForeground, isFalse);
    await expectLater(coordinator.begin('one'), throwsStateError);
  });
}
