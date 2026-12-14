import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../../../app/providers.dart';
import '../application/event_lifecycle_service.dart';
import '../application/event_service.dart';

class EventEditorList extends ConsumerStatefulWidget {
  const EventEditorList({super.key});
  @override
  ConsumerState<EventEditorList> createState() => _EventEditorListState();
}

class _EventEditorListState extends ConsumerState<EventEditorList> {
  int page = 0;
  String search = '', state = 'All', date = 'All';
  bool archived = false, busy = false;
  final selected = <String, ManagementEvent>{};
  ApplicationDatabase? loadedDatabase;
  int? loadedPage, loadedRevision;
  String? loadedFilter;
  Future<List<ManagementEvent>>? loadedEvents;

  void filtersChanged() {
    setState(() {
      page = 0;
      selected.clear();
      loadedEvents = null;
    });
  }

  Future<List<ManagementEvent>> events(
    ApplicationDatabase database,
    int revision,
  ) {
    final filter = '$search\u0000$state\u0000$date\u0000$archived';
    if (loadedDatabase != database ||
        loadedPage != page ||
        loadedRevision != revision ||
        loadedFilter != filter ||
        loadedEvents == null) {
      loadedDatabase = database;
      loadedPage = page;
      loadedRevision = revision;
      loadedFilter = filter;
      loadedEvents = database.events.listManagement(
        offset: page * 50,
        search: search,
        lifecycle: state,
        dateFilter: date,
        includeArchived: archived,
      );
    }
    return loadedEvents!;
  }

