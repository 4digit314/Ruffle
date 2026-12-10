import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/features/registration/presentation/registration.dart';

void main() {
  testWidgets('pending registration prevents shell and back navigation', (
    tester,
  ) async {
    final db = Completer<ApplicationDatabase>();
    final container = ProviderContainer(
      overrides: [applicationDatabaseProvider.overrideWith((ref) => db.future)],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/register/event');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RegistrationPage), findsOneWidget);
    container.read(registrationPendingProvider.notifier).state = (
      eventId: 'event',
      name: 'Synthetic',
      token: 'token',
    );
    router.go('/home');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RegistrationPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RegistrationPage), findsOneWidget);
    container.read(registrationPendingProvider.notifier).state = null;
    router.go('/home');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RegistrationPage), findsNothing);
  });
  testWidgets('pending request survives registration screen replacement', (
    tester,
  ) async {
    final db = Completer<ApplicationDatabase>();
    final container = ProviderContainer(
      overrides: [applicationDatabaseProvider.overrideWith((ref) => db.future)],
    );
    addTearDown(container.dispose);
    container.read(registrationPendingProvider.notifier).state = (
      eventId: 'event',
      name: 'Synthetic',
      token: 'stable-token',
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RegistrationPage(eventId: 'event')),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RegistrationPage(eventId: 'event')),
      ),
    );
    await tester.pump();
    expect(container.read(registrationPendingProvider)?.token, 'stable-token');
    expect(container.read(registrationPendingProvider)?.name, 'Synthetic');
  });
}
