import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/android_key_store.dart';

void main() => runApp(const Probe());

class Probe extends StatefulWidget {
  const Probe({super.key});
  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  String status = 'WP08 VAULT FAILURE RUNNING';
  @override
  void initState() {
    super.initState();
    run().then((result) {
      debugPrint(result);
      if (mounted) setState(() => status = result);
    });
  }

  Future<String> run() async {
    try {
      const keys = AndroidDatabaseKeyStore();
      const control = MethodChannel('ruffle/wp08_vault_test');
      if (await control.invokeMethod<String>('packageName') !=
          'com.example.ruffle.wp08invalid') {
        return 'WP08 VAULT FAILURE WRONG PACKAGE';
      }
      final root = await getApplicationSupportDirectory();
      final dir = await Directory('${root.path}/wp08-invalidation-synthetic')
          .create(recursive: true);
      final file = File('${dir.path}/test.db');
      if (await file.exists() || await keys.read() != null) {
        return 'WP08 VAULT FAILURE EXISTING FIXTURE';
      }
      await control.invokeMethod<bool>('prepareLimitedKey');
      final store = await EncryptedDatabase.open(file, keys);
      await store.write(
        (tx) => tx.execute(
          "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('wp08-invalidation-synthetic','admin',1,'{}')",
        ),
      );
      await store.close();
      final before = await file.readAsBytes();
      final kind = await control.invokeMethod<String>('verifyInvalidation');
      if (kind != 'KeyPermanentlyInvalidatedException') {
        return 'WP08 VAULT FAILURE WRONG KEY FAILURE';
      }
      try {
        final unexpected = await EncryptedDatabase.open(file, keys);
        await unexpected.close();
        return 'WP08 VAULT FAILURE OPENED';
      } on StoreException catch (error) {
        if (error.failure != StoreFailure.keyUnavailable) {
          return 'WP08 VAULT FAILURE WRONG ERROR';
        }
      }
      if (!listEquals(before, await file.readAsBytes())) {
        return 'WP08 VAULT FAILURE CHANGED';
      }
      return 'WP08 PERMANENT INVALIDATION PASS';
    } catch (_) {
      return 'WP08 VAULT FAILURE ERROR';
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(body: Center(child: Text(status))),
  );
}
