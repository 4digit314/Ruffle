import '../data/database/drift_connection.dart';
import '../data/database/storage.dart';
import 'admin_session.dart';

/// Trusted application services use this boundary for administrator mutations.
/// Authorization is checked again inside the serialized write transaction.
final class AdminMutationExecutor {
  const AdminMutationExecutor(this._database, this._session);
  final EncryptedDatabase _database;
  final AdminSession _session;

  /// Use for operations such as reopening an event that require a new
  /// device-credential confirmation even when an admin session already exists.
  Future<T> executeWithFreshAuthentication<T>(
    Future<T> Function(AuthorizedTransaction) mutation,
  ) async {
    final result = await _session.authenticate();
    if (result != CredentialResult.success) {
      throw const AdminAuthenticationRequired();
    }
    return execute(mutation);
  }

  Future<T> execute<T>(Future<T> Function(AuthorizedTransaction) mutation) {
    final grant = _session.captureGrant();
    return _database.write((transaction) async {
      _session.requireGrant(grant);
      final result = await mutation(
        AuthorizedTransaction._(transaction, _session, grant),
      );
      _session.requireGrant(grant);
      return result;
    });
  }
}

final class AuthorizedTransaction {
  AuthorizedTransaction._(this._transaction, this._session, this._grant);
  final DriftTransaction _transaction;
  final AdminSession _session;
  final int _grant;

  Future<void> execute(String sql, [List<Object?> arguments = const []]) {
    _session.requireGrant(_grant);
    return _transaction.execute(sql, arguments);
  }

  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object?> arguments = const [],
  ]) {
    _session.requireGrant(_grant);
    return _transaction.select(sql, arguments);
  }
}
