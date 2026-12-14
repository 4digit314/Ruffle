import 'dart:typed_data';

import '../../../data/database/storage.dart';
import 'raffle_integrity.dart';

/// Opens only frozen video assignments belonging to an active presentation.
/// Native adapters receive an opaque object, never a database path or key.
final class PlaybackSources {
  PlaybackSources(
    this._database, {
    required this.foreground,
    required this.epoch,
  });
  final EncryptedDatabase _database;
  final bool Function() foreground;
  final int Function() epoch;

  Future<PlaybackSource> openHome(int position) async {
    if (!foreground() || position < 0) throw StateError('Media unavailable');
    final openedEpoch = epoch();
    final rows = await _database.write(
      (tx) => tx.select(
        "SELECT a.id FROM media_assignments m JOIN media_assets a ON a.id=m.asset_id WHERE m.owner_type='global' AND m.owner_id='home' AND m.role='background' AND m.position=? AND a.state='Ready'",
        [position],
      ),
    );
    if (rows.length != 1) throw StateError('Media unavailable');
    final id = rows.single['id'] as String;
    final handle = await _database.openMediaReader(id);
    final source = PlaybackSource._(
      _database,
      handle,
      '',
      id,
      foreground,
      epoch,
      openedEpoch,
    );
    try {
      await source._requireLease();
      return source;
    } catch (_) {
      handle.close();
      rethrow;
    }
  }

  Future<PlaybackSource> openVideo({
    bool videoOnly = true,
    required String runId,
    required String sessionId,
    required String role,
    required int position,
  }) async {
    if (!foreground() || position < 0) {
      throw StateError('Presentation unavailable');
    }
    final openedEpoch = epoch();
    final rows = await _database.write((tx) async {
      if (!await raffleIntegrityValid(tx, runId)) {
        throw StateError('Raffle integrity check failed');
      }
      return tx.select(
        "SELECT a.id FROM raffle_runs r JOIN events e ON e.id=r.event_id JOIN presentation_sessions s ON s.run_id=r.id JOIN media_assignments m ON m.owner_type='event' AND m.owner_id=e.id JOIN media_assets a ON a.id=m.asset_id WHERE r.id=? AND s.id=? AND s.mode='Running' AND s.is_foreground=1 AND e.lifecycle='Open' AND e.archived=0 AND e.locked_at IS NOT NULL AND m.role=? AND m.position=? AND a.state='Ready' AND (?=0 OR (a.kind='video' AND a.mime='video/mp4'))",
        [runId, sessionId, role, position, videoOnly ? 1 : 0],
      );
    });
    if (!foreground() || rows.length != 1) {
      throw StateError('Media unavailable');
    }
    final handle = await _database.openMediaReader(rows.single['id'] as String);
    final source = PlaybackSource._(
      _database,
      handle,
      runId,
      sessionId,
      foreground,
      epoch,
      openedEpoch,
    );
    try {
      await source._requireLease();
      return source;
    } catch (_) {
      handle.close();
      rethrow;
    }
  }
}

/// Bounded, generation-checked byte source for one immutable media revision.
final class PlaybackSource {
  PlaybackSource._(
    this._database,
    this._handle,
    this._runId,
    this._sessionId,
    this._foreground,
    this._epoch,
    this._openedEpoch,
  );
  final EncryptedDatabase _database;
  final MediaReadHandle _handle;
  final String _runId;
  final String _sessionId;
  final bool Function() _foreground;
  final int Function() _epoch;
  final int _openedEpoch;
  bool _closed = false;
  int _outstanding = 0;
  int get byteLength => _handle.byteLength;
  String get mime => _handle.mime;
  int get generation => _handle.generation;

  Future<void> _requireLease() async {
    if (_closed || !_foreground() || _epoch() != _openedEpoch) {
      throw StateError('Presentation unavailable');
    }
    final rows = await _database.write(
      (tx) => _runId.isEmpty
          ? tx.select(
              "SELECT asset_id FROM media_assignments WHERE owner_type='global' AND owner_id='home' AND role='background' AND asset_id=? LIMIT 1",
              [_sessionId],
            )
          : tx.select(
              "SELECT s.id FROM presentation_sessions s JOIN raffle_runs r ON r.id=s.run_id JOIN events e ON e.id=r.event_id WHERE s.id=? AND r.id=? AND s.mode='Running' AND s.is_foreground=1 AND e.lifecycle='Open' AND e.archived=0",
              [_sessionId, _runId],
            ),
    );
    if (_closed ||
        !_foreground() ||
        _epoch() != _openedEpoch ||
        rows.length != 1) {
      throw StateError('Presentation unavailable');
    }
  }

  int invalidate() {
    if (_closed) throw StateError('Media source closed');
    return _handle.invalidate();
  }

  Future<Uint8List> read(
    int offset,
    int length, {
    required int generation,
  }) async {
    if (_closed || _outstanding >= 4) {
      throw StateError('Media source unavailable');
    }
    if (generation != _handle.generation) throw const MediaReadInvalidated();
    _outstanding++;
    try {
      await _requireLease();
      final bytes = await _handle.readRange(
        offset,
        length,
        generation: generation,
      );
      await _requireLease();
      if (_closed || generation != _handle.generation) {
        throw const MediaReadInvalidated();
      }
      return bytes;
    } finally {
      _outstanding--;
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _handle.close();
  }
}
