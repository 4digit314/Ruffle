import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';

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
      uri.path == '/settings') {
    return uri.path;
  }
  if (parts.length == 2 && parts[0] == 'events' && parts[1].isNotEmpty) {
    return uri.path;
  }
  if (parts.length == 3 &&
      parts[0] == 'events' &&
      parts[1].isNotEmpty &&
      parts[2] == 'edit') {
    return uri.path;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(adminAuthorizationProvider, (_, _) => refresh.value++);
  final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final destination = safeAdminDestination(state.uri.path);
      final authorized = ref.read(adminAuthorizationProvider).isAuthorized;
      if (destination != null && !authorized) {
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
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/', redirect: (_, _) => '/home'),
          GoRoute(
            path: '/home',
            builder: (_, _) => const PlaceholderPage('Home'),
          ),
          GoRoute(
            path: '/play',
            builder: (_, _) => const PlaceholderPage('Play'),
          ),
          GoRoute(
            path: '/play/:id/prepare',
            builder: (_, _) => const PlaceholderPage('Prepare'),
          ),
          GoRoute(
            path: '/register/:id',
            builder: (_, _) => const PlaceholderPage('Register'),
          ),
          GoRoute(
            path: '/results/:runId',
            builder: (_, _) => const PlaceholderPage('Results'),
          ),
          GoRoute(
            path: '/events',
            builder: (_, _) => const PlaceholderPage('Events'),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, _) => const PlaceholderPage('New event'),
              ),
              GoRoute(
                path: ':id',
                builder: (_, _) => const PlaceholderPage('Event detail'),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, _) => const PlaceholderPage('Edit event'),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/settings',
            builder: (_, _) => const PlaceholderPage('Settings'),
          ),
          GoRoute(
            path: '/admin-locked',
            builder: (_, _) =>
                const PlaceholderPage('Admin access unavailable'),
          ),
        ],
      ),
      GoRoute(
        path: '/presentation/:runId',
        builder: (_, _) => const Scaffold(
          body: SafeArea(
            child: Center(child: Text('Presentation is not available yet.')),
          ),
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

class AppShell extends StatelessWidget {
  const AppShell({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    Widget navigation({VoidCallback? closeDrawer}) => ListView(
      shrinkWrap: true,
      children: [
        for (final item in [
          ('Home', '/home'),
          ('Play', '/play'),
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
          appBar: AppBar(title: const Text('Ruffle')),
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
