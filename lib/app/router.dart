import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authorization = ref.watch(adminAuthorizationProvider);
  final router = GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final path = state.uri.path;
      final admin =
          path == '/events' ||
          path.startsWith('/events/') ||
          path == '/settings' ||
          path.startsWith('/settings/');
      if (admin && !authorization.isAuthorized) return '/admin-locked';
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
            path: '/events',
            builder: (_, _) => const PlaceholderPage('Events'),
            routes: [
              GoRoute(
                path: ':rest',
                builder: (_, _) => const PlaceholderPage('Events'),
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
  ref.onDispose(router.dispose);
  return router;
});

class AppShell extends StatelessWidget {
  const AppShell({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    Widget navigation() => ListView(
      shrinkWrap: true,
      children: [
        for (final item in [
          ('Home', '/home'),
          ('Play', '/play'),
          ('Events', '/events'),
          ('Settings', '/settings'),
        ])
          ListTile(title: Text(item.$1), onTap: () => context.go(item.$2)),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        return Scaffold(
          appBar: AppBar(title: const Text('Ruffle')),
          drawer: wide ? null : Drawer(child: SafeArea(child: navigation())),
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
