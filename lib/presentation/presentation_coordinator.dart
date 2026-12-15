import 'dart:convert';

import '../data/database/storage.dart';
import '../features/raffle/application/presentation_options.dart';

/// Device capabilities are deliberately mediated by a platform adapter.
/// Restore must only undo an override still owned by [token].
abstract interface class PresentationPlatform {
  Future<String?> capture(String capability);
  Future<String> apply(String capability, String? value, String token);
  Future<String> restore(
    String capability,
    String? original,
    String? applied,
    String token,
  );
  Future<void> releaseTransientResources();
}

/// Persists the intent before touching the device. All methods on one instance
/// are serialized; the database additionally enforces one foreground lease.
final class PresentationCoordinator {
  PresentationCoordinator(this._database, this._platform);
  final EncryptedDatabase _database;
  final PresentationPlatform _platform;
  Future<void> _tail = Future.value();
  bool _foreground = true;
  int _mediaEpoch = 0;
  int get mediaEpoch => _mediaEpoch;

  /// Synchronous guard for commands submitted while the app is backgrounding.
  bool get isForeground => _foreground;

  /// Apply only window-scoped, owned controls from the immutable run snapshot.
  Future<void> prepareFromSnapshot(String sessionId) async {
    final rows = await _database.write(
      (tx) => tx.select(
        'SELECT r.snapshot_json FROM raffle_runs r JOIN presentation_sessions s ON s.run_id=r.id WHERE s.id=?',
        [sessionId],
      ),
    );
    if (rows.length != 1) throw StateError('Presentation unavailable');
    final settings =
        (jsonDecode(rows.single['snapshot_json'] as String)
                as Map<String, dynamic>)['settings']
            as Map<String, dynamic>;
    final options = PresentationOptions.fromJson(settings);
    final levels = (settings['brightness'] as num? ?? 75).toDouble() / 100;
    final changes = <String, String>{
      'brightness': levels.toString(),
      'keepAwake': 'true',
      if (options.landscape) 'orientation': '0',
    };
    final current = await _platform.capture('immersive');
    if (current != null) {
      changes['immersive'] = (int.parse(current) | 0x1706).toString();
    }
    for (final entry in changes.entries) {
      final prior = await _database.write(
        (tx) => tx.select(
          "SELECT phase,applied_value FROM presentation_restore WHERE session_id=? AND capability=?",
          [sessionId, entry.key],
        ),
      );
      if (prior.isNotEmpty &&
          prior.single['phase'] == 'applied' &&
          prior.single['applied_value'] == entry.value) {
        continue;
      }
      await apply(sessionId, entry.key, entry.value, '$sessionId:${entry.key}');
    }
  }

