import 'dart:io';

import '../data/database/storage.dart';
import '../security/admin_mutation_executor.dart';
import '../security/admin_session.dart';

/// Owns one encrypted store and exposes administrator writes through a guard.
/// Lifecycle coordination and participant-facing operations are separate work.
final class ApplicationDatabase {
  ApplicationDatabase._(this._database, AdminSession session)
    : adminMutations = AdminMutationExecutor(_database, session);

  final EncryptedDatabase _database;
  final AdminMutationExecutor adminMutations;

  static Future<ApplicationDatabase> open({
    required Directory directory,
    required DatabaseKeyStore keys,
    required AdminSession session,
    DatabaseSpaceProbe space = const PlatformDatabaseSpaceProbe(),
  }) async {
    final db = await EncryptedDatabase.open(
      File('${directory.path}${Platform.pathSeparator}ruffle.db'),
      keys,
      space: space,
    );
    return ApplicationDatabase._(db, session);
  }

  Future<void> close() => _database.close();
}
