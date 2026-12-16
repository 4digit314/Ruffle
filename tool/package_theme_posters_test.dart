import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';

import 'package:ruffle/features/media/presentation/host_rig.dart';
import 'package:ruffle/features/media/presentation/winter_scene.dart';
import 'package:ruffle/features/media/presentation/christmas_scene.dart';
import 'package:ruffle/features/media/presentation/britain_scene.dart';
import 'package:ruffle/features/media/presentation/estonia_scene.dart';
import 'package:ruffle/features/media/presentation/denmark_scene.dart';
import 'package:ruffle/features/media/presentation/france_scene.dart';
import 'package:ruffle/features/media/presentation/germany_scene.dart';
import 'package:ruffle/features/media/presentation/christmas_location_scene.dart';

HostArtwork? preparedHost(CustomPainter? painter) => switch (painter) {
  WinterHostPainter(:final artwork) => artwork,
  ChristmasFramePainter(:final artwork) => artwork.host,
  BritainFramePainter(:final artwork) => artwork.host,
  EstoniaFramePainter(:final artwork) => artwork.host,
  DenmarkFramePainter(:final artwork) => artwork.host,
  FranceFramePainter(:final artwork) => artwork.host,
  GermanyFramePainter(:final artwork) => artwork.host,
  ChristmasLocationFramePainter(:final artwork) => artwork.host,
  _ => null,
};

void main() {
  testWidgets('export all compiled approved library posters offline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final output = Directory('build/m8-library-posters');
    await tester.runAsync(() => output.create(recursive: true));
    final records = <Map<String, Object?>>[];
    for (final entry in ThemeLibrary.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: BundledThemeScene(entry: entry, reducedMotion: true),
          ),
        ),
      );
      final host = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => preparedHost(w.painter))
          .whereType<HostArtwork>()
          .single;
      for (
        var poll = 0;
        poll < 500 && host.imageCount != 21 && !host.cacheFailed;
        poll++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(host.cacheFailed, isFalse, reason: entry.key);
      expect(host.imageCount, 21, reason: entry.key);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: entry.key);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        try {
          final rgba = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          for (var i = 3; i < rgba.lengthInBytes; i += 4) {
            expect(rgba.getUint8(i), 255, reason: entry.key);
          }
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File('${output.path}/${entry.key}.png')
              .writeAsBytes(png.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
      records.add({
        'key': entry.key,
        'baseKey': entry.baseKey,
        'family': entry.family.name,
        'lighting': entry.light?.name,
        'title': entry.title,
        'thumbnail': entry.thumbnail,
        'sourceRevision': entry.definition.sourceRevision,
        'provenance': entry.provenance,
        'authoredProvenance': entry.definition.provenance,
        'rigVersion': entry.definition.rigVersion,
        'roles': {
          for (final t in entry.definition.timelines.entries)
            t.key.name: t.value.seconds,
        },
      });
      await tester.pumpWidget(const SizedBox());
    }
    await tester.runAsync(
      () => File('${output.path}/catalogue.json').writeAsString(
        const JsonEncoder.withIndent('  ')
            .convert({'version': ThemeLibrary.version, 'entries': records}),
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 6)));
}
