import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/database_provider.dart';
import '../../../app/application_database.dart';
import '../../../data/database/storage.dart';
import '../../../security/admin_session.dart';
import '../application/media_library.dart';
import '../platform/local_media_picker.dart';

class MediaLibraryScreen extends ConsumerStatefulWidget {
  const MediaLibraryScreen({super.key});
  @override
  ConsumerState<MediaLibraryScreen> createState() => _MediaLibraryScreenState();
}

class _MediaLibraryScreenState extends ConsumerState<MediaLibraryScreen> {
  MediaImportCancellation? _cancel;
  String? _message;
  double? _progress;
  int _offset = 0;
  int _loadedOffset = -1;
  ApplicationDatabase? _loadedDatabase;
  Future<List<Object>>? _request;
  Future<List<Object>> _load(ApplicationDatabase db) {
    if (_loadedDatabase != db || _loadedOffset != _offset || _request == null) {
      _loadedDatabase = db;
      _loadedOffset = _offset;
      _request = Future.wait<Object>([
        db.mediaLibrary.list(offset: _offset),
        db.mediaLibrary.usage(),
      ]);
    }
    return _request!;
  }

  Future<void> _import(MediaImportSource source) async {
    if (_cancel != null) return;
    final selection = ref.read(mediaSelectionProvider);
    final token = MediaImportCancellation();
    setState(() {
      _cancel = token;
      _message = null;
      _progress = 0;
    });
    try {
      final database = await ref.read(applicationDatabaseProvider.future);
      await database.mediaLibrary.import(
        source,
        cancellation: token,
        progress: (received, total) {
          if (mounted) setState(() => _progress = received / total);
        },
      );
      selection.consumed();
      if (mounted) {
        setState(() {
          _offset = 0;
          _message = 'Media imported and ready';
        });
      }
    } catch (error) {
      selection.consumed();
      if (mounted) {
        setState(
          () => _message = switch (error) {
            MediaImportCancelled() =>
              'Import cancelled. Existing media was kept.',
            AdminAuthenticationRequired() =>
              'Admin access expired. Unlock and select the media again.',
            StoreException(failure: StoreFailure.storageFull) => 'Not enough storage or the 1 GiB media quota is full. Existing media was kept.',
            _ => 'Import failed. Check the media format and limits; existing media was kept.',
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _cancel = null;
          _progress = null;
          _request = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final database = ref.watch(applicationDatabaseProvider);
    final selection = ref.watch(mediaSelectionProvider);
    return database.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Center(child: Text('Media library unavailable')),
      data: (db) => FutureBuilder(
        future: _load(db),
        builder: (context, snapshot) {
          final assets = snapshot.data?[0] as List<LibraryAsset>?;
          final usage =
              snapshot.data?[1] as ({int importedBytes, int databaseBytes})?;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Media library',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const Text(
                'Each file: up to 100 MiB. JPEG/PNG sources up to 64 megapixels are downsampled to 4096 pixels. GIF: up to 15 seconds / 1024 pixels. MP4: H.264/AAC, up to 60 seconds / 1080p. Choose files available on this device.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Offline local storage. Automatic backup is disabled. Archiving retains event data and media.',
              ),
              if (usage != null)
                Text(
                  'Imported media: ${(usage.importedBytes / 1048576).toStringAsFixed(1)} MiB / 1024 MiB. Database pages: ${(usage.databaseBytes / 1048576).toStringAsFixed(1)} MiB, excluding journal files. Retained media is not automatically deleted.',
                ),
              if (_message != null) Text(_message!, semanticsLabel: _message),
              if (selection.error != null) Text(selection.error!),
              if (_progress != null) LinearProgressIndicator(value: _progress),
              Wrap(
                spacing: 12,
                children: [
                  FilledButton(
                    onPressed:
                        _cancel != null ||
                            selection.choosing ||
                            selection.source != null
                        ? null
                        : selection.choose,
                    child: Text(
                      selection.choosing
                          ? 'Choosing media…'
                          : 'Choose local media',
                    ),
                  ),
                  if (selection.source case final source?)
                    FilledButton(
                      onPressed: _cancel == null ? () => _import(source) : null,
                      child: const Text('Import selected media'),
                    ),
                  if (_cancel != null)
                    TextButton(
                      onPressed: () => _cancel?.cancel(),
                      child: const Text('Cancel import'),
                    ),
                  if (_cancel == null && selection.source != null)
                    TextButton(
                      onPressed: selection.discard,
                      child: const Text('Discard selection'),
                    ),
                ],
              ),
              const Text(
                'Returning from the system picker may require unlocking Admin again. Then confirm Import selected media.',
              ),
              if (snapshot.hasError)
                const Text(
                  'Cannot read the media library. Unlock Admin and retry.',
                ),
              if (assets == null && !snapshot.hasError)
                const Center(child: CircularProgressIndicator()),
              if (assets?.isEmpty == true)
                const Text('No imported media on this page.'),
              for (final asset in assets ?? <LibraryAsset>[])
                ListTile(
                  title: Text(
                    '${asset.kind} • ${asset.width} × ${asset.height}',
                  ),
                  subtitle: Text(
                    '${(asset.byteLength / 1048576).toStringAsFixed(1)} MiB • ${(asset.durationMs / 1000).toStringAsFixed(1)} s • ${asset.id.substring(0, 8)}',
                  ),
                ),
              Wrap(
                spacing: 12,
                children: [
                  TextButton(
                    onPressed: _offset > 0 && _cancel == null
                        ? () => setState(() => _offset -= 50)
                        : null,
                    child: const Text('Previous page'),
                  ),
                  TextButton(
                    onPressed: assets?.length == 50 && _cancel == null
                        ? () => setState(() => _offset += 50)
                        : null,
                    child: const Text('Next page'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
