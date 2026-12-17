import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:winter_lab/main.dart';
import 'package:winter_lab/winter_scene.dart';

void main() {
  final scene = WinterScene.fromJson(
    File('assets/winter.json').readAsStringSync(),
  );
  test('Dart particle motion matches shared JavaScript checkpoints', () {
    for (final checkpoint in scene.json['checkpoints'] as List) {
      final seconds = (checkpoint['seconds'] as num).toDouble();
      expect(
        lightAlpha(seconds),
        closeTo((checkpoint['alpha'] as num).toDouble(), 1e-9),
      );
      final positions = checkpoint['positions'] as List;
      for (var i = 0; i < positions.length; i++) {
        final p = scene.snow[i].position(seconds, scene);
        expect(p.dx, closeTo((positions[i]['x'] as num).toDouble(), 1e-8));
        expect(p.dy, closeTo((positions[i]['y'] as num).toDouble(), 1e-8));
      }
    }
  });
  test('every particle closes at the loop boundary', () {
    for (final particle in scene.snow) {
      final start = particle.position(0, scene);
      final end = particle.position(scene.seconds.toDouble(), scene);
      expect((start - end).distance, lessThan(1e-8));
    }
  });
  testWidgets(
    'background freezes the scene and foreground requires explicit resume',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        labChannel,
        (_) async => null,
      );
      await tester.pumpWidget(MaterialApp(home: WinterLab(scene: scene)));
      await tester.pump(const Duration(milliseconds: 200));
      final state = tester.state<WinterLabState>(find.byType(WinterLab));
      expect(state.frame.value, greaterThan(0));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(state.running, isFalse);
      final pausedFrame = state.frame.value;
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.frame.value, pausedFrame);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(state.running, isFalse);
      await state.setRunning(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.frame.value, greaterThan(pausedFrame));
      await tester.pumpWidget(const SizedBox());
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        labChannel,
        null,
      );
    },
  );
}
