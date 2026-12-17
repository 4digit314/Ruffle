import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';
import 'package:ruffle/features/media/presentation/theme_library_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'all approved presets and fixed lighting choices have stable exact keys',
    () {
      expect(ThemeLibrary.defaults.length, 50);
      expect(ThemeLibrary.entries.length, 191);
      expect(ThemeLibrary.entries.map((e) => e.key).toSet().length, 191);
      expect(() => ThemeLibrary.entries.clear(), throwsUnsupportedError);
      for (final entry in ThemeLibrary.entries) {
        expect(entry.definition.validate(), isEmpty, reason: entry.key);
        expect(ThemeLibrary.lookup(entry.key), same(entry));
        expect(BundledMedia.isBackground(entry.key), isTrue);
        expect(
          BundledMedia.lookup(entry.key)!.kind,
          BundledMediaKind.animation,
        );
        expect(File(entry.provenance).existsSync(), isTrue, reason: entry.key);
        expect(
          jsonDecode(File(entry.provenance).readAsStringSync()),
          isA<Map>(),
        );
        if (entry.isDefault) expect(entry.key, entry.baseKey);
        if (entry.family != ThemeFamily.winter) {
          expect(
            ThemeLibrary.entries
                .where((e) => e.baseKey == entry.baseKey)
                .length,
            4,
          );
        }
      }
      expect(BundledMedia.catalog.length, 197);
      expect(BundledMedia.isBackground('ruffle.winter'), isTrue);
      expect(ThemeLibrary.lookup('ruffle.winter'), isNull);
      expect(
        BundledMedia.lookup('ruffle.still')!.asset,
        'assets/media/still.png',
      );
      expect(
        BundledMedia.lookup('ruffle.drift')!.asset,
        'assets/media/drift.mp4',
      );
      expect(
        BundledMedia.lookup('ruffle.aurora')!.asset,
        'assets/media/aurora.mp4',
      );
      expect(BundledMedia.isBackground('ruffle.celebration'), isFalse);
      expect(ThemeLibrary.lookup('ruffle.france.v2.eiffel-tower'), isNull);
      expect(
        ThemeLibrary.lookup('ruffle.christmas.v1.tree-gifts.lighting-dusk'),
        isNull,
      );
    },
  );
  test(
    'every catalogue poster and rights manifest is bundled offline',
    () async {
      final manifest = jsonDecode(
        await rootBundle.loadString('assets/themes/catalogue.v1.json'),
      ) as Map;
      final records = manifest['entries'] as List;
      expect(records.length, ThemeLibrary.entries.length);
      for (final entry in ThemeLibrary.entries) {
        final record = records.cast<Map>().singleWhere(
          (r) => r['key'] == entry.key,
        );
        expect(record['baseKey'], entry.baseKey);
        expect(record['lighting'], entry.light?.name);
        expect(record['sourceRevision'], entry.definition.sourceRevision);
        final png = await rootBundle.load(entry.thumbnail);
        final codec = await ui.instantiateImageCodec(png.buffer.asUint8List());
        try {
          final image = (await codec.getNextFrame()).image;
          expect(image.width, 320);
          expect(image.height, 200);
          image.dispose();
        } finally {
          codec.dispose();
        }
      }
      final rights = jsonDecode(
        await rootBundle.loadString('assets/themes/sources-rights.v1.json'),
      ) as Map;
      expect((rights['packs'] as List).length, 8);
    },
  );
  testWidgets(
    'all families use the compiled runtime scene and a static poster',
    (tester) async {
      for (final family in ThemeFamily.values) {
        final entry = ThemeLibrary.entries.firstWhere(
          (e) => e.family == family,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: BundledThemeScene(
              entry: entry,
              reducedMotion: true,
              paused: true,
              revealing: true,
              celebration: 1,
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Skip intro'), findsNothing);
        expect(tester.takeException(), isNull, reason: entry.key);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
  testWidgets('poster browser fits a narrow screen at 200 percent text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: const ThemeLibraryPicker(),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('poster browser returns the selected immutable lighting key', (
    tester,
  ) async {
    ThemeEntry? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await showDialog<ThemeEntry>(
                  context: context,
                  builder: (_) => const ThemeLibraryPicker(),
                );
              },
              child: const Text('Choose theme'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choose theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<ThemeFamily>));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('France').last);
    await tester.tap(find.text('France').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<ThemeLight>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sunset').last);
    await tester.pumpAndSettle();
    final expected = ThemeLibrary.entries.firstWhere(
      (e) => e.family == ThemeFamily.france && e.light == ThemeLight.sunset,
    );
    await tester.tap(find.text(expected.title));
    await tester.pumpAndSettle();
    expect(selected, same(expected));
    expect(selected!.key, endsWith('.lighting-sunset'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
