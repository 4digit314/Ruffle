import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/android_key_store.dart';

import 'm6_probe_support.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Text('Synthetic key check'))));
  try {
    final root = await getApplicationSupportDirectory();
    if (!root.path.contains('/com.example.ruffle.m6release/')) {
      throw StateError('Isolated M6 release package required');
    }
    const control = MethodChannel('ruffle/m6_test');
    await control.invokeMethod<void>('prepareLimitedKey');
    final file = File('${root.path}/ruffle.db');
    final db = await EncryptedDatabase.open(
      file,
      const AndroidDatabaseKeyStore(),
    );
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO events VALUES ('key','Synthetic key','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
      ),
    );
    await db.close();
    final reason = await control.invokeMethod<String>('verifyInvalidation');
    if (reason != 'KeyPermanentlyInvalidatedException') {
      throw StateError(
        'Keystore did not permanently invalidate the retained key',
      );
    }
    final envelope = File('${root.parent.path}/files/database-key-envelope-v1');
    final before = sha256.convert(await file.readAsBytes()).toString();
    final keyBefore = sha256.convert(await envelope.readAsBytes()).toString();
    for (var attempt = 0; attempt < 2; attempt++) {
      var rejected = false;
      try {
        final unexpected = await EncryptedDatabase.open(
          file,
          const AndroidDatabaseKeyStore(),
        );
        await unexpected.close();
      } on StoreException catch (error) {
        rejected = error.failure == StoreFailure.keyUnavailable;
      } on PlatformException catch (error) {
        rejected = error.code == 'KEY_UNAVAILABLE';
      }
      if (!rejected ||
          sha256.convert(await file.readAsBytes()).toString() != before ||
          sha256.convert(await envelope.readAsBytes()).toString() !=
              keyBefore) {
        throw StateError(
          'Invalidated key replaced or changed protected storage',
        );
      }
    }
    runApp(const ProviderScope(child: RuffleApp()));
    await waitUntil(
      () => hasText('Secure storage unavailable'),
      'production bootstrap key failure',
    );
    require(
      hasText(
        'The secure key could not be accessed. Your existing data has not been replaced.',
      ),
      'Explicit fail-closed key message',
    );
    await activate('Retry');
    await waitUntil(
      () => hasText('Secure storage unavailable'),
      'Retry remains fail closed',
    );
    require(
      !hasText('Spin') && !hasText('Reset'),
      'No empty replacement route or reset',
    );
    require(
      sha256.convert(await file.readAsBytes()).toString() == before &&
          sha256.convert(await envelope.readAsBytes()).toString() == keyBefore,
      'Bootstrap Retry preserves existing bytes',
    );
    debugPrint(
      'M6_INVALIDATION_PASS native_exception=$reason retries=2 bootstrap_retry=true database_unchanged=true envelope_unchanged=true',
    );
  } catch (error, stack) {
    debugPrint('M6_INVALIDATION_FAILED $error');
    debugPrintStack(stackTrace: stack);
  }
}
