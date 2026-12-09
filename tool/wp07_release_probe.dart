import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/data/database/storage.dart';

class SyntheticKeys implements DatabaseKeyStore {
  const SyntheticKeys([
    this.value =
        '7777777777777777777777777777777777777777777777777777777777777777',
  ]);
  final String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String key) async =>
      throw StateError('unexpected key write');
  @override
  Future<void> syncDirectory(String path) async {}
}

void main() => runApp(const Probe());

class Probe extends StatefulWidget {
  const Probe({super.key});
  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  String status = 'WP07 RUNNING';
  @override
  void initState() {
    super.initState();
    run().then((value) {
      debugPrint(value);
      if (mounted) setState(() => status = value);
    });
  }

  Future<String> run() async {
    try {
      final root = await getApplicationSupportDirectory();
      final dir = await Directory('${root.path}/wp07-synthetic')
          .create(recursive: true);
      final file = File('${dir.path}/probe.db');
      if (await const PlatformDatabaseSpaceProbe().availableBytes(dir.path) <=
          0) {
        throw StateError('available space probe failed');
      }
      final existed = await file.exists();
      final store = await EncryptedDatabase.open(file, const SyntheticKeys());
      const marker = 'wp07-synthetic-media-sentinel-8675309';
      if (!existed) {
        await store.reserveMedia(
          id: 'a',
          kind: 'image',
          mime: 'image/png',
          bytes: marker.length,
          createdAt: 1,
        );
        await store.write((tx) async {
          await tx.execute('INSERT INTO media_chunks VALUES (?, ?, ?)', [
            'a',
            0,
            Uint8List.fromList(marker.codeUnits),
          ]);
          await tx.execute('UPDATE media_assets SET state=? WHERE id=?', [
            'Ready',
            'a',
          ]);
        });
      }
      final reader = await store.openMediaReader('a');
      if (String.fromCharCodes(
            await reader.readChunk(0, generation: reader.generation),
          ) !=
          marker) {
        throw StateError('read failed');
      }
      reader.close();
      final wal = File('${file.path}-wal');
      if (!await wal.exists()) throw StateError('no active wal');
      await store.write((tx) async {
        final temp = await tx.select('PRAGMA temp_store');
        if (temp.single.values.single != 2) throw StateError('temp_store');
        await tx.execute('CREATE TEMP TABLE temp_probe (value TEXT NOT NULL)');
        await tx.execute(
          "WITH RECURSIVE n(x) AS (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<2048) INSERT INTO temp_probe SELECT 'wp07-temp-sentinel-8675309' || hex(randomblob(1024)) FROM n",
        );
        await tx.execute('CREATE INDEX temp_probe_idx ON temp_probe(value)');
        await for (final entry in root.parent.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entry is File) {
            if (await entry.length() > 64 * 1024 * 1024) {
              throw StateError('uninspected large file');
            }
            final contents = String.fromCharCodes(await entry.readAsBytes());
            if (contents.contains(marker) ||
                contents.contains('wp07-temp-sentinel-8675309')) {
              throw StateError('plaintext sentinel');
            }
          }
        }
        for (final entry in Directory(
          '/proc/self/fd',
        ).listSync(followLinks: false)) {
          if (entry is Link) {
            try {
              if ((await entry.target()).toLowerCase().contains('etilqs')) {
                throw StateError('temp file descriptor');
              }
            } on FileSystemException catch (error) {
              if (error.osError?.errorCode != 2) rethrow;
            }
          }
        }
        await tx.execute('DROP TABLE temp_probe');
      });
      await store.close();
      final original = await file.readAsBytes();
      for (final key in <String?>[null, '1' * 64]) {
        var rejected = false;
        try {
          final invalid = await EncryptedDatabase.open(
            file,
            SyntheticKeys(key),
          );
          await invalid.close();
        } on StoreException {
          rejected = true;
        }
        final after = await file.readAsBytes();
        if (!rejected ||
            after.length != original.length ||
            !List.generate(
              after.length,
              (i) => after[i] == original[i],
            ).every((x) => x)) {
          throw StateError('invalid key altered database');
        }
      }
      final copy = await file.copy('${dir.path}/corrupt.db');
      final bytes = await copy.readAsBytes();
      bytes[100] ^= 0x80;
      await copy.writeAsBytes(bytes, flush: true);
      var corruptRejected = false;
      try {
        final invalid = await EncryptedDatabase.open(
          copy,
          const SyntheticKeys(),
        );
        await invalid.close();
      } on StoreException {
        corruptRejected = true;
      }
      final corruptAfter = await copy.readAsBytes();
      if (!corruptRejected ||
          corruptAfter.length != bytes.length ||
          !List.generate(
            bytes.length,
            (i) => bytes[i] == corruptAfter[i],
          ).every((x) => x)) {
        throw StateError('corrupt database accepted or altered');
      }
      await copy.delete();
      return existed ? 'WP07 PASS RESTART' : 'WP07 PASS FIRST';
    } catch (error) {
      return 'WP07 FAIL $error';
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(child: Text(status, textDirection: TextDirection.ltr)),
    ),
  );
}
