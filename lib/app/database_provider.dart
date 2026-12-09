import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../security/android_key_store.dart';
import 'application_database.dart';
import 'providers.dart';

/// Lazily opens the Android store; unsupported platforms fail closed.
final applicationDatabaseProvider = FutureProvider<ApplicationDatabase>((
  ref,
) async {
  if (!Platform.isAndroid) {
    throw UnsupportedError('Secure database unavailable');
  }
  final session = ref.read(adminSessionProvider);
  var disposed = false;
  ApplicationDatabase? opened;
  ref.onDispose(() {
    disposed = true;
    opened?.close();
  });
  final directory = await getApplicationSupportDirectory();
  if (disposed) {
    throw StateError('Database provider disposed while opening');
  }
  final database = await ApplicationDatabase.open(
    directory: directory,
    keys: const AndroidDatabaseKeyStore(),
    session: session,
  );
  if (disposed) {
    await database.close();
    throw StateError('Database provider disposed while opening');
  }
  opened = database;
  return database;
});
