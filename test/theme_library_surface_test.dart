import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';
import 'package:ruffle/features/raffle/application/media_playlist.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;
import 'presentation_coordinator_test.dart' as platform_fixture;

void main() {
  testWidgets(
    'production playlist respects initial pause, reveal and lifecycle suspension',
    (tester) async {
      late ApplicationDatabase db;
      late Directory dir;
      final admin = AdminSession(fixture.Credential());
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp(
          'ruffle-m8-library-surface-',
        );
        await admin.authenticate();
        db = await ApplicationDatabase.open(
          directory: dir,
          keys: fixture.Keys(),
          session: admin,
          space: fixture.Space(),
          platform: platform_fixture.WindowDevice(),
        );
      });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          await db.close();
          admin.dispose();
          await dir.delete(recursive: true);
        });
      });
      final selected = [
        ThemeLibrary.defaults.firstWhere(
          (e) => e.family == ThemeFamily.christmas,
        ),
        ThemeLibrary.defaults.firstWhere(
          (e) => e.family == ThemeFamily.germany,
        ),
      ];
      Future<void> scene({
        bool paused = false,
        bool revealing = false,
        bool ticker = true,
      }) => tester.pumpWidget(
        MaterialApp(
          home: TickerMode(
            enabled: ticker,
            child: MediaSurface(
              db: db,
              runId: '',
              sessionId: '',
              paused: paused,
              revealing: revealing,
              options: const PresentationOptions(
                mode: MediaSelectionMode.ordered,
                dwellMs: 3000,
              ),
              entries: [
                for (final (index, e) in selected.indexed)
                  PresentationMedia(index, null, e.key, 'bundled', null),
              ],
            ),
          ),
        ),
      );
      String current() => tester
          .widget<BundledThemeScene>(find.byType(BundledThemeScene))
          .entry
          .key;
      await scene(paused: true);
      await tester.pump(const Duration(seconds: 5));
      expect(current(), selected.first.key);
      await scene();
      await tester.pump(const Duration(seconds: 2));
      expect(current(), selected.first.key);
      await scene(revealing: true);
      await tester.pump(const Duration(seconds: 5));
      expect(current(), selected.first.key);
      await scene();
      await tester.pump(const Duration(seconds: 4));
      expect(current(), selected.last.key);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 5));
      expect(current(), selected.last.key);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await scene(ticker: false);
      await tester.pump(const Duration(seconds: 5));
      expect(current(), selected.last.key);
      await scene();
      await tester.pump(const Duration(seconds: 1));
      expect(current(), selected.last.key);
      expect(tester.takeException(), isNull);
    },
  );
}
