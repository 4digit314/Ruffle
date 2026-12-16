import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../../../app/providers.dart';
import '../../raffle/application/media_defaults_service.dart';
import '../application/bundled_media.dart';
import '../application/theme_library.dart';
import 'theme_library_picker.dart';

/// Changes references only. Imported Ready bytes remain immutable and retained.
class MediaAssignmentsScreen extends ConsumerStatefulWidget {
  const MediaAssignmentsScreen({this.eventId, super.key});
  final String? eventId;
  @override
  ConsumerState<MediaAssignmentsScreen> createState() =>
      _MediaAssignmentsState();
}

class _MediaAssignmentsState extends ConsumerState<MediaAssignmentsScreen> {
  String owner = 'event-default';
  ApplicationDatabase? loaded;
  Future<void>? request;
  var entries = <DefaultEventMedia>[];
  var choices = <(String, String)>[];
  int version = 0, offset = 0;
  bool saving = false, locked = false;
  bool get busy => saving || locked;
  String? draftOwner;
  String? message;
  String get type => widget.eventId == null ? 'global' : 'event';
  String get id => widget.eventId ?? owner;
  Future<void> load(ApplicationDatabase db) async {
    final result = await db.mediaDefaults.read(ownerType: type, ownerId: id);
    final assets = await db.mediaLibrary.list(offset: offset);
    locked = !await db.mediaDefaults.editable(type, id);
    if (draftOwner != '$type:$id') {
      entries = result.entries.toList();
      version = result.version;
      draftOwner = '$type:$id';
    }
    choices = [
      for (final item in BundledMedia.catalog)
        if (item.kind != BundledMediaKind.sound &&
            ThemeLibrary.lookup(item.key) == null)
          ('bundled:${item.key}', item.title),
      for (final item in assets)
        (
          'asset:${item.id}',
          '${item.kind} · ${item.byteLength} bytes · ${item.id.substring(0, 8)}',
        ),
    ];
  }

  void normalize() {
    entries = [
      for (var i = 0; i < entries.length; i++)
        DefaultEventMedia(
          role: 'background',
          position: i,
          assetId: entries[i].assetId,
          bundledKey: entries[i].bundledKey,
          dwellMs: entries[i].dwellMs,
        ),
    ];
  }

