import 'dart:async';

import '../../../presentation/presentation_coordinator.dart';
import 'draw_service.dart';
import 'presentation_snapshot.dart';

/// Serializes operator commands for a single already-acquired presentation.
/// A failed draw retains its request identity until a retry resolves it.
final class PresentationCommands {
  PresentationCommands({
    required this.runId,
    required this.sessionId,
    required this.draws,
    required this.snapshots,
    required this.presentation,
    required this.newRequestId,
  });
  final String runId;
  final String sessionId;
  final DrawCommandPort draws;
  final PresentationSnapshotService snapshots;
  final PresentationCoordinator presentation;
  final String Function() newRequestId;
  bool _busy = false;
  bool _transitionRequested = false;
  Completer<void>? _active;
  bool _stopped = false;
  String? _drawRequest;
  int? _drawVersion;

  bool get busy => _busy;
  bool get hasUnresolvedDraw => _drawRequest != null;

  Future<T> _exclusive<T>(Future<T> Function() operation) async {
    if (_busy || _stopped || _transitionRequested) {
      throw StateError('Presentation is unavailable');
    }
    _busy = true;
    final active = Completer<void>();
    _active = active;
    try {
      return await operation();
    } finally {
      _busy = false;
      _active = null;
      active.complete();
    }
  }

  // A pause or stop prevents new work immediately, but waits for an accepted
  // command before changing the presentation lease.
  Future<void> _transition(Future<void> Function() operation) async {
    if (_stopped || _transitionRequested) {
      throw StateError('Presentation is unavailable');
    }
    _transitionRequested = true;
    try {
      final active = _active;
      if (active != null) await active.future;
      if (_drawRequest != null) throw StateError('Resolve the draw first');
      await operation();
    } finally {
      _transitionRequested = false;
    }
  }

  Future<PresentationSnapshot> _snapshot() async {
    final snapshot = await snapshots.read(runId);
    if (snapshot == null) throw StateError('Saved raffle is unavailable');
    return snapshot;
  }

  /// Never generate a replacement request after an uncertain transaction.
  Future<DrawResult> spin() => _exclusive(() async {
    if (_drawRequest == null) {
      final current = await _snapshot();
      if (current.pendingDrawId != null ||
          current.drawCount >= current.prizeCount) {
        throw StateError('A draw is not available');
      }
      _drawRequest = newRequestId();
      _drawVersion = current.version;
    }
    late final DrawResult result;
    try {
      result = await draws.draw(
        runId: runId,
        sessionId: sessionId,
        expectedVersion: _drawVersion!,
        requestId: _drawRequest!,
      );
    } on DrawException {
      // These are explicit application rejections from a rolled-back command.
      _drawRequest = null;
      _drawVersion = null;
      rethrow;
    }
    _drawRequest = null;
    _drawVersion = null;
    return result;
  });

  Future<void> acknowledge() => _exclusive(() async {
    if (_drawRequest != null) throw StateError('Resolve the draw first');
    final current = await _snapshot();
    final drawId = current.pendingDrawId;
    if (drawId == null) throw StateError('There is no pending result');
    await draws.acknowledge(runId: runId, sessionId: sessionId, drawId: drawId);
  });

  Future<void> pause() => _transition(() => presentation.pause(sessionId));

  Future<void> resume() => _exclusive(() async {
    if (_drawRequest != null) throw StateError('Resolve the draw first');
    await _snapshot();
    await presentation.resume(sessionId);
    await presentation.prepareFromSnapshot(sessionId);
    await presentation.begin(sessionId);
  });

  Future<void> stop() => _transition(() async {
    await presentation.stop(sessionId);
    _stopped = true;
  });
}
