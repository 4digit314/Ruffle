import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/core/authorization.dart';

class Allowed implements AdminAuthorization {
  @override
  bool get isAuthorized => true;
}

void main() {
  testWidgets('admin deep link is denied by default', (tester) async {
    final container = ProviderContainer();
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
      overrides: [adminAuthorizationProvider.overrideWithValue(Allowed())],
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
  testWidgets('presentation is outside navigation shell', (tester) async {
    final container = ProviderContainer();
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
