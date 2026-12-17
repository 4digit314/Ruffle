import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/presentation/winter_glow.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;
import 'presentation_coordinator_test.dart' as platform_fixture;

double phase(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<WinterGlowPainter>()
    .single
    .phase;

void main() {
  testWidgets('winter background freezes and resumes for motion preferences', (
    tester,
  ) async {
    Future<void> show({
      bool paused = false,
      bool reduced = false,
      bool system = false,
      bool ticker = true,
    }) => tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: system),
          child: TickerMode(
            enabled: ticker,
            child: WinterGlow(paused: paused, reducedMotion: reduced),
          ),
        ),
      ),
    );
    await show();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(phase(tester), greaterThan(0));
    for (final stop in ['pause', 'reduced', 'system', 'ticker']) {
      await show(
        paused: stop == 'pause',
        reduced: stop == 'reduced',
        system: stop == 'system',
        ticker: stop != 'ticker',
      );
      final frozen = phase(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(phase(tester), frozen, reason: stop);
      await show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(phase(tester), greaterThan(frozen), reason: 'Resume $stop');
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets(
    'new theme defaults coexist with legacy winter and explicit media',
    (tester) async {
      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ruffle-winter-'),
      ))!;
      final admin = AdminSession(fixture.Credential());
      final db = (await tester.runAsync(
        () => ApplicationDatabase.open(
          directory: dir,
          keys: fixture.Keys(),
          session: admin,
          space: fixture.Space(),
          platform: platform_fixture.WindowDevice(),
        ),
      ))!;
      addTearDown(() async {
        await db.close();
        admin.dispose();
        await dir.delete(recursive: true);
      });
      Future<void> show({
        bool revealing = false,
        bool still = false,
        bool legacy = true,
        String runId = '',
      }) => tester.pumpWidget(
        MaterialApp(
          home: MediaSurface(
            key: ValueKey((still, legacy, runId)),
            db: db,
            runId: runId,
            sessionId: '',
            revealing: revealing,
            entries: still
                ? const [
                    PresentationMedia(0, null, 'ruffle.still', 'bundled', null),
                  ]
                : legacy
                ? const [
                    PresentationMedia(
                      0,
                      null,
                      'ruffle.winter',
                      'bundled',
                      null,
                    ),
                  ]
                : const [],
          ),
        ),
      );
      await show(legacy: false);
      await tester.pump();
      expect(find.byType(WinterGlow), findsNothing);
      expect(
        tester
            .widget<BundledThemeScene>(find.byType(BundledThemeScene))
            .entry
            .key,
        'ruffle.winter.v1.evening',
      );
      await show(legacy: false, runId: 'unassigned-event');
      await tester.pump();
      expect(find.byType(BundledThemeScene), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      await show();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(WinterGlow), findsOneWidget);
      expect(phase(tester), greaterThan(0));
      await show(revealing: true);
      final frozen = phase(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(phase(tester), frozen);
      await show(still: true);
      await tester.pump();
      expect(find.byType(WinterGlow), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
