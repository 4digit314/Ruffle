import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/play_catalog.dart';

String _requestId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final text = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${text.substring(0, 8)}-${text.substring(8, 12)}-${text.substring(12, 16)}-${text.substring(16, 20)}-${text.substring(20)}';
}

class PlayEvents extends ConsumerStatefulWidget {
  const PlayEvents({super.key});
  @override
  ConsumerState<PlayEvents> createState() => _PlayEventsState();
}

class _PlayEventsState extends ConsumerState<PlayEvents> {
  int offset = 0;
  ApplicationDatabase? previous;
  int? previousOffset;
  Future<PlayPage>? request;
  Future<PlayPage> load(ApplicationDatabase db) {
    if (previous != db || previousOffset != offset || request == null) {
      previous = db;
      previousOffset = offset;
      request = db.playCatalog.list(offset: offset);
    }
    return request!;
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Play', style: Theme.of(context).textTheme.headlineMedium),
      const Text('Events today and existing raffle sessions'),
      ref
          .watch(applicationDatabaseProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Text('Events are unavailable.'),
            data: (db) => FutureBuilder<PlayPage>(
              future: load(db),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Events are unavailable.');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final page = snapshot.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (page.events.isEmpty)
                      const Text('No playable events on this page.'),
                    for (final section in PlayKind.values) ...[
                      if (page.events.any((event) => event.kind == section))
                        Text(switch (section) {
                          PlayKind.start => 'Today',
                          PlayKind.resume => 'Resume',
                          PlayKind.results => 'Results',
                        }, style: Theme.of(context).textTheme.titleLarge),
                      for (final event in page.events.where(
                        (event) => event.kind == section,
                      ))
                        Card(
                          child: ListTile(
                            title: Text(event.name),
                            subtitle: Text(event.date),
                            trailing: TextButton(
                              onPressed: () => section == PlayKind.results
                                  ? context.go(
                                      '/results/${Uri.encodeComponent(event.runId!)}',
                                    )
                                  : context.go(
                                      '/play/${Uri.encodeComponent(event.id)}/prepare',
                                      extra: event,
                                    ),
                              child: Text(switch (section) {
                                PlayKind.start => 'Prepare',
                                PlayKind.resume => 'Resume',
                                PlayKind.results => 'Results',
                              }),
                            ),
                          ),
                        ),
                    ],
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: offset == 0
                              ? null
                              : () => setState(() => offset -= 50),
                          child: const Text('Previous'),
                        ),
                        TextButton(
                          onPressed: !page.hasNext
                              ? null
                              : () => setState(() => offset += 50),
                          child: const Text('Next'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
    ],
  );
}

/// Rebuilds preparation from the database after a deep link or process restart.
class PlayPreparationLoader extends ConsumerStatefulWidget {
  const PlayPreparationLoader({required this.eventId, super.key});
  final String eventId;

  @override
  ConsumerState<PlayPreparationLoader> createState() =>
      _PlayPreparationLoaderState();
}

class _PlayPreparationLoaderState extends ConsumerState<PlayPreparationLoader> {
  ApplicationDatabase? previous;
  String? previousId;
  Future<PlayPreview?>? request;

  Future<PlayPreview?> load(ApplicationDatabase db) {
    if (previous != db || previousId != widget.eventId || request == null) {
      previous = db;
      previousId = widget.eventId;
      request = db.playCatalog.preview(widget.eventId);
    }
    return request!;
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(applicationDatabaseProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const PlayPreparation(event: null),
        data: (db) => FutureBuilder<PlayPreview?>(
          future: load(db),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final preview = snapshot.hasError ? null : snapshot.data;
            return PlayPreparation(event: preview?.event, preview: preview);
          },
        ),
      );
}

class PlayPreparation extends ConsumerStatefulWidget {
  const PlayPreparation({required this.event, this.preview, super.key});
  final PlayEvent? event;
  final PlayPreview? preview;
  @override
  ConsumerState<PlayPreparation> createState() => _PlayPreparationState();
}

class _PlayPreparationState extends ConsumerState<PlayPreparation> {
  bool busy = false;
  // Drawing and readiness preflight are not wired yet. Do not permanently
  // lock a real event while this build cannot complete the raffle.
  bool get drawingReady => false;
  final requestId = _requestId();
  String? error;

  Future<void> start() async {
    final event = widget.event;
    if (event == null || busy) return;
    if (event.kind == PlayKind.start) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Start raffle?'),
          content: const Text(
            'Starting permanently locks event details, guests, tickets and prizes. Drawing is not available in this build yet.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Start raffle'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final db = await ref.read(applicationDatabaseProvider.future);
      final result = await db.raffleStart.start(
        event.id,
        event.version,
        requestId,
      );
      if (!mounted) return;
      setState(() => busy = false);
      context.go('/presentation/${Uri.encodeComponent(result.id)}');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error =
            'Unable to start or resume. Return to Play and check the event.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    if (event == null) {
      return Center(
        child: TextButton(
          onPressed: () => context.go('/play'),
          child: const Text('Return to Play'),
        ),
      );
    }
    return PopScope(
      canPop: !busy,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(event.name, style: Theme.of(context).textTheme.headlineMedium),
          Text('Event date: ${event.date}'),
          if (widget.preview case final preview?) ...[
            Text('Eligible tickets: ${preview.ticketCount}'),
            Text('Prizes: ${preview.prizeCount}'),
            Text('Event media assignments: ${preview.media.length}'),
          ],
          if (event.kind == PlayKind.resume)
            const Text('Existing raffles can resume after the event date.'),
          const Text(
            'Drawing and device readiness checks are not available in this build yet.',
          ),
          if (error != null) Text(error!),
          if (busy) const Text('Starting…'),
          FilledButton(
            onPressed: busy || !drawingReady ? null : start,
            child: Text(
              event.kind == PlayKind.resume ? 'Resume' : 'Start raffle',
            ),
          ),
          TextButton(
            onPressed: busy ? null : () => context.go('/play'),
            child: const Text('Back to Play'),
          ),
        ],
      ),
    );
  }
}
