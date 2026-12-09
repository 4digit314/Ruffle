import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/feasibility/encrypted_store.dart';

class FixedSecret implements SecretStore {
  FixedSecret(this.value);
  final String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String secret) async =>
      throw StateError('unexpected write');
  @override
  Future<void> syncDirectory(String path) async {}
}

void main() => runApp(const ProbeApp());

class ProbeApp extends StatefulWidget {
  const ProbeApp({super.key});
  @override
  State<ProbeApp> createState() => _ProbeAppState();
}

class _ProbeAppState extends State<ProbeApp> {
  String status = 'WP02 RUNNING';
  @override
  void initState() {
    super.initState();
    runProbe().then((result) {
      if (mounted) setState(() => status = result);
    });
  }

  Future<String> runProbe() async {
    try {
      final root = await getApplicationSupportDirectory();
      final dir = await Directory('${root.path}/wp02-release-synthetic')
          .create(recursive: true);
      final file = File('${dir.path}/probe.db');
      final existed = await file.exists();
      final secrets = AndroidSecretStore();
      final store = EncryptedStore(file, secrets);
      final db = await store.open();
      if (!existed) {
        db.execute('CREATE TABLE sample (value TEXT NOT NULL)');
        db.execute(
          "INSERT INTO sample VALUES ('wp02-release-synthetic-sentinel')",
        );
      }
      if (db.select('SELECT value FROM sample').single['value'] !=
          'wp02-release-synthetic-sentinel') {
        throw StateError('Incorrect data');
      }
      final wal = File('${file.path}-wal');
      if (!existed &&
          (!await wal.exists() ||
              String.fromCharCodes(await wal.readAsBytes())
                  .contains('wp02-release-synthetic-sentinel'))) {
        throw StateError('WAL verification failed');
      }
      if (String.fromCharCodes(await file.readAsBytes())
          .contains('wp02-release-synthetic-sentinel')) {
        throw StateError('Database plaintext');
      }
      // Keep the temporary table and index alive during the disk/fd inspection.
      const tempSentinel = 'wp02-only-in-sqlite-temp-827439';
      if (db.select('PRAGMA temp_store').single.values.single != 2) {
        throw StateError('Temporary storage is not memory-only');
      }
      db.execute('CREATE TEMP TABLE temp_probe (value TEXT NOT NULL)');
      db.execute(
        "WITH RECURSIVE n(x) AS (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<2048) INSERT INTO temp_probe SELECT '$tempSentinel' || hex(randomblob(1024)) FROM n",
      );
      db.execute('CREATE INDEX temp_probe_idx ON temp_probe(value)');
      if (db.select('SELECT count(*) AS n FROM temp_probe').single['n'] !=
          2048) {
        throw StateError('Temporary workload failed');
      }
      await for (final entry in root.parent.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entry is File) {
          final length = await entry.length();
          if (length > 64 * 1024 * 1024) {
            throw StateError('Uninspected large app-private file');
          }
          if (String.fromCharCodes(await entry.readAsBytes())
              .contains(tempSentinel)) {
            throw StateError('Temporary sentinel found on disk');
          }
        }
      }
      for (final entry in Directory(
        '/proc/self/fd',
      ).listSync(followLinks: false)) {
        if (entry is Link) {
          try {
            final target = await entry.target();
            if (target.toLowerCase().contains('etilqs')) {
              throw StateError('SQLite temporary file descriptor found');
            }
          } on FileSystemException catch (error) {
            // The directory iteration itself can close its fd before readlink.
            if (error.osError?.errorCode != 2) rethrow;
          }
        }
      }
      db.execute('DROP TABLE temp_probe');
      db.close();
      final bytes = await file.readAsBytes();
      for (final secret in [null, '1' * 64]) {
        var rejected = false;
        try {
          final invalid = await EncryptedStore(
            file,
            FixedSecret(secret),
          ).open();
          invalid.close();
        } on BootstrapFailure {
          rejected = true;
        }
        final after = await file.readAsBytes();
        if (!rejected ||
            after.length != bytes.length ||
            !after.everyIndexed((i, b) => b == bytes[i])) {
          throw StateError('Invalid key not safely rejected');
        }
      }
      final copy = await file.copy('${dir.path}/corrupt.db');
      final corrupted = await copy.readAsBytes();
      corrupted[100] ^= 0x80;
      await copy.writeAsBytes(corrupted, flush: true);
      var rejected = false;
      try {
        final invalid = await EncryptedStore(
          copy,
          FixedSecret(await secrets.read()),
        ).open();
        invalid.close();
      } on BootstrapFailure {
        rejected = true;
      }
      if (!rejected) throw StateError('Damaged page accepted');
      await copy.delete();
      return existed ? 'WP02 PASS RESTART' : 'WP02 PASS FIRST';
    } catch (_) {
      return 'WP02 FAIL';
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(child: Text(status, textDirection: TextDirection.ltr)),
    ),
  );
}

extension _IndexedBytes on List<int> {
  bool everyIndexed(bool Function(int, int) predicate) {
    for (var i = 0; i < length; i++) {
      if (!predicate(i, this[i])) return false;
    }
    return true;
  }
}
