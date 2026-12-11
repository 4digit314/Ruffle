import 'dart:convert';

import '../../../security/admin_mutation_executor.dart';

/// The version captured with a selected event, used to reject stale batches.
final class SelectedEvent {
  const SelectedEvent(this.id, this.version);
  final String id;
  final int version;
}

enum LifecycleAction { close, reopen, archive, unarchive }

enum LifecycleFailure {
  emptySelection,
  duplicateSelection,
  missing,
  stale,
  invalidState,
  activePresentation,
}

final class LifecycleException implements Exception {
  const LifecycleException(this.failure);
  final LifecycleFailure failure;
}

/// Applies lifecycle changes atomically after checking the whole selection.
final class EventLifecycleService {
  const EventLifecycleService(this._admin, {required this.now});
  final AdminMutationExecutor _admin;
  final DateTime Function() now;

  Future<void> apply(LifecycleAction action, List<SelectedEvent> selection) {
    if (selection.isEmpty) {
      throw const LifecycleException(LifecycleFailure.emptySelection);
    }
    if (selection.map((e) => e.id).toSet().length != selection.length) {
      throw const LifecycleException(LifecycleFailure.duplicateSelection);
    }
    // Copy before awaiting authentication, so callers cannot mutate the request.
    final items = List<SelectedEvent>.unmodifiable(selection);
    return _admin.executeWithFreshAuthentication((tx) async {
      for (final item in items) {
        final rows = await tx.select(
          'SELECT version,lifecycle,archived FROM events WHERE id=?',
          [item.id],
        );
        if (rows.isEmpty) {
          throw const LifecycleException(LifecycleFailure.missing);
        }
        final event = rows.single;
        if (event['version'] != item.version) {
          throw const LifecycleException(LifecycleFailure.stale);
        }
        final valid = switch (action) {
          LifecycleAction.close => event['lifecycle'] == 'Open',
          LifecycleAction.reopen => event['lifecycle'] == 'Closed',
          LifecycleAction.archive => event['archived'] == 0,
          LifecycleAction.unarchive => event['archived'] == 1,
        };
        if (!valid) {
          throw const LifecycleException(LifecycleFailure.invalidState);
        }
        if (action == LifecycleAction.close ||
            action == LifecycleAction.archive) {
          final active = await tx.select(
            "SELECT s.id FROM presentation_sessions s JOIN raffle_runs r ON r.id=s.run_id WHERE r.event_id=? AND (s.mode != 'Stopped' OR s.recovery_required=1) LIMIT 1",
            [item.id],
          );
          if (active.isNotEmpty) {
            throw const LifecycleException(LifecycleFailure.activePresentation);
          }
        }
      }
      final timestamp = now().toUtc().millisecondsSinceEpoch;
      for (final item in items) {
        switch (action) {
          case LifecycleAction.close:
            await tx.execute(
              "UPDATE events SET lifecycle='Closed',version=version+1,updated_at=? WHERE id=?",
              [timestamp, item.id],
            );
          case LifecycleAction.reopen:
            await tx.execute(
              "UPDATE events SET lifecycle='Open',version=version+1,updated_at=? WHERE id=?",
              [timestamp, item.id],
            );
          case LifecycleAction.archive:
            await tx.execute(
              'UPDATE events SET archived=1,version=version+1,updated_at=? WHERE id=?',
              [timestamp, item.id],
            );
          case LifecycleAction.unarchive:
            await tx.execute(
              'UPDATE events SET archived=0,version=version+1,updated_at=? WHERE id=?',
              [timestamp, item.id],
            );
        }
        await tx.execute(
          "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES (?,?,'admin',?,?)",
          [
            item.id,
            'event_${action.name}',
            timestamp,
            jsonEncode({'previousVersion': item.version}),
          ],
        );
      }
    });
  }
}
