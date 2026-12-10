import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/events/presentation/event_editor.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/core/authorization.dart';

class _Authorized implements AdminAuthorization {
  @override
  bool get isAuthorized => true;
}

void main() {
  testWidgets(
    'editor offers both DST offsets and converts ticket count to range',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: EventEditor())),
        ),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Date (YYYY-MM-DD)'),
        '2026-10-25',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Start time (HH:mm)'),
        '01:30',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'IANA time zone, e.g. Europe/London',
        ),
        'Europe/London',
      );
      await tester.pump();
      expect(find.text('Choose occurrence (UTC offset)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'First ticket number'),
        '101',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ticket count'),
        '100',
      );
      await tester.pump();
      expect(find.text('101–200 · 100 eligible tickets'), findsOneWidget);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(find.text('101-200'), findsOneWidget);
    },
  );
  testWidgets('navigation asks before discarding an edited draft', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [adminAuthorizationProvider.overrideWithValue(_Authorized())],
    );
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/events/new');
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Event name'),
      'Draft',
    );
    tester.view.physicalSize = const Size(600, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1000, 600);
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);
    container.read(eventSaveInProgressProvider.notifier).state = true;
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Discard unsaved changes?'), findsNothing);
    container.read(eventSaveInProgressProvider.notifier).state = false;
    router.go('/home');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsWidgets);
  });
  testWidgets('switching incompatible ranges clears stale count inputs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: EventEditor())),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'First ticket number'),
      '1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ticket count'),
      '10',
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ranges, one start-end per line'),
      '101-200\n301-350',
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch'));
    await tester.pumpAndSettle();
    final start = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'First ticket number'),
    );
    final count = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Ticket count'),
    );
    expect(start.controller!.text, isEmpty);
    expect(count.controller!.text, isEmpty);
  });
}
