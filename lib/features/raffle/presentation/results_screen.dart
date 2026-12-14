import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/raffle_results.dart';

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({required this.runId, super.key});
  final String runId;
  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  ApplicationDatabase? previous;
  String? previousRun;
  Future<RaffleResults?>? request;
  Future<RaffleResults?> load(ApplicationDatabase db) {
    if (previous != db || previousRun != widget.runId) {
      previous = db;
      previousRun = widget.runId;
      request = db.results.read(widget.runId);
    }
    return request!;
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(applicationDatabaseProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Saved results are unavailable.')),
        data: (db) => FutureBuilder<RaffleResults?>(
          future: load(db),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final results = snapshot.hasError ? null : snapshot.data;
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Results',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                if (results == null)
                  const Text(
                    'Saved results are unavailable. No raffle data has been changed.',
                  )
                else ...[
                  Text(
                    results.eventName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'Draws: ${results.draws.length} of ${results.prizeCount}',
                  ),
                  Text('Prizes remaining: ${results.remainingPrizes}'),
                  if (results.draws.isEmpty)
                    const Text('No tickets have been drawn.'),
                  for (final draw in results.draws)
                    ListTile(
                      title: Text(
                        'Draw ${draw.ordinal + 1}: ticket ${draw.ticket}',
                      ),
                      subtitle: Text(
                        draw.acknowledged
                            ? 'Acknowledged'
                            : 'Saved result — awaiting acknowledgement',
                      ),
                    ),
                  if (results.remainingPrizes == 0 &&
                      results.draws.every((draw) => draw.acknowledged))
                    const Text('Complete'),
                  if (results.canResume)
                    FilledButton(
                      onPressed: () => context.go(
                        '/play/${Uri.encodeComponent(results.eventId)}/prepare',
                      ),
                      child: const Text('Resume raffle'),
                    ),
                ],
                TextButton(
                  onPressed: () => context.go('/play'),
                  child: const Text('Back to Play'),
                ),
              ],
            );
          },
        ),
      );
}
