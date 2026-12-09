import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/presentation_probe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ruffle/wp05');

  testWidgets('reports access and reinspects after settings return', (
    tester,
  ) async {
    var granted = false;
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      if (call.method == 'inspect') {
        return {'active': false, 'dndAccess': granted};
      }
      if (call.method == 'settings') granted = true;
      return null;
    });
    await tester.pumpWidget(const MaterialApp(home: PresentationProbe()));
    await tester.pumpAndSettle();
    expect(find.textContaining('DND access: not granted'), findsOneWidget);
    await tester.tap(find.text('DND access settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('DND access: granted'), findsOneWidget);
    expect(calls, containsAllInOrder(['inspect', 'settings', 'inspect']));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  testWidgets('displays platform failures without claiming success', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'inspect') return {'active': false};
      throw PlatformException(code: 'DENIED');
    });
    await tester.pumpWidget(const MaterialApp(home: PresentationProbe()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter / Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Action failed: DENIED'), findsOneWidget);
    expect(find.text('Presentation: stopped or backgrounded'), findsOneWidget);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  testWidgets('failed inspection reports unknown capability state', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      throw PlatformException(code: 'UNAVAILABLE');
    });
    await tester.pumpWidget(const MaterialApp(home: PresentationProbe()));
    await tester.pumpAndSettle();
    expect(find.text('Inspection failed: UNAVAILABLE'), findsOneWidget);
    expect(find.textContaining('DND access: unknown'), findsOneWidget);
    expect(find.text('Presentation: unknown'), findsOneWidget);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  testWidgets('sound request requires operator confirmation', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'inspect') {
        return {'active': false, 'dndAccess': false};
      }
      return true;
    });
    await tester.pumpWidget(const MaterialApp(home: PresentationProbe()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound check'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sound request accepted; confirm audibility manually'),
      findsOneWidget,
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });
}
