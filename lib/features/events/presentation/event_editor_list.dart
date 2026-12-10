import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/database_provider.dart';
import '../../../app/application_database.dart';
import '../../../app/providers.dart';

/// Minimal editor entry point; the full management view is delivered by WP11.
class EventEditorList extends ConsumerStatefulWidget {
  const EventEditorList({super.key});
  @override
  ConsumerState<EventEditorList> createState() => _EventEditorListState();
}

class _EventEditorListState extends ConsumerState<EventEditorList> {
  int page = 0;
  int? loadedPage;
  int? loadedRevision;
  ApplicationDatabase? loadedDatabase;
  Future<List<({String id, String name})>>? loadedEvents;

  Future<List<({String id, String name})>> _events(
    ApplicationDatabase database,
    int revision,
  ) {
    if (loadedDatabase != database ||
        loadedPage != page ||
        loadedRevision != revision) {
      loadedDatabase = database;
      loadedPage = page;
      loadedRevision = revision;
      loadedEvents = Future.sync(
        () => database.events.listEditable(offset: page * 50),
      );
    }
    return loadedEvents!;
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Events', style: Theme.of(context).textTheme.headlineMedium),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          onPressed: () => context.go('/events/new'),
          child: const Text('Create event'),
        ),
      ),
      ref
          .watch(applicationDatabaseProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Text('Events are unavailable.'),
            data: (database) => FutureBuilder(
              future: _events(database, ref.watch(eventListRevisionProvider)),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Events are unavailable.');
                }
                if (snapshot.connectionState != ConnectionState.done ||
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return Column(
                  children: [
                    if (snapshot.data!.isEmpty)
                      const Text('No editable events on this page.'),
                    for (final event in snapshot.data!)
                      ListTile(
                        title: Text(event.name),
                        trailing: IconButton(
                          tooltip: 'Guest roster',
                          icon: const Icon(Icons.people_outline),
                          onPressed: () => context.go(
                            '/events/${Uri.encodeComponent(event.id)}/guests',
                          ),
                        ),
                        onTap: () => context.go(
                          '/events/${Uri.encodeComponent(event.id)}/edit',
                        ),
                      ),
                    EventEditorPagination(
                      page: page,
                      onPrevious: page == 0
                          ? null
                          : () => setState(() => page--),
                      onNext: snapshot.data!.length < 50
                          ? null
                          : () => setState(() => page++),
                    ),
                  ],
                );
              },
            ),
          ),
    ],
  );
}

class EventEditorPagination extends StatelessWidget {
  const EventEditorPagination({
    required this.page,
    required this.onPrevious,
    required this.onNext,
    super.key,
  });

  final int page;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      TextButton(onPressed: onPrevious, child: const Text('Previous')),
      Text('Page ${page + 1}'),
      TextButton(onPressed: onNext, child: const Text('Next')),
    ],
  );
}
