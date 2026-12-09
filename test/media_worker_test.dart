import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/feasibility/encrypted_store.dart';
import 'package:ruffle/feasibility/media_importer.dart';
import 'package:ruffle/feasibility/media_reader.dart';

class FixtureSecrets implements SecretStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String secret) async => value = secret;
  @override
  Future<void> syncDirectory(String path) async {}
}

void main() {
  test('separate encrypted writer and read-only worker round trip', () async {
    final dir = await Directory.systemTemp.createTemp('wp03-worker-');
    try {
      final file = File('${dir.path}/fixture.db');
      final secret = FixtureSecrets();
      final db = await EncryptedStore(file, secret).open();
      db.close();
      await expectLater(
        MediaReader.start(file, secret.value!, null),
        throwsStateError,
      );
      final bytes = List.generate(270000, (i) => i % 251);
      final count = await importMediaInWorker(
        file,
        secret.value!,
        'one',
        Stream.fromIterable([bytes.sublist(0, 200000), bytes.sublist(200000)]),
      );
      expect(count, bytes.length);
      await expectLater(
        importMediaInWorker(
          file,
          secret.value!,
          'cancelled',
          Stream.value([4, 5]),
          cancelled: () => true,
        ),
        throwsStateError,
      );
      final verify = EncryptedStore.openMediaReader(file, secret.value!);
      try {
        expect(verify.select('SELECT id FROM wp03_assets').single['id'], 'one');
      } finally {
        verify.close();
      }
      final reader = await MediaReader.start(file, secret.value!, 'one');
      try {
        expect(await reader.read(262140, 32), bytes.sublist(262140, 262172));
        expect(await reader.read(bytes.length, 8), isEmpty);
      } finally {
        await reader.close();
      }
      final latest = await MediaReader.start(file, secret.value!, null);
      try {
        expect(latest.asset, 'one');
        expect(latest.length, bytes.length);
        expect(await latest.read(0, 16), bytes.sublist(0, 16));
      } finally {
        await latest.close();
      }
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
