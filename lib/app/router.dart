import 'package:material_ui/material_ui.dart';

import '../features/media/presentation/media_library_screen.dart';
import '../features/media/presentation/media_assignments_screen.dart';

import 'package:flutter/services.dart' show KeyDownEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';
import '../features/events/presentation/event_editor.dart';
import '../features/events/presentation/event_editor_list.dart';
import '../features/events/presentation/event_detail.dart';
import '../features/registration/presentation/registration.dart';
import '../features/registration/presentation/guest_roster.dart';
import '../features/raffle/presentation/play.dart';
import '../features/raffle/presentation/home_screen.dart';
import '../features/raffle/presentation/presentation_settings.dart';
import '../features/raffle/presentation/presentation_screen.dart';
import '../features/raffle/presentation/results_screen.dart';

// Only known admin routes can be restored after authentication. Query strings,
// fragments, authorities and unrelated paths are never accepted as destinations.
String? safeAdminDestination(String? value) {
  if (value == null) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.path != value) {
    return null;
  }
  final parts = uri.pathSegments;
  if (uri.path == '/events' ||
      uri.path == '/events/new' ||
      uri.path == '/settings' ||
      uri.path == '/settings/assignments' ||
      uri.path == '/settings/media') {
    return uri.path;
  }
  if (parts.length == 2 && parts[0] == 'events' && parts[1].isNotEmpty) {
    return uri.path;
  }
  if (parts.length == 3 &&
      parts[0] == 'events' &&
      parts[1].isNotEmpty &&
      {'edit', 'guests', 'clone', 'media', 'settings'}.contains(parts[2])) {
    return uri.path;
  }
  return null;
}

