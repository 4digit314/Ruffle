import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/play_catalog.dart';
import '../application/request_id.dart';
import '../../../platform/media_api.g.dart';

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
  bool playerAvailable = false;
  bool get drawingReady =>
      playerAvailable &&
      widget.preview != null &&
      supportsAndroidPlayback(widget.preview!);

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) _inspectPlayer();
  }

  Future<void> _inspectPlayer() async {
    try {
      final available = await MediaHostApi().available();
      if (mounted) setState(() => playerAvailable = available);
    } catch (_) {
      if (mounted) setState(() => playerAvailable = false);
    }
  }

  final requestId = newRequestId();
  String? error;

  Future<void> start() async {
    final event = widget.event;
    if (event == null || busy || !drawingReady) return;
    if (event.kind == PlayKind.start) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Start raffle?'),
          content: const Text(
            'Starting permanently locks event details, guests, tickets and prizes. Check the device display and sound before continuing.',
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
      final result = await db.enterPlay(event, requestId);
      if (!mounted) return;
      setState(() => busy = false);
      context.go('/presentation/${Uri.encodeComponent(result.id)}');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = 'Unable to start or resume. Check storage, media and other active presentations. If the raffle started, return to Play to resume it.';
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
          if (widget.preview?.options.bluetoothReminder ?? true)
            const Text(
              'Background video is muted. Check the tablet speaker or Bluetooth connection before starting.',
            ),
          const Text(
            'Before starting: check the speaker or Bluetooth connection, set Do Not Disturb manually if needed, and confirm the display is readable. This app does not change system sound volume or Do Not Disturb.',
          ),
          TextButton(
            onPressed: busy || !playerAvailable
                ? null
                : () async {
                    try {
                      await MediaHostApi().celebrate(
                        (widget.preview?.audio ?? 75) / 100,
                      );
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => error = 'Sound test unavailable. Check the speaker connection.',
                        );
                      }
                    }
                  },
            child: const Text('Test app sound'),
          ),
          if (!playerAvailable)
            const Text('Android playback is not available.'),
          if (widget.preview != null &&
              !supportsAndroidPlayback(widget.preview!))
            const Text(
              'A background reference is unavailable or unsupported. Review event media before starting.',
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
