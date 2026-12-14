import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../app/database_provider.dart';
import '../../../app/application_database.dart';
import '../application/presentation_snapshot.dart';
import '../application/presentation_options.dart';
import 'media_surface.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  ApplicationDatabase? previous;
  Future<({List<PresentationMedia> media, PresentationOptions options})>?
  request;
  @override
  Widget build(BuildContext context) => ref
      .watch(applicationDatabaseProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Text('Home'), Text('Home media unavailable')],
          ),
        ),
        data: (db) {
          if (previous != db) {
            previous = db;
            request = null;
          }
          return FutureBuilder<
            ({List<PresentationMedia> media, PresentationOptions options})
          >(
            future: request ??= db.presentationSnapshots.home(),
            builder: (context, snapshot) => Stack(
              fit: StackFit.expand,
              children: [
                if (snapshot.hasData)
                  MediaSurface(
                    key: ValueKey(db),
                    db: db,
                    runId: '',
                    sessionId: '',
                    entries: snapshot.data!.media,
                    options: snapshot.data!.options,
                  ),
                Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Ruffle',
                            style: Theme.of(context).textTheme.displayMedium,
                          ),
                          const Text('Ready for the next winning ticket'),
                          FilledButton(
                            onPressed: () => context.go('/play'),
                            child: const Text('Play'),
                          ),
                          TextButton(
                            onPressed: () => context.go('/register'),
                            child: const Text('Register'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
}
