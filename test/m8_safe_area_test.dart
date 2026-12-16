import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';

void main() {
  testWidgets(
    'all M8 intro controls respect safe areas in resized windows at 200 percent text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [
        const Size(1024, 768),
        const Size(768, 1024),
        const Size(400, 768),
      ]) {
        tester.view.physicalSize = size;
        for (final family in ThemeFamily.values) {
          final entry = ThemeLibrary.entries.firstWhere(
            (e) => e.family == family,
          );
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: const EdgeInsets.fromLTRB(32, 44, 16, 24),
                  textScaler: TextScaler.linear(2),
                ),
                child: child!,
              ),
              home: BundledThemeScene(entry: entry),
            ),
          );
          expect(tester.getSize(find.byType(BundledThemeScene)), size);
          final button = find.widgetWithText(TextButton, 'Skip intro');
          final rect = tester.getRect(button);
          expect(rect.left, greaterThanOrEqualTo(32), reason: entry.key);
          expect(rect.top, greaterThanOrEqualTo(44), reason: entry.key);
          expect(
            rect.right,
            lessThanOrEqualTo(size.width - 16),
            reason: entry.key,
          );
          expect(
            rect.bottom,
            lessThanOrEqualTo(size.height - 24),
            reason: entry.key,
          );
          await tester.tap(button);
          await tester.pump();
          expect(find.text('Skip intro'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );
}
