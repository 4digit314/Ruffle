import 'dart:convert';

import '../../../security/admin_mutation_executor.dart';

/// Global presentation levels for new raffles.
final class PresentationDefaults {
  const PresentationDefaults({
    required this.version,
    required this.brightness,
    required this.audio,
  });
  final int version;
  final double brightness;
  final double audio;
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

  Future<PresentationDefaults> read() => _admin.execute((tx) async {
    final rows = await tx.select(
      "SELECT version,validated_json FROM settings WHERE scope='global'",
    );
    if (rows.length > 1) {
      throw const FormatException('Ambiguous global settings');
    }
    if (rows.isEmpty) {
      return const PresentationDefaults(version: 0, brightness: 75, audio: 75);
    }
    final decoded = jsonDecode(rows.single['validated_json'] as String);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid global settings');
    }
    return PresentationDefaults(
      version: rows.single['version'] as int,
      brightness: _level(decoded['brightness'] ?? 75),
      audio: _level(decoded['audio'] ?? 75),
    );
  });

  Future<void> save({
    required int expectedVersion,
    required double brightness,
    required double audio,
  }) {
    _level(brightness);
    _level(audio);
    return _admin.execute((tx) async {
      final rows = await tx.select(
        "SELECT scope_id,version,validated_json FROM settings WHERE scope='global'",
      );
      if (rows.length > 1) {
        throw const FormatException('Ambiguous global settings');
      }
      final version = rows.isEmpty ? 0 : rows.single['version'] as int;
      if (version != expectedVersion) throw StateError('Stale global settings');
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
      };
      await tx.execute(
        "INSERT INTO settings(scope,scope_id,version,validated_json) VALUES('global',?,?,?) ON CONFLICT(scope,scope_id) DO UPDATE SET version=excluded.version,validated_json=excluded.validated_json",
        [
          rows.isEmpty ? 'default' : rows.single['scope_id'],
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
