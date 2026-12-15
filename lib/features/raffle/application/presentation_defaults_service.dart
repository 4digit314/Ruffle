import 'dart:convert';

import '../../../security/admin_mutation_executor.dart';
import 'presentation_options.dart';

/// Global presentation levels for new raffles.
final class PresentationDefaults {
  const PresentationDefaults({
    required this.version,
    required this.brightness,
    required this.audio,
    this.options = const PresentationOptions(),
    this.editable = true,
  });
  final int version;
  final double brightness;
  final double audio;
  final PresentationOptions options;
  final bool editable;
}

final class PresentationDefaultsService {
  const PresentationDefaultsService(this._admin, {required this.now});
  final AdminMutationExecutor _admin;
  final DateTime Function() now;

  static double _level(Object? value) {
    if (value is! num || !value.isFinite || value < 0 || value > 100) {
      throw const FormatException('Invalid presentation level');
    }
    return value.toDouble();
  }

  Future<PresentationDefaults> read({String? eventId}) => _admin.execute((
    tx,
  ) async {
    final rows = await tx.select(
      "SELECT version,validated_json FROM settings WHERE scope='global'",
    );
    if (rows.length > 1) {
      throw const FormatException('Ambiguous global settings');
    }
    if (rows.isEmpty && eventId == null) {
      return const PresentationDefaults(version: 0, brightness: 75, audio: 75);
    }
    final decoded = rows.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(rows.single['validated_json'] as String);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid global settings');
    }
    var version = rows.isEmpty ? 0 : rows.single['version'] as int;
    var editable = true;
    if (eventId != null) {
      final events = await tx.select(
        'SELECT locked_at,lifecycle,archived FROM events WHERE id=?',
        [eventId],
      );
      if (events.length != 1) throw StateError('Event unavailable');
      editable =
          events.single['locked_at'] == null &&
          events.single['lifecycle'] == 'Open' &&
          events.single['archived'] == 0;
      final overrides = await tx.select(
        "SELECT version,validated_json FROM settings WHERE scope='event' AND scope_id=?",
        [eventId],
      );
      version = overrides.isEmpty ? 0 : overrides.single['version'] as int;
      if (overrides.isNotEmpty) {
        decoded.addAll(
          jsonDecode(overrides.single['validated_json'] as String)
              as Map<String, dynamic>,
        );
      }
      if (!editable) {
        final runs = await tx.select(
          'SELECT snapshot_json FROM raffle_runs WHERE event_id=?',
          [eventId],
        );
        if (runs.isNotEmpty) {
          decoded.clear();
          decoded.addAll(
            (jsonDecode(runs.single['snapshot_json'] as String)
                    as Map<String, dynamic>)['settings']
                as Map<String, dynamic>,
          );
        }
      }
    }
    return PresentationDefaults(
      version: version,
      editable: editable,
      brightness: _level(decoded['brightness'] ?? 75),
      audio: _level(decoded['audio'] ?? 75),
      options: PresentationOptions.fromJson(decoded),
    );
  });

  Future<void> save({
    required int expectedVersion,
    required double brightness,
    required double audio,
    PresentationOptions? options,
    String? eventId,
  }) {
    _level(brightness);
    _level(audio);
    if (options != null) PresentationOptions.fromJson(options.toJson());
    return _admin.execute((tx) async {
      final rows = await tx.select(
        "SELECT scope_id,version,validated_json FROM settings WHERE scope=? AND (? IS NULL OR scope_id=?)",
        [eventId == null ? 'global' : 'event', eventId, eventId],
      );
      if (rows.length > 1) {
        throw const FormatException('Ambiguous global settings');
      }
      final version = rows.isEmpty ? 0 : rows.single['version'] as int;
      if (version != expectedVersion) throw StateError('Stale global settings');
      if (eventId != null) {
        final rows = await tx.select(
          "SELECT id FROM events WHERE id=? AND locked_at IS NULL AND lifecycle='Open' AND archived=0",
          [eventId],
        );
        if (rows.length != 1) throw StateError('Event settings are locked');
      }
      final decoded = rows.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(rows.single['validated_json'] as String);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid global settings');
      }
      final values = <String, dynamic>{
        ...decoded,
        'brightness': brightness,
        'audio': audio,
        ...?options?.toJson(),
      };
      await tx.execute(
        "INSERT INTO settings(scope,scope_id,version,validated_json) VALUES(?,?,?,?) ON CONFLICT(scope,scope_id) DO UPDATE SET version=excluded.version,validated_json=excluded.validated_json",
        [
          eventId == null ? 'global' : 'event',
          eventId ?? (rows.isEmpty ? 'default' : rows.single['scope_id']),
          version + 1,
          jsonEncode(values),
        ],
      );
      await tx.execute(
        "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES(NULL,'presentation_defaults_update','admin',?,'{}')",
        [now().toUtc().millisecondsSinceEpoch],
      );
    });
  }
}
