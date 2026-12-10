import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/app/storage_bootstrap_gate.dart';
import 'package:ruffle/security/admin_session.dart';

class Credential implements DeviceCredential {
  Completer<CredentialResult>? pending;
  @override
  Future<CredentialResult> authenticate() =>
      (pending = Completer<CredentialResult>()).future;
}

void main() {
  testWidgets(
    'unlock restores destination and entering Play locks the session',
    (tester) async {
      final credential = Credential();
      final container = ProviderContainer(
        overrides: [
          storageBootstrapProvider.overrideWith((ref) async {}),
          adminSessionProvider.overrideWith((ref) => AdminSession(credential)),
        ],
      );
      addTearDown(container.dispose);
      final router = container.read(routerProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RuffleApp(),
        ),
      );
      router.go('/events/new');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unlock admin'));
      await tester.pump();
      credential.pending!.complete(CredentialResult.success);
      await tester.pumpAndSettle();
      expect(find.text('New event'), findsWidgets);
      expect(container.read(adminSessionProvider).isAuthorized, isTrue);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Event name'),
        'Unsaved',
      );
      await tester.tap(find.byTooltip('Lock admin'));
      await tester.pumpAndSettle();
      expect(container.read(adminSessionProvider).isAuthorized, isFalse);
      expect(find.text('Discard unsaved changes?'), findsNothing);
      expect(find.text('Unsaved'), findsNothing);
      await tester.tap(find.text('Unlock admin'));
      await tester.pump();
      credential.pending!.complete(CredentialResult.success);
      await tester.pumpAndSettle();
      expect(container.read(adminSessionProvider).isAuthorized, isTrue);
      router.go('/play');
      await tester.pumpAndSettle();
      expect(container.read(adminSessionProvider).isAuthorized, isFalse);
    },
  );

  testWidgets('background invalidates an outstanding authentication', (
    tester,
  ) async {
    final credential = Credential();
    final container = ProviderContainer(
      overrides: [
        storageBootstrapProvider.overrideWith((ref) async {}),
        adminSessionProvider.overrideWith((ref) => AdminSession(credential)),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    router.go('/events');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock admin'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    credential.pending!.complete(CredentialResult.success);
    await tester.pump();
    expect(container.read(adminSessionProvider).isAuthorized, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });
  testWidgets(
    'fresh authentication conceals admin content and cancellation locks route',
    (tester) async {
      final credential = Credential();
      final container = ProviderContainer(
        overrides: [
          storageBootstrapProvider.overrideWith((ref) async {}),
          adminSessionProvider.overrideWith((ref) => AdminSession(credential)),
        ],
      );
      addTearDown(container.dispose);
      final router = container.read(routerProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RuffleApp(),
        ),
      );
      router.go('/events/new');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unlock admin'));
      await tester.pump();
      credential.pending!.complete(CredentialResult.success);
      await tester.pumpAndSettle();
      final session = container.read(adminSessionProvider);
      final pending = session.authenticate();
      await tester.pumpAndSettle();
      expect(find.text('Confirm admin access'), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, '/events/new');
      credential.pending!.complete(CredentialResult.cancelled);
      await pending;
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/admin-locked');
    },
  );
}
