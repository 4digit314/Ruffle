import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/database_provider.dart';
import '../../../app/providers.dart';
import 'registration.dart';

import 'package:flutter/services.dart' show KeyDownEvent;

import '../application/guest_service.dart';

class GuestRoster extends ConsumerStatefulWidget {
  const GuestRoster({required this.eventId, super.key});
  final String eventId;
  @override
  ConsumerState<GuestRoster> createState() => _GuestRosterState();
}

class _GuestRosterState extends ConsumerState<GuestRoster> {
  int page = 0;
  Future<List<({String id, String name, int updatedAt})>>? entries;
  String? notice;
  bool busy = false;
  Future<void> Function()? retry;

  Future<void> change(
    GuestService service,
    ({String id, String name, int updatedAt}) guest, {
    required bool remove,
  }) async {
    final controller = TextEditingController(text: guest.name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final authorized = ref.watch(adminSessionProvider).isAuthorized;
          if (!authorized) {
            return AlertDialog(
              content: const Text('Admin access locked.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            );
          }
          return Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) {
                ref.read(adminSessionProvider).recordAdminActivity();
              }
              return KeyEventResult.ignored;
            },
            child: Listener(
              onPointerDown: (_) =>
                  ref.read(adminSessionProvider).recordAdminActivity(),
              child: AlertDialog(
                title: Text(remove ? 'Remove guest?' : 'Correct guest name'),
                content: remove
                    ? Text('Remove ${guest.name} from this event?')
                    : TextField(
                        controller: controller,
                        autofocus: true,
                        maxLength: 128,
                        decoration: const InputDecoration(
                          labelText: 'Guest name',
                        ),
                      ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () =>
                        Navigator.pop(context, remove ? '' : controller.text),
                    child: Text(remove ? 'Remove' : 'Save'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final requestId = newGuestRequestId();
    Future<void> apply() async {
      setState(() {
        busy = true;
        notice = null;
      });
      try {
        await service.correct(
          widget.eventId,
          guest.id,
          expectedName: guest.name,
          expectedUpdatedAt: guest.updatedAt,
          requestId: requestId,
          name: remove ? null : result,
        );
        if (mounted) {
          setState(() {
            entries = null;
            retry = null;
            notice = remove ? 'Guest removed.' : 'Guest updated.';
          });
        }
      } on FormatException catch (error) {
        if (mounted) {
          setState(() {
            retry = null;
            notice = error.message;
          });
        }
      } on GuestException catch (error) {
        if (mounted) {
          setState(() {
            retry = null;
            entries = null;
            notice = error.failure == GuestFailure.stale
                ? 'This entry changed. Review it and try again.'
                : 'This entry can no longer be changed.';
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            retry = apply;
            notice = 'The outcome is unknown. Retry this correction.';
          });
        }
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }

    await apply();
  }

  @override
  Widget build(BuildContext context) =>
      !ref.watch(adminSessionProvider).isAuthorized
      ? const Center(child: Text('Admin access locked.'))
      : ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Guest roster',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (notice != null) Text(notice!),
            if (retry != null)
              TextButton(
                onPressed: busy ? null : retry,
                child: const Text('Retry correction'),
              ),
            ref
                .watch(applicationDatabaseProvider)
                .when(
                  loading: () => const CircularProgressIndicator(),
                  error: (_, _) => const Text('Roster unavailable.'),
                  data: (db) {
                    entries ??= db.guests.roster(
                      widget.eventId,
                      offset: page * 50,
                    );
                    return FutureBuilder(
                      future: entries,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Text(
                            'Roster unavailable. Unlock admin and try again.',
                          );
                        }
                        if (!snapshot.hasData) {
                          return const CircularProgressIndicator();
                        }
                        final rows = snapshot.data!;
                        return Column(
                          children: [
                            if (rows.isEmpty)
                              const Text('No guests on this page.'),
                            for (final guest in rows)
                              ListTile(
                                title: Text(guest.name),
                                trailing: Wrap(
                                  children: [
                                    IconButton(
                                      tooltip: 'Correct name',
                                      onPressed: busy || retry != null
                                          ? null
                                          : () => change(
                                              db.guests,
                                              guest,
                                              remove: false,
                                            ),
                                      icon: const Icon(Icons.edit),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove guest',
                                      onPressed: busy || retry != null
                                          ? null
                                          : () => change(
                                              db.guests,
                                              guest,
                                              remove: true,
                                            ),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ),
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: busy || page == 0
                                      ? null
                                      : () => setState(() {
                                          page--;
                                          entries = null;
                                        }),
                                  child: const Text('Previous'),
                                ),
                                TextButton(
                                  onPressed: busy || rows.length < 50
                                      ? null
                                      : () => setState(() {
                                          page++;
                                          entries = null;
                                        }),
                                  child: const Text('Next'),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
          ],
        );
}
