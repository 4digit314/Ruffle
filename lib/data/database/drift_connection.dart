import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'schema.dart';

/// Drift owns the already-keyed connection. The versioned SQL schema is
/// installed and validated before the executor is created.
final class RuffleDriftDatabase extends GeneratedDatabase {
  RuffleDriftDatabase(sqlite.Database connection)
    : super(NativeDatabase.opened(configureConnection(connection)));

  // SQLite's built-in lower() handles ASCII only. Keep the comparison in the
  // database so filtered, paged event searches also handle Unicode lowercase.
  static sqlite.Database configureConnection(sqlite.Database connection) {
    connection.createFunction(
      functionName: 'ruffle_contains_lowercase',
      argumentCount: const sqlite.AllowedArgumentCount(2),
      deterministic: true,
      function: (arguments) =>
          (arguments[0] as String).toLowerCase().contains(
            arguments[1] as String,
          )
          ? 1
          : 0,
    );
    return connection;
  }

  /// Runs SQL through a single isolated executor while retaining transaction
  /// sequencing at the owning database instance.
  RuffleDriftDatabase.worker(super.executor);

  @override
  int get schemaVersion => databaseSchemaVersion;

  @override
  Iterable<TableInfo> get allTables => const [];

  Future<T> atomic<T>(Future<T> Function(DriftTransaction) action) =>
      transaction(() async {
        final context = DriftTransaction._(this);
        try {
          return await action(context);
        } finally {
          context._active = false;
        }
      });
}

/// A transaction-scoped SQL interface; it becomes invalid on completion.
final class DriftTransaction {
  DriftTransaction._(this._database);
  final RuffleDriftDatabase _database;
  bool _active = true;

  void _check() {
    if (!_active) throw StateError('Transaction has ended');
  }

  Future<void> execute(String sql, [List<Object?> arguments = const []]) {
    _check();
    return _database.customStatement(sql, arguments);
  }

  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object?> arguments = const [],
  ]) async {
    _check();
    final rows = await _database
        .customSelect(sql, variables: arguments.map(_variable).toList())
        .get();
    return rows.map((row) => row.data).toList();
  }
}

Variable _variable(Object? value) => switch (value) {
  null => const Variable<String>(null),
  String v => Variable.withString(v),
  int v => Variable.withInt(v),
  double v => Variable.withReal(v),
  bool v => Variable.withBool(v),
  Uint8List v => Variable.withBlob(v),
  _ => throw ArgumentError('Unsupported SQL argument'),
};
