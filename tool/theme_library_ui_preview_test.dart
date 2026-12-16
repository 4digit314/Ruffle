import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/presentation/theme_library_picker.dart';

void main() {
  testWidgets('export production poster picker in tablet and narrow layouts', (
    tester,
  ) async {
    final loader = FontLoader('LibraryReview')
      ..addFont(
        Future.value(
          (await tester.runAsync(
            () async => ByteData.sublistView(
              await File('C:/Windows/Fonts/segoeui.ttf').readAsBytes(),
            ),
          ))!,
        ),
      );
    await tester.runAsync(() => loader.load());
    await tester.runAsync(() async {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });
    final output = Directory('build/m8-library-review');
    await tester.runAsync(() => output.create(recursive: true));
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final size in [
      const Size(1280, 800),
      const Size(800, 1280),
      const Size(320, 480),
    ]) {
      tester.view.physicalSize = size;
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamily: 'LibraryReview'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(size.width == 320 ? 2 : 1),
              ),
              child: child!,
            ),
            home: const Scaffold(body: ThemeLibraryPicker()),
          ),
        ),
      );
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
      await tester.runAsync(() async {
        for (final image in tester.widgetList<Image>(find.byType(Image))) {
          await precacheImage(
            image.image,
            tester.element(find.byType(ThemeLibraryPicker)),
          );
        }
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File(
            '${output.path}/picker-${size.width.toInt()}x${size.height.toInt()}.png',
          ).writeAsBytes(data.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
      await tester.pumpWidget(const SizedBox());
    }
  });
}
