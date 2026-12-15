import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/database_provider.dart';
import '../../../app/providers.dart';
import '../application/guest_service.dart';

String newGuestRequestId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Displays only a generic confirmation, including after process restart.
class GuestConfirmationGate extends ConsumerStatefulWidget {
  const GuestConfirmationGate({
    required this.child,
    this.onAcknowledged,
    super.key,
  });
  final Widget child;
  final void Function(String token)? onAcknowledged;
  @override
  ConsumerState<GuestConfirmationGate> createState() =>
      _GuestConfirmationGateState();
}

class _GuestConfirmationGateState extends ConsumerState<GuestConfirmationGate> {
  Future<String?>? pending;
  int? revision;
  bool busy = false;
  String? error;
  @override
  Widget build(BuildContext context) => ref
      .watch(applicationDatabaseProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Registration is unavailable.')),
        data: (db) {
          final current = ref.watch(registrationConfirmationRevisionProvider);
          if (pending == null || revision != current) {
            revision = current;
            pending = db.guests.pendingConfirmation();
          }
          return FutureBuilder<String?>(
            future: pending,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text('Registration is unavailable.'),
                );
              }
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final token = snapshot.data;
              if (token == null) return widget.child;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('A guest entry was saved.'),
                      const Text(
                        'Continue when you have seen this confirmation.',
                      ),
                      if (error != null) Text(error!),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setState(() {
                                  busy = true;
                                  error = null;
                                });
                                try {
                                  await db.guests.acknowledgeConfirmation(
                                    token,
                                  );
                                  if (!mounted) return;
                                  if (ref
                                          .read(registrationPendingProvider)
                                          ?.token ==
                                      token) {
                                    ref
                                            .read(
                                              registrationPendingProvider
                                                  .notifier,
                                            )
                                            .state =
                                        null;
                                  }
                                  widget.onAcknowledged?.call(token);
                                  ref
                                      .read(
                                        registrationConfirmationRevisionProvider
                                            .notifier,
                                      )
                                      .state++;
                                } catch (_) {
                                  if (mounted) {
                                    setState(
                                      () => error =
                                          'Unable to continue. Try again.',
                                    );
                                  }
                                } finally {
                                  if (mounted) setState(() => busy = false);
                                }
                              },
                        child: const Text('Continue'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
}

class RegistrationEvents extends ConsumerStatefulWidget {
  const RegistrationEvents({super.key});
  @override
  ConsumerState<RegistrationEvents> createState() => _RegistrationEventsState();
}

class _RegistrationEventsState extends ConsumerState<RegistrationEvents> {
  int page = 0;
  @override
  Widget build(BuildContext context) => GuestConfirmationGate(
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Register guests',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        ref
            .watch(applicationDatabaseProvider)
            .when(
              loading: () => const CircularProgressIndicator(),
              error: (_, _) => const Text('Registration is unavailable.'),
              data: (db) => FutureBuilder(
                future: db.guests.listEvents(offset: page * 50),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Events are unavailable.');
                  }
                  if (!snapshot.hasData) {
                    return const CircularProgressIndicator();
                  }
                  final events = snapshot.data!;
                  return Column(
                    children: [
                      if (events.isEmpty)
                        const Text('No open events on this page.'),
                      for (final event in events)
                        ListTile(
                          title: Text(event.name),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.go(
                            '/register/${Uri.encodeComponent(event.id)}',
                          ),
                        ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: page == 0
                                ? null
                                : () => setState(() => page--),
                            child: const Text('Previous'),
                          ),
                          TextButton(
                            onPressed: events.length < 50
                                ? null
                                : () => setState(() => page++),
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
    ),
  );
}

class RegistrationPage extends ConsumerStatefulWidget {
  const RegistrationPage({required this.eventId, super.key});
  final String eventId;
  @override
  ConsumerState<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends ConsumerState<RegistrationPage> {
  final name = TextEditingController();
  Future<RegistrationSummary>? summary;
  String? token, pendingName, notice;
  bool busy = false, uncertain = false;

  @override
  void initState() {
    super.initState();
    final pending = ref.read(registrationPendingProvider);
    if (pending != null && pending.eventId == widget.eventId) {
      token = pending.token;
      pendingName = pending.name;
      name.text = pending.name;
      uncertain = true;
      notice = 'The outcome is unknown. Retry this entry before continuing.';
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final db = await ref.read(applicationDatabaseProvider.future);
    if (!mounted) return;
    final value = pendingName ?? name.text;
    token ??= newGuestRequestId();
    ref.read(registrationPendingProvider.notifier).state = (
      eventId: widget.eventId,
      name: value,
      token: token!,
    );
    pendingName ??= value;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      await db.guests.append(widget.eventId, value, token!);
      if (!mounted) return;
      setState(() {
        ref.read(registrationPendingProvider.notifier).state = null;
        ref.read(registrationConfirmationRevisionProvider.notifier).state++;
        token = null;
        pendingName = null;
        uncertain = false;
        name.clear();
        notice = 'Guest added.';
        summary = db.guests.summary(widget.eventId);
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        ref.read(registrationPendingProvider.notifier).state = null;
        token = null;
        pendingName = null;
        uncertain = false;
        notice = error.message;
      });
    } on GuestException catch (error) {
      if (!mounted) return;
      setState(() {
        ref.read(registrationPendingProvider.notifier).state = null;
        token = null;
        pendingName = null;
        uncertain = false;
        notice = switch (error.failure) {
          GuestFailure.capacity => 'This event is full.',
          GuestFailure.closed => 'This event is closed.',
          GuestFailure.locked => 'Registration is locked.',
          GuestFailure.archived => 'This event is archived.',
          GuestFailure.conflict =>
            'This request conflicts with an earlier entry.',
          GuestFailure.pending => 'A previous entry is awaiting confirmation.',
          _ => 'Registration is unavailable.',
        };
        summary = db.guests.summary(widget.eventId);
        if (error.failure == GuestFailure.pending) {
          ref.read(registrationConfirmationRevisionProvider.notifier).state++;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        uncertain = true;
        notice = 'The outcome is unknown. Retry this entry before continuing.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => GuestConfirmationGate(
    onAcknowledged: (acknowledged) {
      if (token == acknowledged) {
        setState(() {
          token = null;
          pendingName = null;
          uncertain = false;
          name.clear();
          notice = null;
        });
      }
    },
    child: ref
        .watch(applicationDatabaseProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('Registration is unavailable.')),
          data: (db) {
            summary ??= db.guests.summary(widget.eventId);
            return FutureBuilder(
              future: summary,
              builder: (context, snapshot) {
                if (snapshot.hasError && !uncertain) {
                  return const Center(
                    child: Text('Registration is unavailable for this event.'),
                  );
                }
                if (!snapshot.hasData && !uncertain) {
                  return const Center(child: CircularProgressIndicator());
                }
                final info = snapshot.data;
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(
                      info?.name ?? 'Register guest',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (info != null)
                      Text(
                        '${info.remaining} ${info.remaining == 1 ? 'place' : 'places'} remaining',
                      ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: name,
                      enabled: !busy && !uncertain,
                      maxLength: 128,
                      decoration: const InputDecoration(
                        labelText: 'Guest name',
                      ),
                    ),
                    if (notice != null) Text(notice!),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton(
                        onPressed: busy || (!uncertain && info?.remaining == 0)
                            ? null
                            : submit,
                        child: Text(uncertain ? 'Retry entry' : 'Add guest'),
                      ),
                    ),
                    TextButton(
                      onPressed: busy || uncertain
                          ? null
                          : () => context.go('/register'),
                      child: const Text('Done'),
                    ),
                  ],
                );
              },
            );
          },
        ),
  );
}
