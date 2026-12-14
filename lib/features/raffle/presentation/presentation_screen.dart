import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/presentation_commands.dart';
import '../application/presentation_snapshot.dart';
import '../application/request_id.dart';
import 'media_surface.dart';

// A held activation key must not activate a newly focused acknowledgement or
// another Spin button after an asynchronous command changes the controls.
class _ActivationRepeat extends ShortcutActivator {
  const _ActivationRepeat();
  @override
  String debugDescribeKeys() => 'Repeated Space or Enter';
  @override
  Iterable<LogicalKeyboardKey> get triggers => const [
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
  ];
  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      event is KeyRepeatEvent && triggers.contains(event.logicalKey);
}

/// Controls are available only for a validated, already-acquired lease.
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
  PresentationCommands? commands;
  ApplicationDatabase? commandDatabase;
  bool busy = false;
  String? message;

  Future<PresentationSnapshot?> load(ApplicationDatabase db) {
    if (previous != db || previousId != widget.runId || request == null) {
      previous = db;
      previousId = widget.runId;
      request = db.presentationSnapshots.read(widget.runId);
    }
    return request!;
  }

  PresentationCommands forSession(ApplicationDatabase db, String sessionId) {
    if (commands == null ||
        commands!.sessionId != sessionId ||
        commandDatabase != db) {
      commandDatabase = db;
      commands = PresentationCommands(
        runId: widget.runId,
        sessionId: sessionId,
        draws: db.draws,
        snapshots: db.presentationSnapshots,
        presentation: db.presentation,
        newRequestId: newRequestId,
      );
    }
    return commands!;
  }

  Future<void> perform(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await action();
    } catch (_) {
      message = commands?.hasUnresolvedDraw == true
          ? 'The draw response was interrupted. Retry the same draw to recover it.'
          : 'The action could not be completed. Check the presentation and try again.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          request = null;
        });
      }
    }
  }

  Future<void> confirmStop(PresentationCommands controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop presentation?'),
        content: const Text(
          'Draw results are saved. You can resume this raffle later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Stop presentation'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await perform(() async {
      await controller.stop();
      if (mounted) context.go('/results/${Uri.encodeComponent(widget.runId)}');
    });
  }

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: const {_ActivationRepeat(): DoNothingAndStopPropagationIntent()},
    child: Scaffold(
      body: SafeArea(
        child: ref
            .watch(applicationDatabaseProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => _content(context, null, null),
              data: (db) => FutureBuilder<PresentationSnapshot?>(
                future: load(db),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _content(
                    context,
                    db,
                    snapshot.hasError ? null : snapshot.data,
                  );
                },
              ),
            ),
      ),
    ),
  );

  Widget _content(
    BuildContext context,
    ApplicationDatabase? db,
    PresentationSnapshot? snapshot,
  ) {
    final sessionId = snapshot?.sessionId;
    final controller = db == null || sessionId == null
        ? null
        : forSession(db, sessionId);
    final running = snapshot?.sessionMode == 'Running';
    final resumable =
        snapshot?.sessionMode == 'Paused' ||
        snapshot?.sessionMode == 'Recovery';
    return PopScope(
      canPop: controller == null && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && controller != null && !busy) confirmStop(controller);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (running &&
              db != null &&
              sessionId != null &&
              snapshot?.backgroundVideoPosition != null)
            MediaSurface(
              key: ValueKey(
                '$sessionId:${snapshot!.backgroundVideoPosition}:${identityHashCode(db)}',
              ),
              db: db,
              runId: widget.runId,
              sessionId: sessionId,
              position: snapshot.backgroundVideoPosition!,
            ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Card(
                child: Padding(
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
                        Text(
                          'Draws: ${snapshot.drawCount} of ${snapshot.prizeCount}',
                        ),
                        if (snapshot.pendingTicket case final ticket?) ...[
                          const Text('Recovered or pending result'),
                          Text(
                            '$ticket',
                            style: Theme.of(context).textTheme.displayLarge,
                          ),
                        ],
                        if (message != null) Text(message!),
                        if (controller != null) ...[
                          if (controller.hasUnresolvedDraw)
                            FilledButton(
                              onPressed: busy
                                  ? null
                                  : () => perform(() async {
                                      await controller.spin();
                                    }),
                              child: const Text('Retry draw'),
                            )
                          else if (running && snapshot.pendingDrawId != null)
                            FilledButton(
                              onPressed: busy
                                  ? null
                                  : () => perform(controller.acknowledge),
                              child: const Text('Acknowledge result'),
                            )
                          else if (running)
                            FilledButton(
                              onPressed:
                                  busy ||
                                      snapshot.drawCount >= snapshot.prizeCount
                                  ? null
                                  : () => perform(() async {
                                      await controller.spin();
                                    }),
                              child: const Text('Spin'),
                            ),
                          if (running)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => perform(controller.pause),
                              child: const Text('Pause'),
                            ),
                          if (resumable)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => perform(controller.resume),
                              child: const Text('Resume'),
                            ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => confirmStop(controller),
                            child: const Text('Stop'),
                          ),
                        ] else ...[
                          const Text(
                            'Presentation is not active. The raffle remains saved.',
                          ),
                          TextButton(
                            onPressed: busy ? null : () => context.go('/play'),
                            child: const Text('Back to Play'),
                          ),
                        ],
                      ],
                      if (snapshot == null)
                        TextButton(
                          onPressed: busy ? null : () => context.go('/play'),
                          child: const Text('Back to Play'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
