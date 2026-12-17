import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/events/presentation/event_editor.dart';
import 'package:ruffle/features/events/presentation/event_editor_list.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/core/authorization.dart';

class _Authorized implements AdminAuthorization {
  @override
  bool get isAuthorized => true;
}

void main() {
  for (final size in [const Size(320, 700), const Size(1280, 800)]) {
    testWidgets('calendar and half-hour menu fit 200% text at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const Scaffold(body: EventEditor()),
          ),
        ),
      );
      final date = find.widgetWithText(TextFormField, 'Date (YYYY-MM-DD)');
      await tester.scrollUntilVisible(
        date,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.enterText(date, '2026-10-25');
      container.read(eventDraftDirtyProvider.notifier).state = false;
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Choose event date'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Choose event date'));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(container.read(eventDraftDirtyProvider), isFalse);
      expect(tester.widget<TextFormField>(date).controller!.text, '2026-10-25');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Choose event date'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Choose event date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('26'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(date).controller!.text, '2026-10-26');
      expect(container.read(eventDraftDirtyProvider), isTrue);
      final time = find.widgetWithText(TextFormField, 'Start time (HH:mm)');
      await tester.scrollUntilVisible(
        time,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Choose start time'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Choose start time'));
      await tester.pumpAndSettle();
      final choices = tester
          .widgetList<PopupMenuItem<String>>(find.byType(PopupMenuItem<String>))
          .toList();
      expect(choices.map((item) => item.value).toList(), [
        for (var minute = 0; minute < 1440; minute += 30)
          '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}',
      ]);
      await tester.ensureVisible(find.text('13:30'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('13:30'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(time).controller!.text, '13:30');
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('pagination fits narrow windows at enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: EventEditorPagination(
                page: 0,
                onPrevious: null,
                onNext: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Page 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomRight(find.byType(EventEditorPagination)).dx,
      lessThanOrEqualTo(296),
    );
  });
  testWidgets('changing event route discards and recreates editor state', (
    tester,
  ) async {
    final database = Completer<ApplicationDatabase>();
    final container = ProviderContainer(
      overrides: [
        adminAuthorizationProvider.overrideWithValue(_Authorized()),
        applicationDatabaseProvider.overrideWith((ref) => database.future),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go('/events/a/edit');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final original = tester.state(find.byType(EventEditor));
    container.read(eventDraftDirtyProvider.notifier).state = true;
    router.go('/events/b/edit');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final editor = tester.widget<EventEditor>(find.byType(EventEditor));
    expect(editor.eventId, 'b');
    expect(tester.state(find.byType(EventEditor)), isNot(same(original)));
  });
  testWidgets('blank location saves and saving prevents keyboard edits', (
    tester,
  ) async {
    final database = Completer<ApplicationDatabase>();
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          applicationDatabaseProvider.overrideWith((ref) => database.future),
        ],
        child: const MaterialApp(home: Scaffold(body: EventEditor())),
      ),
    );
    for (final entry in {
      'Event name': 'Original',
      'Organiser': 'Organiser',
      'Date (YYYY-MM-DD)': '2027-01-01',
      'Start time (HH:mm)': '12:00',
      'IANA time zone, e.g. Europe/London': 'Europe/London',
      'First ticket number': '1',
      'Ticket count': '10',
    }.entries) {
      await tester.enterText(
        find.widgetWithText(TextFormField, entry.key),
        entry.value,
      );
    }
    final name = find.widgetWithText(TextFormField, 'Event name');
    await tester.showKeyboard(name);
    await tester.tap(find.text('Save event'));
    await tester.pump();
    expect(find.text('Saving…'), findsOneWidget);
    final editable = find.descendant(
      of: name,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).readOnly, isTrue);
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    database.completeError(StateError('simulated failure'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(name).controller!.text, 'Original');
    expect(tester.widget<EditableText>(editable).readOnly, isFalse);
  });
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