  Future<void> apply(
    ApplicationDatabase database,
    LifecycleAction action,
  ) async {
    final items = selected.values.toList();
    if (items.isEmpty || busy) return;
    final title = switch (action) {
      LifecycleAction.close => 'Close',
      LifecycleAction.reopen => 'Re-open',
      LifecycleAction.archive => 'Archive',
      LifecycleAction.unarchive => 'Unarchive',
    };
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(
          '$title ${items.length} event${items.length == 1 ? '' : 's'}?',
        ),
        content: Text(items.map((e) => e.name).join('\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(title),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => busy = true);
    try {
      await database.lifecycle.apply(action, [
        for (final e in items) SelectedEvent(e.id, e.version),
      ]);
      if (!mounted) return;
      selected.clear();
      ref.read(eventListRevisionProvider.notifier).state++;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$title complete.')));
    } catch (_) {
      if (!mounted) return;
      selected.clear();
      ref.read(eventListRevisionProvider.notifier).state++;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No events were changed. Check admin access, event state and selection, then try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Events', style: Theme.of(context).textTheme.headlineMedium),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          onPressed: busy ? null : () => context.go('/events/new'),
          child: const Text('Create event'),
        ),
      ),
      TextField(
        decoration: const InputDecoration(
          labelText: 'Search name or organiser',
        ),
        onChanged: (value) {
          search = value;
          filtersChanged();
        },
      ),
      Wrap(
        spacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            label: 'Lifecycle filter',
            child: DropdownButton<String>(
              value: state,
              items: [
                for (final v in ['All', 'Open', 'Closed'])
                  DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: busy
                  ? null
                  : (v) {
                      state = v!;
                      filtersChanged();
                    },
            ),
          ),
          Semantics(
            label: 'Date filter',
            child: DropdownButton<String>(
              value: date,
              items: [
                for (final v in ['All', 'Upcoming', 'Today', 'Past'])
                  DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: busy
                  ? null
                  : (v) {
                      date = v!;
                      filtersChanged();
                    },
            ),
          ),
          SizedBox(
            width: 240,
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include archived'),
              value: archived,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: busy
                  ? null
                  : (value) {
                      archived = value!;
                      filtersChanged();
                    },
            ),
          ),
        ],
      ),
      ref
          .watch(applicationDatabaseProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Text('Events are unavailable.'),
            data: (database) => FutureBuilder<List<ManagementEvent>>(
              future: events(database, ref.watch(eventListRevisionProvider)),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Events are unavailable.');
                }
                if (!snapshot.hasData ||
                    snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = snapshot.data!;
                for (final event in rows) {
                  final previous = selected[event.id];
                  if (previous != null && previous.version != event.version) {
                    selected.remove(event.id);
                  }
                }
                final chosen = selected.values.toList();
                final one = chosen.length == 1 ? chosen.single : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${chosen.length} selected'),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed:
                              busy ||
                                  one == null ||
                                  one.lifecycle != 'Open' ||
                                  one.archived ||
                                  one.locked
                              ? null
                              : () => context.go(
                                  '/events/${Uri.encodeComponent(one.id)}/edit',
                                ),
                          child: const Text('Edit'),
                        ),
                        TextButton(
                          onPressed: busy || one == null
                              ? null
                              : () => context.go(
                                  '/events/${Uri.encodeComponent(one.id)}',
                                ),
                          child: const Text('Details'),
                        ),
                        TextButton(
                          onPressed: busy || one == null
                              ? null
                              : () => context.go(
                                  '/events/${Uri.encodeComponent(one.id)}/clone',
                                ),
                          child: const Text('Clone'),
                        ),
                        TextButton(
                          onPressed:
                              busy ||
                                  chosen.isEmpty ||
                                  chosen.any((e) => e.lifecycle != 'Open')
                              ? null
                              : () => apply(database, LifecycleAction.close),
                          child: const Text('Close'),
                        ),
                        if (chosen.isNotEmpty &&
                            chosen.every((e) => e.lifecycle == 'Closed'))
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => apply(database, LifecycleAction.reopen),
                            child: const Text('Re-open'),
                          ),
                        TextButton(
                          onPressed:
                              busy ||
                                  chosen.isEmpty ||
                                  chosen.any((e) => e.archived)
                              ? null
                              : () => apply(database, LifecycleAction.archive),
                          child: const Text('Archive'),
                        ),
                        TextButton(
                          onPressed:
                              busy ||
                                  chosen.isEmpty ||
                                  chosen.any((e) => !e.archived)
                              ? null
                              : () =>
                                    apply(database, LifecycleAction.unarchive),
                          child: const Text('Unarchive'),
                        ),
                      ],
                    ),
                    if (rows.isEmpty) const Text('No events on this page.'),
                    if (MediaQuery.sizeOf(context).width >= 840 &&
                        MediaQuery.textScalerOf(context).scale(1) <= 1.2)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Name')),
                            DataColumn(label: Text('Date / zone')),
                            DataColumn(label: Text('Organiser')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Lock')),
                            DataColumn(label: Text('Draws')),
                          ],
                          rows: [
                            for (final event in rows)
                              DataRow(
                                selected:
                                    selected[event.id]?.version ==
                                    event.version,
                                onSelectChanged: busy
                                    ? null
                                    : (checked) => setState(() {
                                        if (checked == true) {
                                          selected[event.id] = event;
                                        } else {
                                          selected.remove(event.id);
                                        }
                                      }),
                                cells: [
                                  DataCell(Text(event.name)),
                                  DataCell(
                                    Text(
                                      '${event.date} ${event.time ?? ''} ${event.zone}',
                                    ),
                                  ),
                                  DataCell(Text(event.organiser)),
                                  DataCell(
                                    Text(
                                      '${event.lifecycle}${event.archived ? ' · Archived' : ''}',
                                    ),
                                  ),
                                  DataCell(
                                    Text(event.locked ? 'Locked' : 'Editable'),
                                  ),
                                  DataCell(
                                    Text(
                                      '${event.drawCount}/${event.prizeCount}',
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      )
                    else
                      for (final event in rows)
                        Card(
                          child: CheckboxListTile(
                            value: selected[event.id]?.version == event.version,
                            onChanged: busy
                                ? null
                                : (checked) => setState(() {
                                    if (checked == true) {
                                      selected[event.id] = event;
                                    } else {
                                      selected.remove(event.id);
                                    }
                                  }),
                            title: Text(event.name),
                            subtitle: Text(
                              '${event.date} ${event.time ?? ''} ${event.zone}\n${event.organiser} · ${event.lifecycle}${event.archived ? ' · Archived' : ''} · ${event.locked ? 'Locked' : 'Editable'} · ${event.drawCount}/${event.prizeCount} drawn',
                            ),
                            secondary: IconButton(
                              tooltip: 'Guest roster',
                              icon: const Icon(Icons.people_outline),
                              onPressed: () => context.go(
                                '/events/${Uri.encodeComponent(event.id)}/guests',
                              ),
                            ),
                          ),
                        ),
                    EventEditorPagination(
                      page: page,
                      onPrevious: page == 0
                          ? null
                          : () => setState(() => page--),
                      onNext: rows.length < 50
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
  final VoidCallback? onPrevious, onNext;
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
