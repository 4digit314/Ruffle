import 'dart:async';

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
import 'raffle_wheel.dart';
import '../../../platform/media_api.g.dart';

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

class _PresentationScreenState extends ConsumerState<PresentationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController wheel;
  bool toolbar = true;
  Timer? hideToolbar;
  final pointers = <int, Offset>{};
  double pull = 0;
  String? celebrated;
  int backgroundCelebration = 0;
  static const interruptions = MethodChannel('ruffle/media_interruption');
  @override
  void initState() {
    super.initState();
    interruptions.setMethodCallHandler((call) async {
      if (call.method != 'pause') return;
      final controller = commands;
      if (controller == null) return;
      try {
        await controller.pause();
      } catch (_) {
        /* Lease recovery remains durable. */
      }
      if (mounted) {
        setState(() {
          request = null;
          toolbar = true;
          message = 'Audio interrupted. Check speaker routing, then Resume.';
        });
      }
    });
    wheel = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showControls();
    });
  }

  @override
  void dispose() {
    interruptions.setMethodCallHandler(null);
    hideToolbar?.cancel();
    wheel.dispose();
    super.dispose();
  }

  void showControls() {
    hideToolbar?.cancel();
    setState(() => toolbar = true);
    hideToolbar = Timer(const Duration(seconds: 8), () {
      if (mounted &&
          !busy &&
          !wheel.isAnimating &&
          previousSnapshot?.sessionMode == 'Running' &&
          previousSnapshot?.pendingDrawId == null) {
        setState(() => toolbar = false);
      }
    });
  }

  PresentationSnapshot? previousSnapshot;
  Future<void> spin(
    PresentationCommands controller,
    PresentationSnapshot snapshot,
  ) async {
    final recovering = controller.hasUnresolvedDraw;
    final result = await controller.spin();
    if (!mounted || result.acknowledged || celebrated == result.id) return;
    celebrated = result.id;
    if (!recovering &&
        !snapshot.options.reducedMotion &&
        !MediaQuery.disableAnimationsOf(context)) {
      wheel.forward(from: 0);
    }
    if (!recovering && snapshot.options.sound) {
      try {
        await MediaHostApi().celebrate(snapshot.audio / 100);
      } catch (_) {
        if (mounted) {
          message = 'Sound unavailable. The result is saved and visible.';
        }
      }
    }
  }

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
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          final controller = commands;
          if (controller != null && !busy) confirmStop(controller);
        },
      },
      child: Focus(
        // Receive Escape before touch users focus a button; add no Tab stop.
        autofocus: true,
        skipTraversal: true,
        child: Scaffold(
          body: SafeArea(
            child: ref
                .watch(applicationDatabaseProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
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
    previousSnapshot = snapshot;
    if (!running) {
      hideToolbar?.cancel();
      wheel.stop();
    } else if (!wheel.isAnimating && wheel.value > 0 && wheel.value < 1) {
      wheel.forward();
    }
    final resumable =
        snapshot?.sessionMode == 'Paused' ||
        snapshot?.sessionMode == 'Recovery';
    return PopScope(
      canPop: controller == null && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && controller != null && !busy) confirmStop(controller);
      },
      child: Listener(
        onPointerDown: (event) {
          pointers[event.pointer] = event.position;
          if (pointers.length == 1) pull = 0;
        },
        onPointerMove: (event) {
          if (pointers.length >= 3) {
            pull += event.delta.dy;
            if (pull > 48) {
              showControls();
              pull = 0;
            }
          }
        },
        onPointerUp: (event) => pointers.remove(event.pointer),
        onPointerCancel: (event) => pointers.remove(event.pointer),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (event) {
                  if (event.delta.dy > 0) showControls();
                },
                child: const Tooltip(
                  message: 'Pull down for controls',
                  child: SizedBox(
                    height: 24,
                    width: 96,
                    child: Icon(Icons.expand_more),
                  ),
                ),
              ),
            ),
            if (db != null && sessionId != null && snapshot != null)
              MediaSurface(
                key: ValueKey('$sessionId:${identityHashCode(db)}'),
                db: db,
                runId: widget.runId,
                sessionId: sessionId,
                entries: snapshot.media,
                options: snapshot.options,
                paused: !running,
                revealing: busy || snapshot.pendingDrawId != null,
                celebration: backgroundCelebration,
              ),
            Padding(
              padding: const EdgeInsets.only(top: 64),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: _RafflePanel(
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
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    shadows: _raffleTextShadows,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                            if (snapshot.options.counterCorner.startsWith(
                              'top',
                            ))
                              counter(snapshot),
                            if (snapshot.pendingTicket case final ticket?) ...[
                              Text(
                                celebrated == snapshot.pendingDrawId
                                    ? 'Winning ticket'
                                    : 'Recovered or pending result',
                              ),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final scale = MediaQuery.textScalerOf(context)
                                      .scale(1);
                                  final font =
                                      (constraints.maxWidth /
                                              ('$ticket'.length * .65 * scale))
                                          .clamp(24.0, 80.0);
                                  return Semantics(
                                    container: true,
                                    liveRegion: true,
                                    label: 'Winning ticket $ticket',
                                    excludeSemantics: true,
                                    child: Text(
                                      '$ticket',
                                      style: TextStyle(
                                        fontSize: font,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  );
                                },
                              ),
                            ],
                            if (snapshot.pendingDrawId == null &&
                                snapshot.drawCount >= snapshot.prizeCount)
                              const Text('Complete'),
                            AnimatedBuilder(
                              animation: wheel,
                              builder: (_, _) => RaffleWheel(
                                turns:
                                    Curves.easeOutCubic.transform(wheel.value) *
                                    4,
                              ),
                            ),
                            if (snapshot.options.counterCorner.startsWith(
                              'bottom',
                            ))
                              counter(snapshot),
                            if (message != null) Text(message!),
                            if (controller != null) ...[
                              if (controller.hasUnresolvedDraw)
                                FilledButton(
                                  onPressed: busy
                                      ? null
                                      : () => perform(() async {
                                          await spin(controller, snapshot);
                                        }),
                                  child: const Text('Retry draw'),
                                )
                              else if (running &&
                                  snapshot.pendingDrawId != null)
                                FilledButton(
                                  onPressed: busy
                                      ? null
                                      : () => perform(() async {
                                          await controller.acknowledge();
                                          backgroundCelebration++;
                                        }),
                                  child: const Text('Acknowledge result'),
                                )
                              else if (running)
                                FilledButton(
                                  onPressed:
                                      busy ||
                                          snapshot.drawCount >=
                                              snapshot.prizeCount
                                      ? null
                                      : () => perform(() async {
                                          await spin(controller, snapshot);
                                        }),
                                  child: const Text('Spin'),
                                ),
                              if (running && toolbar)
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
                              if (toolbar || resumable)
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
                                onPressed: busy
                                    ? null
                                    : () => context.go('/play'),
                                child: const Text('Back to Play'),
                              ),
                            ],
                          ],
                          if (snapshot == null)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => context.go('/play'),
                              child: const Text('Back to Play'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 8,
              child: Card(
                child: TextButton(
                  onPressed: showControls,
                  child: const Text('Controls'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget counter(PresentationSnapshot snapshot) => Align(
    alignment: snapshot.options.counterCorner.endsWith('Left')
        ? Alignment.centerLeft
        : Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        'Prizes remaining: ${snapshot.prizeCount - snapshot.drawCount}\nDraws: ${snapshot.drawCount} of ${snapshot.prizeCount}',
        textAlign: TextAlign.start,
      ),
    ),
  );
}

const _raffleTextShadows = [
  Shadow(color: Colors.black, blurRadius: 3, offset: Offset(0, 1)),
  Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, -1)),
];

/// Keeps the scene visible while retaining readable, scrollable raffle controls.
class _RafflePanel extends StatelessWidget {
  const _RafflePanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          bodyColor: Colors.white,
          displayColor: Colors.white,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            textStyle: theme.textTheme.labelLarge?.copyWith(
              shadows: _raffleTextShadows,
            ),
          ),
        ),
      ),
      child: Card(
        color: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Colors.white,
            shadows: _raffleTextShadows,
          ),
          child: child,
        ),
      ),
    );
  }
}
