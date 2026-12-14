import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/presentation_snapshot.dart';

/// Read-only until the draw and device-readiness flows are complete.
class PresentationScreen extends ConsumerStatefulWidget {
  const PresentationScreen({required this.runId, super.key});
  final String runId;
  @override
  ConsumerState<PresentationScreen> createState() => _PresentationScreenState();
}

class _PresentationScreenState extends ConsumerState<PresentationScreen> {
  ApplicationDatabase? previous;
  String? previousId;
  Future<PresentationSnapshot?>? request;
  Future<PresentationSnapshot?> load(ApplicationDatabase db) {
    if (previous != db || previousId != widget.runId || request == null) {
      previous = db;
      previousId = widget.runId;
      request = db.presentationSnapshots.read(widget.runId);
    }
    return request!;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ref
          .watch(applicationDatabaseProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => _content(context, null),
            data: (db) => FutureBuilder<PresentationSnapshot?>(
              future: load(db),
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _content(
                  context,
                  snapshot.hasError ? null : snapshot.data,
                );
              },
            ),
          ),
    ),
  );

  Widget _content(BuildContext context, PresentationSnapshot? snapshot) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (snapshot == null)
                const Text('This saved raffle is unavailable.')
              else ...[
                Text(
                  snapshot.eventName,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                Text('Draws: ${snapshot.drawCount} of ${snapshot.prizeCount}'),
                if (snapshot.pendingTicket case final ticket?) ...[
                  const Text('Pending result'),
                  Text(
                    '$ticket',
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                ],
                const Text(
                  'Presentation controls are not available yet. The raffle remains saved.',
                ),
              ],
              TextButton(
                onPressed: () => context.go('/play'),
                child: const Text('Back to Play'),
              ),
            ],
          ),
        ),
      );
}
