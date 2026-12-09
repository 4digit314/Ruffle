import '../data/database/drift_connection.dart';
import '../data/database/storage.dart';
import 'admin_session.dart';

/// Trusted application services use this boundary for administrator mutations.
/// Authorization is checked again inside the serialized write transaction.
final class AdminMutationExecutor {
  const AdminMutationExecutor(this._database, this._session);
  final EncryptedDatabase _database;
  final AdminSession _session;

  Future<T> execute<T>(Future<T> Function(AuthorizedTransaction) mutation) {
    requireAdmin(_session);
    return _database.write((transaction) async {
      requireAdmin(_session);
      _session.recordAdminActivity();
      requireAdmin(_session);
      final result = await mutation(
        AuthorizedTransaction._(transaction, _session),
      );
      requireAdmin(_session);
      return result;
    });
  }
}

final class AuthorizedTransaction {
  AuthorizedTransaction._(this._transaction, this._session);
  final DriftTransaction _transaction;
  final AdminSession _session;

  Future<void> execute(String sql, [List<Object?> arguments = const []]) {
    requireAdmin(_session);
    _session.recordAdminActivity();
    requireAdmin(_session);
    return _transaction.execute(sql, arguments);
  }

  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object?> arguments = const [],
  ]) {
    requireAdmin(_session);
    return _transaction.select(sql, arguments);
  }
}
