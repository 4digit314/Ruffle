import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/app/storage_bootstrap_gate.dart';
import 'package:ruffle/core/authorization.dart';

class Allowed implements AdminAuthorization {
  @override
  bool get isAuthorized => true;
}

void main() {
  testWidgets('admin deep link is denied by default', (tester) async {
    final container = ProviderContainer(
      overrides: [storageBootstrapProvider.overrideWith((ref) async {})],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    router.go('/events/new');
    await tester.pumpAndSettle();
    expect(find.text('Admin access unavailable'), findsOneWidget);
  });
  testWidgets('authorization contract can be replaced', (tester) async {
    final container = ProviderContainer(
      overrides: [
        storageBootstrapProvider.overrideWith((ref) async {}),
        adminAuthorizationProvider.overrideWithValue(Allowed()),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    router.go('/events');
    await tester.pumpAndSettle();
    expect(find.text('Events'), findsWidgets);
    expect(find.text('Admin access unavailable'), findsNothing);
  });
  test('only local known admin destinations can be restored', () {
    expect(safeAdminDestination('/events/123/edit'), '/events/123/edit');
    expect(safeAdminDestination('/settings/media'), '/settings/media');
    for (final value in [
      'https://evil.test/events',
      '//evil.test/events',
      '/events?save=1',
      '/events/123/delete',
      '/play',
    ]) {
      expect(safeAdminDestination(value), isNull);
    }
  });
  testWidgets('unlock restores the safe admin destination', (tester) async {
    final state = StateProvider<bool>((ref) => false);
    final container = ProviderContainer(
      overrides: [
        storageBootstrapProvider.overrideWith((ref) async {}),
        adminAuthorizationProvider.overrideWith(
          (ref) =>
              ref.watch(state) ? Allowed() : const LockedAdminAuthorization(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    router.go('/events/123/edit');
    await tester.pumpAndSettle();
    expect(find.text('Admin access unavailable'), findsOneWidget);
    container.read(state.notifier).state = true;
    await tester.pumpAndSettle();
    expect(find.text('Edit event'), findsOneWidget);
  });
  testWidgets('unsafe return destination falls back home', (tester) async {
    final container = ProviderContainer(
      overrides: [
        storageBootstrapProvider.overrideWith((ref) async {}),
        adminAuthorizationProvider.overrideWithValue(Allowed()),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    router.go('/admin-locked?returnTo=https%3A%2F%2Fevil.test');
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsWidgets);
  });
  testWidgets('selecting a drawer destination closes the drawer', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageBootstrapProvider.overrideWith((ref) async {})],
        child: const RuffleApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play').last);
    await tester.pumpAndSettle();
    expect(
      tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
      isFalse,
    );
    expect(
      find.text('Events today and existing raffle sessions'),
      findsOneWidget,
    );
  });
  testWidgets('presentation is outside navigation shell', (tester) async {
    final container = ProviderContainer(
      overrides: [storageBootstrapProvider.overrideWith((ref) async {})],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    router.go('/presentation/test');
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsNothing);
  });
}
