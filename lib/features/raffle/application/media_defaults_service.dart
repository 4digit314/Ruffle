import 'dart:convert';

import '../../../security/admin_mutation_executor.dart';

/// One source in a role-specific default playlist.
final class DefaultEventMedia {
  const DefaultEventMedia({
    required this.role,
    required this.position,
    this.assetId,
    this.bundledKey,
    this.dwellMs,
  });
  final String role;
  final int position;
  final String? assetId;
  final String? bundledKey;
  final int? dwellMs;
}

/// Administrator-only atomic replacement of defaults for future events.
final class MediaDefaultsService {
  const MediaDefaultsService(this._admin, {required this.now});
  final AdminMutationExecutor _admin;
  final DateTime Function() now;

  Future<({int version, List<DefaultEventMedia> entries})>
  readEventDefaults() => _admin.execute((tx) async {
    final versions = await tx.select(
      "SELECT version FROM settings WHERE scope='media-defaults' AND scope_id='event-default'",
    );
    final rows = await tx.select(
      "SELECT role,position,asset_id,bundled_asset_key,dwell_ms FROM media_assignments WHERE owner_type='global' AND owner_id='event-default' ORDER BY role,position",
    );
    return (
      version: versions.isEmpty ? 0 : versions.single['version'] as int,
      entries: List<DefaultEventMedia>.unmodifiable([
        for (final row in rows)
          DefaultEventMedia(
            role: row['role'] as String,
            position: row['position'] as int,
            assetId: row['asset_id'] as String?,
            bundledKey: row['bundled_asset_key'] as String?,
            dwellMs: row['dwell_ms'] as int?,
          ),
      ]),
    );
  });

  Future<void> replaceEventDefaults(
    List<DefaultEventMedia> input, {
    required int expectedVersion,
  }) {
    final entries = List<DefaultEventMedia>.unmodifiable(input);
    return _admin.execute((tx) async {
      final versions = await tx.select(
        "SELECT version FROM settings WHERE scope='media-defaults' AND scope_id='event-default'",
      );
      final version = versions.isEmpty ? 0 : versions.single['version'] as int;
      if (version != expectedVersion) throw StateError('Stale media defaults');
      if (entries.length > 1000) {
        throw const FormatException('Too many media entries');
      }
      final next = <String, int>{};
      for (final item in entries) {
        if (item.role.isEmpty ||
            item.role.length > 64 ||
            item.role.trim() != item.role ||
            item.position != (next[item.role] ?? 0) ||
            (item.assetId == null) == (item.bundledKey == null) ||
            (item.assetId != null && item.assetId!.trim().isEmpty) ||
            (item.bundledKey != null && item.bundledKey!.trim().isEmpty) ||
            (item.dwellMs != null &&
                (item.dwellMs! < 3000 || item.dwellMs! > 60000))) {
          throw const FormatException('Invalid default media entry');
        }
        next[item.role] = item.position + 1;
      }
      await tx.execute(
        "DELETE FROM media_assignments WHERE owner_type='global' AND owner_id='event-default'",
      );
      for (final item in entries) {
        await tx.execute(
          "INSERT INTO media_assignments VALUES ('global','event-default',?,?,?,?,?)",
          [
            item.role,
            item.position,
            item.assetId,
            item.bundledKey,
            item.dwellMs,
          ],
        );
      }
      await tx.execute(
        "INSERT INTO settings(scope,scope_id,version,validated_json) VALUES('media-defaults','event-default',?,'{}') ON CONFLICT(scope,scope_id) DO UPDATE SET version=excluded.version",
        [version + 1],
      );
      await tx.execute(
        "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES(NULL,'media_defaults_replace','admin',?,?)",
        [
          now().toUtc().millisecondsSinceEpoch,
          jsonEncode({'count': entries.length}),
        ],
      );
    });
  }
}