/// Keep existing state during credential prompts without displaying admin data.
class AdminProtectedSurface extends ConsumerWidget {
  const AdminProtectedSurface({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authorized = ref.watch(adminSessionProvider).isAuthorized;
    return Stack(
      children: [
        AbsorbPointer(
          absorbing: !authorized,
          child: ExcludeSemantics(excluding: !authorized, child: child),
        ),
        if (!authorized)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: const Center(child: Text('Confirm admin access')),
            ),
          ),
      ],
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  Future<bool> confirmDiscard(BuildContext context, GoRouterState state) async {
    if (!ref.read(adminAuthorizationProvider).isAuthorized) {
      ref.read(eventDraftDirtyProvider.notifier).state = false;
      ref.read(eventSaveInProgressProvider.notifier).state = false;
      return true;
    }
    if (ref.read(eventSaveInProgressProvider)) {
      return false;
    }
    if (!ref.read(eventDraftDirtyProvider)) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Discard unsaved changes?'),
        content: const Text(
          'This draft is only kept while the editor is open.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true) {
      ref.read(eventDraftDirtyProvider.notifier).state = false;
    }
    return discard == true;
  }

  final refresh = ValueNotifier<int>(0);
  ref.listen(adminAuthorizationProvider, (_, _) => refresh.value++);
  ref.listen(adminSessionProvider, (_, _) => refresh.value++);
  ref.listen(registrationPendingProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final pending = ref.read(registrationPendingProvider);
      if (pending != null) {
        final destination = '/register/${Uri.encodeComponent(pending.eventId)}';
        if (state.uri.path != destination) return destination;
      }
      if (state.uri.path == '/play' ||
          state.uri.path.startsWith('/play/') ||
          state.uri.path.startsWith('/presentation/')) {
        ref.read(adminSessionProvider).lock();
      }
      final destination = safeAdminDestination(state.uri.path);
      final authorized = ref.read(adminAuthorizationProvider).isAuthorized;
      if (destination != null &&
          !authorized &&
          !ref.read(adminSessionProvider).isAuthenticating) {
        return Uri(
          path: '/admin-locked',
          queryParameters: {'returnTo': destination},
        ).toString();
      }
      if (state.uri.path == '/admin-locked' && authorized) {
        return safeAdminDestination(state.uri.queryParameters['returnTo']) ??
            '/home';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          final isAdminPage = safeAdminDestination(state.uri.path) != null;
          return AppShell(
            child: isAdminPage
                ? AdminProtectedSurface(
                    child: Focus(
                      canRequestFocus: false,
                      onKeyEvent: (_, event) {
                        if (event is KeyDownEvent) {
                          ref.read(adminSessionProvider).recordAdminActivity();
                        }
                        return KeyEventResult.ignored;
                      },
                      child: Listener(
                        onPointerDown: (_) => ref
                            .read(adminSessionProvider)
                            .recordAdminActivity(),
                        child: child,
                      ),
                    ),
                  )
                : child,
          );
        },
        routes: [
          GoRoute(path: '/', redirect: (_, _) => '/home'),
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(path: '/play', builder: (_, _) => const PlayEvents()),
          GoRoute(
            path: '/play/:id/prepare',
            builder: (_, state) => PlayPreparationLoader(
              key: ValueKey(state.pathParameters['id']),
              eventId: state.pathParameters['id']!,
            ),
          ),
          GoRoute(
            path: '/register',
            builder: (_, _) => const RegistrationEvents(),
          ),
          GoRoute(
            path: '/register/:id',
            onExit: (_, _) => ref.read(registrationPendingProvider) == null,
            builder: (_, state) => RegistrationPage(
              key: ValueKey(state.pathParameters['id']),
              eventId: state.pathParameters['id']!,
            ),
          ),
          GoRoute(
            path: '/results/:runId',
            builder: (_, state) => ResultsScreen(
              key: ValueKey(state.pathParameters['runId']),
              runId: state.pathParameters['runId']!,
            ),
          ),
          GoRoute(
            path: '/events',
            builder: (_, _) => const EventEditorList(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, _) => const EventEditor(),
                onExit: confirmDiscard,
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => EventDetailPage(
                  key: ValueKey(state.pathParameters['id']),
                  id: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'guests',
                    builder: (_, state) => GuestRoster(
                      key: ValueKey(state.pathParameters['id']),
                      eventId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'media',
                    builder: (_, state) => MediaAssignmentsScreen(
                      eventId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (_, state) => PresentationSettings(
                      eventId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'clone',
                    builder: (_, state) => EventEditor(
                      key: ValueKey('clone-${state.pathParameters['id']}'),
                      cloneSource: state.pathParameters['id'],
                    ),
                    onExit: confirmDiscard,
                  ),
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => EventEditor(
                      key: ValueKey(state.pathParameters['id']),
                      eventId: state.pathParameters['id'],
                    ),
                    onExit: confirmDiscard,
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/settings/media',
            builder: (_, _) => const MediaLibraryScreen(),
          ),
          GoRoute(
            path: '/settings/assignments',
            builder: (_, _) => const MediaAssignmentsScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, _) => const PresentationSettings(),
          ),
          GoRoute(
            path: '/admin-locked',
            builder: (_, _) => const AdminLockedPage(),
          ),
        ],
      ),
      GoRoute(
        path: '/presentation/:runId',
        builder: (_, state) => PresentationScreen(
          key: ValueKey(state.pathParameters['runId']),
          runId: state.pathParameters['runId']!,
        ),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class AppShell extends ConsumerWidget {
  const AppShell({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget navigation({VoidCallback? closeDrawer}) => ListView(
      shrinkWrap: true,
      children: [
        for (final item in [
          ('Home', '/home'),
          ('Play', '/play'),
          ('Register guests', '/register'),
          ('Events', '/events'),
          ('Settings', '/settings'),
        ])
          ListTile(
            title: Text(item.$1),
            onTap: () {
              closeDrawer?.call();
              context.go(item.$2);
            },
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ruffle'),
            actions: [
              if (ref.watch(adminAuthorizationProvider).isAuthorized)
                IconButton(
                  tooltip: 'Lock admin',
                  onPressed: () => ref.read(adminSessionProvider).lock(),
                  icon: const Icon(Icons.lock_outline),
                ),
            ],
          ),
          drawer: wide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: Builder(
                      builder: (drawerContext) => navigation(
                        closeDrawer: () =>
                            Scaffold.of(drawerContext).closeDrawer(),
                      ),
                    ),
                  ),
                ),
          body: Row(
            children: [
              if (wide) SizedBox(width: 240, child: navigation()),
              Expanded(child: child),
            ],
          ),
        );
      },
    );
  }
}

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const Text('This feature is not available yet.'),
      ],
    ),
  );
}

class AdminLockedPage extends ConsumerStatefulWidget {
  const AdminLockedPage({super.key});
  @override
  ConsumerState<AdminLockedPage> createState() => _AdminLockedPageState();
}

class _AdminLockedPageState extends ConsumerState<AdminLockedPage> {
  bool busy = false;
  String message = 'Confirm your device credential to continue.';
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Admin access unavailable',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(message),
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  setState(() => busy = true);
                  await ref.read(adminSessionProvider).authenticate();
                  if (mounted) {
                    setState(() {
                      busy = false;
                      message =
                          'Device authentication did not complete. Try again.';
                    });
                  }
                },
          child: const Text('Unlock admin'),
        ),
      ],
    ),
  );
}