  Future<void> interruptActive() async {
    final rows = await _database.write(
      (tx) => tx.select(
        "SELECT id FROM presentation_sessions WHERE mode='Running' AND is_foreground=1",
      ),
    );
    for (final row in rows) {
      await pause(row['id'] as String);
    }
  }

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace trace) {},
    );
    return result;
  }

  /// Check for a competing lease before the irreversible first-Play lock.
  Future<void> ensureAvailableForRun(String? runId) => _serial(() async {
    if (!_foreground) throw StateError('Application is not foreground');
    final active = await _database.write(
      (tx) => tx.select(
        "SELECT run_id FROM presentation_sessions WHERE mode != 'Stopped' OR recovery_required=1",
      ),
    );
    if (!_foreground || active.any((row) => row['run_id'] != runId)) {
      throw StateError('Another presentation needs to stop first');
    }
  });

  /// A run must already exist; its durable draw data is never modified here.
  Future<void> acquire(String sessionId, String runId, int now) =>
      _serial(() async {
        if (!_foreground) throw StateError('Application is not foreground');
        await _database.write((tx) async {
          final existing = await tx.select(
            "SELECT id FROM presentation_sessions WHERE mode != 'Stopped' OR recovery_required = 1",
          );
          if (existing.isNotEmpty) {
            throw StateError('Presentation lease already held');
          }
          final eligible = await tx.select(
            "SELECT r.id FROM raffle_runs r JOIN events e ON e.id=r.event_id WHERE r.id=? AND e.lifecycle='Open' AND e.archived=0",
            [runId],
          );
          if (eligible.isEmpty) {
            throw StateError('Run is not available for presentation');
          }
          await tx.execute(
            'INSERT INTO presentation_sessions(id,run_id,mode,is_foreground,recovery_required,updated_at) VALUES(?,?,?,1,0,?)',
            [sessionId, runId, 'Preparing', now],
          );
        });
      });

  /// Enter Running only after the caller has completed preparation.
  Future<void> begin(String sessionId) => _serial(() async {
    if (!_foreground) throw StateError('Application is not foreground');
    await _database.write((tx) async {
      final rows = await tx.select(
        "SELECT s.id FROM presentation_sessions s JOIN raffle_runs r ON r.id=s.run_id JOIN events e ON e.id=r.event_id WHERE s.id=? AND s.mode='Preparing' AND s.is_foreground=1 AND e.lifecycle='Open' AND e.archived=0",
        [sessionId],
      );
      if (!_foreground || rows.isEmpty) {
        throw StateError('Presentation is not ready');
      }
      await tx.execute(
        "UPDATE presentation_sessions SET mode='Running' WHERE id=?",
        [sessionId],
      );
    });
  });

  /// Only captured original values are retained across pause/resume.
  Future<void> apply(
    String sessionId,
    String capability,
    String? value,
    String token,
  ) => _serial(() async {
    if (!_foreground) throw StateError('Application is not foreground');
    final rows = await _database.write((tx) async {
      final session = await tx.select(
        'SELECT id FROM presentation_sessions WHERE id=? AND is_foreground=1',
        [sessionId],
      );
      if (session.isEmpty) throw StateError('Presentation lease is not held');
      return tx.select(
        'SELECT original_value, phase, ownership_token FROM presentation_restore WHERE session_id=? AND capability=?',
        [sessionId, capability],
      );
    });
    if (rows.isNotEmpty && rows.single['phase'] != 'complete') {
      throw StateError('Previous change requires restoration');
    }
    final current = await _platform.capture(capability);
    final original = rows.isEmpty
        ? current
        : rows.single['original_value'] as String?;
    if (rows.isNotEmpty && current != original) {
      throw StateError('Device setting changed while presentation was paused');
    }
    if (!_foreground) throw StateError('Application is not foreground');
    await _database.write((tx) async {
      await tx.execute(
        'INSERT INTO presentation_restore(session_id,capability,original_value,applied_value,phase,ownership_token,result_code) VALUES(?,?,?,?,?,?,NULL) ON CONFLICT(session_id,capability) DO UPDATE SET applied_value=excluded.applied_value, phase=excluded.phase, ownership_token=excluded.ownership_token, result_code=NULL',
        [sessionId, capability, original, value, 'intent', token],
      );
      await tx.execute(
        'UPDATE presentation_sessions SET recovery_required=1 WHERE id=?',
        [sessionId],
      );
    });
    if (!_foreground) return;
    final result = await _platform.apply(capability, value, token);
    await _database.write(
      (tx) => tx.execute(
        'UPDATE presentation_restore SET phase=?, result_code=? WHERE session_id=? AND capability=?',
        ['applied', result, sessionId, capability],
      ),
    );
  });

  /// Restore checks ownership even when the apply result was never persisted.
  Future<void> restore(String sessionId) => _serial(() => _restore(sessionId));
  Future<void> _restore(String sessionId) async {
    final rows = await _database.write(
      (tx) => tx.select(
        'SELECT capability,original_value,applied_value,ownership_token FROM presentation_restore WHERE session_id=? AND phase != ?',
        [sessionId, 'complete'],
      ),
    );
    for (final row in rows) {
      final capability = row['capability'] as String;
      await _database.write(
        (tx) => tx.execute(
          'UPDATE presentation_restore SET phase=? WHERE session_id=? AND capability=?',
          ['restore_pending', sessionId, capability],
        ),
      );
      String result;
      try {
        result = await _platform.restore(
          capability,
          row['original_value'] as String?,
          row['applied_value'] as String?,
          row['ownership_token'] as String,
        );
      } catch (_) {
        // Keep this capability pending, but still attempt the others.
        result = 'failed';
      }
      // Adapters return restored or unchanged only after safe inspection. Other
      // outcomes remain pending so denied access can be retried later.
      if (result == 'restored' || result == 'unchanged') {
        await _database.write(
          (tx) => tx.execute(
            'UPDATE presentation_restore SET phase=?,result_code=? WHERE session_id=? AND capability=?',
            ['complete', result, sessionId, capability],
          ),
        );
      } else {
        await _database.write(
          (tx) => tx.execute(
            'UPDATE presentation_restore SET result_code=? WHERE session_id=? AND capability=?',
            [result, sessionId, capability],
          ),
        );
      }
    }
    await _database.write((tx) async {
      final pending = await tx.select(
        'SELECT capability FROM presentation_restore WHERE session_id=? AND phase != ? LIMIT 1',
        [sessionId, 'complete'],
      );
      await tx.execute(
        'UPDATE presentation_sessions SET recovery_required=? WHERE id=?',
        [pending.isEmpty ? 0 : 1, sessionId],
      );
    });
  }

  /// Stop immediately rejects new work and releases resources before restoring.
  Future<void> background() {
    _mediaEpoch++;
    _foreground = false;
    return _serial(() async {
      await _platform.releaseTransientResources();
      final sessions = await _database.write(
        (tx) => tx.select(
          'SELECT id FROM presentation_sessions WHERE is_foreground=1 OR recovery_required=1',
        ),
      );
      for (final row in sessions) {
        await _restore(row['id'] as String);
      }
      await _database.write(
        (tx) => tx.execute(
          "UPDATE presentation_sessions SET is_foreground=0, mode='Recovery' WHERE is_foreground=1",
        ),
      );
    });
  }

  /// Pause retains the lease and restores owned changes before explicit resume.
  Future<void> pause(String sessionId) {
    _mediaEpoch++;
    return _serial(() async {
      if (!_foreground) throw StateError('Application is not foreground');
      await _database.write((tx) async {
        final rows = await tx.select(
          'SELECT id FROM presentation_sessions WHERE id=? AND is_foreground=1',
          [sessionId],
        );
        if (rows.isEmpty) throw StateError('Presentation lease is not held');
        await tx.execute(
          "UPDATE presentation_sessions SET is_foreground=0, mode='Paused' WHERE id=?",
          [sessionId],
        );
      });
      await _platform.releaseTransientResources();
      await _restore(sessionId);
    });
  }

  /// Resume is explicit and retains the same session and original baselines.
  Future<void> resume(String sessionId) => _serial(() async {
    if (!_foreground) throw StateError('Application is not foreground');
    await _database.write((tx) async {
      final rows = await tx.select(
        "SELECT s.id FROM presentation_sessions s JOIN raffle_runs r ON r.id=s.run_id JOIN events e ON e.id=r.event_id WHERE s.id=? AND s.mode IN ('Recovery','Paused') AND s.recovery_required=0 AND e.lifecycle='Open' AND e.archived=0",
        [sessionId],
      );
      if (rows.isEmpty) throw StateError('Session is not ready to resume');
      await tx.execute(
        "UPDATE presentation_sessions SET is_foreground=1, mode='Preparing' WHERE id=?",
        [sessionId],
      );
    });
  });

  /// Do not release the lease until all owned changes are safely restored.
  Future<void> stop(String sessionId) {
    _mediaEpoch++;
    return _serial(() async {
      await _platform.releaseTransientResources();
      await _restore(sessionId);
      await _database.write((tx) async {
        final rows = await tx.select(
          'SELECT recovery_required FROM presentation_sessions WHERE id=?',
          [sessionId],
        );
        if (rows.isEmpty || rows.single['recovery_required'] != 0) {
          throw StateError('Restoration remains pending');
        }
        await tx.execute(
          "UPDATE presentation_sessions SET is_foreground=0, mode='Stopped' WHERE id=?",
          [sessionId],
        );
      });
    });
  }

  /// Startup/foreground never resumes presentation automatically.
  Future<void> recover() {
    _foreground = true;
    return _serial(() async {
      await _platform.releaseTransientResources();
      final sessions = await _database.write((tx) async {
        final rows = await tx.select(
          'SELECT id FROM presentation_sessions WHERE is_foreground=1 OR recovery_required=1',
        );
        await tx.execute(
          "UPDATE presentation_sessions SET is_foreground=0, mode='Recovery' WHERE is_foreground=1",
        );
        return rows;
      });
      for (final row in sessions) {
        await _restore(row['id'] as String);
      }
    });
  }
}
