import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/security/android_key_store.dart';
import 'package:ruffle/security/platform_credential.dart';

void main() => runApp(const Probe());

class Probe extends StatefulWidget {
  const Probe({super.key});
  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  String status = 'WP08 RUNNING';
  final session = AdminSession(const PlatformDeviceCredential());
  @override
  void initState() {
    super.initState();
    run().then((value) {
      debugPrint(value);
      if (mounted) {
        setState(() => status = value);
      }
    });
  }

  Future<String> run() async {
    try {
      final root = await getApplicationSupportDirectory();
      final dir = await Directory('${root.path}/wp08-synthetic')
          .create(recursive: true);
      final file = File('${dir.path}/test.db');
      final exists = await file.exists();
      var store = await EncryptedDatabase.open(
        file,
        const AndroidDatabaseKeyStore(),
      );
      if (!exists) {
        await store.write(
          (tx) => tx.execute(
            "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('wp08-synthetic','admin',1,'{}')",
          ),
        );
      }
      final result = await store.write(
        (tx) => tx.select('SELECT action FROM audit_entries'),
      );
      if (result.single['action'] != 'wp08-synthetic') {
        throw StateError('unexpected data');
      }
      await store.close();
      store = await EncryptedDatabase.open(
        file,
        const AndroidDatabaseKeyStore(),
      );
      await store.close();
      return exists ? 'WP08 VAULT PASS RESTART' : 'WP08 VAULT PASS FIRST';
    } catch (_) {
      return 'WP08 VAULT FAIL';
    }
  }

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(status),
            FilledButton(
              onPressed: () async {
                final result = await session.authenticate();
                final message = 'WP08 CREDENTIAL ${result.name.toUpperCase()}';
                debugPrint(message);
                if (mounted) {
                  setState(() => status = message);
                }
              },
              child: const Text('Test device credential'),
            ),
          ],
        ),
      ),
    ),
  );
}
