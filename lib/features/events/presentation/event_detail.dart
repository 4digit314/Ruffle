import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/database_provider.dart';
import '../application/event_service.dart';

class EventDetailPage extends ConsumerStatefulWidget {
  const EventDetailPage({required this.id, super.key});
  final String id;
  @override
  ConsumerState<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends ConsumerState<EventDetailPage> {
  Future<EventDetail>? result;
  @override
  Widget build(BuildContext context) => ref
      .watch(applicationDatabaseProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Text('Event details are unavailable.'),
        data: (db) => FutureBuilder<EventDetail>(
          future: result ??= db.events.detail(widget.id),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Event details are unavailable.');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snapshot.data!;
            final f = d.fields;
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  f['name'] as String,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Text('Organiser: ${f['organiser']}'),
                Text('Description: ${f['description']}'),
                Text(
                  'Date: ${f['event_date']} ${f['start_time'] ?? ''} ${f['zone_id']}',
                ),
                Text('Location: ${f['city']}, ${f['country_code']}'),
                Text(
                  'Status: ${f['lifecycle']}${f['archived'] == 1 ? ' · Archived' : ''}',
                ),
                Text(
                  'Configuration: ${f['locked_at'] == null ? 'Editable' : 'Locked'}',
                ),
                Text('Guests: ${d.guestCount}/${f['guest_capacity']}'),
                Text('Draws: ${d.drawCount}/${f['prize_count']}'),
                TextButton(
                  onPressed: () => context.go(
                    '/events/${Uri.encodeComponent(widget.id)}/settings',
                  ),
                  child: const Text('Event presentation settings'),
                ),
                TextButton(
                  onPressed: () => context.go(
                    '/events/${Uri.encodeComponent(widget.id)}/media',
                  ),
                  child: Text(
                    f['locked_at'] == null
                        ? 'Event media'
                        : 'View locked event media',
                  ),
                ),
                Text(
                  'Tickets: ${d.ranges.map((r) => '${r.start}–${r.end}').join(', ')}',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (f['run_id'] case final String runId)
                      TextButton(
                        onPressed: () => context.go(
                          '/results/${Uri.encodeComponent(runId)}',
                        ),
                        child: const Text('Results'),
                      ),
                    TextButton(
                      onPressed: () => context.go(
                        '/events/${Uri.encodeComponent(widget.id)}/guests',
                      ),
                      child: const Text('Guest roster'),
                    ),
                    TextButton(
                      onPressed: () => context.go(
                        '/events/${Uri.encodeComponent(widget.id)}/clone',
                      ),
                      child: const Text('Clone'),
                    ),
                    if (f['lifecycle'] == 'Open' &&
                        f['archived'] == 0 &&
                        f['locked_at'] == null)
                      TextButton(
                        onPressed: () => context.go(
                          '/events/${Uri.encodeComponent(widget.id)}/edit',
                        ),
                        child: const Text('Edit'),
                      ),
                    TextButton(
                      onPressed: () => context.go('/events'),
                      child: const Text('Back to events'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
}