  Future<void> save(ApplicationDatabase db) async {
    setState(() {
      saving = true;
      message = null;
    });
    try {
      normalize();
      await db.mediaDefaults.replace(
        entries,
        expectedVersion: version,
        ownerType: type,
        ownerId: id,
      );
      if (mounted) {
        setState(() {
          message = 'Media saved';
          draftOwner = null;
          request = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not save. The event may be locked or media changed. Reload and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      !ref.watch(adminSessionProvider).isAuthorized
      ? Scaffold(
          appBar: AppBar(title: const Text('Admin access required')),
          body: const Center(
            child: Text('Return to settings and unlock admin.'),
          ),
        )
      : Scaffold(
          appBar: AppBar(title: const Text('Background media')),
          body: ref
              .watch(applicationDatabaseProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const Center(child: Text('Media unavailable')),
                data: (db) {
                  if (loaded != db) {
                    loaded = db;
                    draftOwner = null;
                    request = null;
                  }
                  return FutureBuilder<void>(
                    future: request ??= load(db),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return const Center(
                          child: Text(
                            'Media unavailable. Unlock admin or return to the event.',
                          ),
                        );
                      }
                      return ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          if (locked)
                            const Text('Event media is locked and read-only.'),
                          if (widget.eventId == null)
                            DropdownButton<String>(
                              value: owner,
                              isExpanded: true,
                              items: const [
                                DropdownMenuItem(
                                  value: 'event-default',
                                  child: Text('Future event defaults'),
                                ),
                                DropdownMenuItem(
                                  value: 'home',
                                  child: Text('Home background'),
                                ),
                              ],
                              onChanged: busy
                                  ? null
                                  : (value) => setState(() {
                                      owner = value!;
                                      offset = 0;
                                      request = null;
                                    }),
                            ),
                          const Text(
                            'Reorder or remove references. Empty event media inherits future event defaults at first Play. Ready assets remain in the library.',
                          ),
                          for (var i = 0; i < entries.length; i++)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${i + 1}. ${BundledMedia.lookup(entries[i].bundledKey)?.title ?? entries[i].assetId}',
                                    ),
                                    Text(
                                      'Still / GIF dwell: ${entries[i].dwellMs == null ? 'presentation default' : '${entries[i].dwellMs! ~/ 1000} seconds'}',
                                    ),
                                    Slider(
                                      value:
                                          (entries[i].dwellMs ?? 10000) / 1000,
                                      min: 3,
                                      max: 60,
                                      divisions: 57,
                                      onChanged: busy
                                          ? null
                                          : (value) => setState(() {
                                              final item = entries[i];
                                              entries[i] = DefaultEventMedia(
                                                role: item.role,
                                                position: item.position,
                                                assetId: item.assetId,
                                                bundledKey: item.bundledKey,
                                                dwellMs: (value * 1000).round(),
                                              );
                                            }),
                                    ),
                                    if (entries[i].dwellMs != null)
                                      TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => setState(() {
                                                final item = entries[i];
                                                entries[i] = DefaultEventMedia(
                                                  role: item.role,
                                                  position: item.position,
                                                  assetId: item.assetId,
                                                  bundledKey: item.bundledKey,
                                                );
                                              }),
                                        child: const Text(
                                          'Use presentation dwell',
                                        ),
                                      ),
                                    Wrap(
                                      children: [
                                        TextButton(
                                          onPressed: busy || i == 0
                                              ? null
                                              : () => setState(() {
                                                  final e = entries.removeAt(i);
                                                  entries.insert(i - 1, e);
                                                }),
                                          child: const Text('Move up'),
                                        ),
                                        TextButton(
                                          onPressed: busy
                                              ? null
                                              : () => setState(
                                                  () => entries.removeAt(i),
                                                ),
                                          child: const Text('Remove'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.landscape),
                            label: const Text('Browse built-in themes'),
                            onPressed: busy || entries.length >= 1000
                                ? null
                                : () async {
                                    final entry = await showDialog<ThemeEntry>(
                                      context: context,
                                      builder: (_) =>
                                          const ThemeLibraryPicker(),
                                    );
                                    if (!mounted ||
                                        entry == null ||
                                        busy ||
                                        entries.length >= 1000) {
                                      return;
                                    }
                                    setState(
                                      () => entries.add(
                                        DefaultEventMedia(
                                          role: 'background',
                                          position: entries.length,
                                          bundledKey: entry.key,
                                          dwellMs: 60000,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                          DropdownButton<String>(
                            hint: const Text('Add background'),
                            isExpanded: true,
                            items: [
                              for (final item in choices)
                                DropdownMenuItem(
                                  value: item.$1,
                                  child: Text(
                                    item.$2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: busy || entries.length >= 1000
                                ? null
                                : (value) => setState(() {
                                    if (value == null) return;
                                    final bundled = value.startsWith(
                                      'bundled:',
                                    );
                                    entries.add(
                                      DefaultEventMedia(
                                        role: 'background',
                                        position: entries.length,
                                        assetId: bundled
                                            ? null
                                            : value.substring(6),
                                        bundledKey: bundled
                                            ? value.substring(8)
                                            : null,
                                      ),
                                    );
                                  }),
                          ),
                          Wrap(
                            children: [
                              TextButton(
                                onPressed: busy || offset == 0
                                    ? null
                                    : () => setState(() {
                                        offset -= 50;
                                        request = null;
                                      }),
                                child: const Text('Previous assets'),
                              ),
                              TextButton(
                                onPressed: busy || choices.length < 54
                                    ? null
                                    : () => setState(() {
                                        offset += 50;
                                        request = null;
                                      }),
                                child: const Text('Next assets'),
                              ),
                            ],
                          ),
                          if (message != null) Text(message!),
                          FilledButton(
                            onPressed: busy ? null : () => save(db),
                            child: const Text('Save media'),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    draftOwner = null;
                                    request = null;
                                  }),
                            child: const Text('Reload'),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
        );
}
