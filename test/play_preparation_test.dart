import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/raffle/application/play_catalog.dart';
import 'package:ruffle/features/raffle/presentation/play.dart';

void main() {
  testWidgets('preparation explains unavailability and cannot lock an event', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: PlayPreparation(
              event: PlayEvent(
                'e',
                'Synthetic event',
                '2026-01-01',
                0,
                PlayKind.start,
                null,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Synthetic event'), findsOneWidget);
    expect(find.textContaining('not available'), findsOneWidget);
    final start = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Start raffle'),
    );
    expect(start.onPressed, isNull);
  });
}
