import 'dart:convert';

import '../../../security/admin_mutation_executor.dart';
import '../../media/application/bundled_media.dart';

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
  Future<bool> editable(String ownerType, String ownerId) =>
      _admin.execute((tx) async {
        _owner(ownerType, ownerId);
        if (ownerType == 'global') return true;
        final rows = await tx.select(
          "SELECT id FROM events WHERE id=? AND locked_at IS NULL AND lifecycle='Open' AND archived=0",
          [ownerId],
        );
        return rows.length == 1;
      });
  String _versionKey(String type, String id) =>
      type == 'global' && id == 'event-default' ? id : '$type:$id';

  Future<({int version, List<DefaultEventMedia> entries})>
  readEventDefaults() => read();

  Future<({int version, List<DefaultEventMedia> entries})> read({
    String ownerType = 'global',
    String ownerId = 'event-default',
  }) => _admin.execute((tx) async {
    _owner(ownerType, ownerId);
    final versions = await tx.select(
      "SELECT version FROM settings WHERE scope='media-defaults' AND scope_id=?",
      [_versionKey(ownerType, ownerId)],
    );
    final rows = await tx.select(
      "SELECT role,position,asset_id,bundled_asset_key,dwell_ms FROM media_assignments WHERE owner_type=? AND owner_id=? ORDER BY role,position",
      [ownerType, ownerId],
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
  }) => replace(input, expectedVersion: expectedVersion);

  static void _owner(String type, String id) {
    if ((type != 'event' && type != 'global') ||
        id.isEmpty ||
        id.length > 128 ||
        (type == 'global' && !{'home', 'event-default'}.contains(id))) {
      throw const FormatException('Invalid media owner');
    }
  }

  Future<void> replace(
    List<DefaultEventMedia> input, {
    required int expectedVersion,
    String ownerType = 'global',
    String ownerId = 'event-default',
  }) {
    _owner(ownerType, ownerId);
    final entries = List<DefaultEventMedia>.unmodifiable(input);
    return _admin.execute((tx) async {
      final versions = await tx.select(
        "SELECT version FROM settings WHERE scope='media-defaults' AND scope_id=?",
        [_versionKey(ownerType, ownerId)],
      );
      final version = versions.isEmpty ? 0 : versions.single['version'] as int;
      if (version != expectedVersion) throw StateError('Stale media defaults');
      if (ownerType == 'event') {
        final rows = await tx.select(
          "SELECT id FROM events WHERE id=? AND locked_at IS NULL AND lifecycle='Open' AND archived=0",
          [ownerId],
        );
        if (rows.length != 1) {
          throw StateError('Event media is locked or unavailable');
        }
      }
      if (entries.length > 1000) {
        throw const FormatException('Too many media entries');
      }
      final next = <String, int>{};
      for (final item in entries) {
        if (item.role != 'background' ||
            item.role.length > 64 ||
            item.role.trim() != item.role ||
            item.position != (next[item.role] ?? 0) ||
            (item.assetId == null) == (item.bundledKey == null) ||
            (item.assetId != null && item.assetId!.trim().isEmpty) ||
            (item.bundledKey != null &&
                !BundledMedia.isBackground(item.bundledKey)) ||
            (item.dwellMs != null &&
                (item.dwellMs! < 3000 || item.dwellMs! > 60000))) {
          throw const FormatException('Invalid default media entry');
        }
        next[item.role] = item.position + 1;
      }
      await tx.execute(
        "DELETE FROM media_assignments WHERE owner_type=? AND owner_id=?",
        [ownerType, ownerId],
      );
      for (final item in entries) {
        await tx.execute(
          "INSERT INTO media_assignments VALUES (?,?,?,?,?,?,?)",
          [
            ownerType,
            ownerId,
            item.role,
            item.position,
            item.assetId,
            item.bundledKey,
            item.dwellMs,
          ],
        );
      }
      await tx.execute(
        "INSERT INTO settings(scope,scope_id,version,validated_json) VALUES('media-defaults',?,?,'{}') ON CONFLICT(scope,scope_id) DO UPDATE SET version=excluded.version",
        [_versionKey(ownerType, ownerId), version + 1],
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
