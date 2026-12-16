import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winter_lab/main.dart' as app;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // The default test policy renders only on pump(). That would make Flutter
  // draw once per second while native Canvas/video continue at their own rate.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const seconds = int.fromEnvironment('WINTER_SECONDS', defaultValue: 25);
  const order = String.fromEnvironment(
    'WINTER_ORDER',
    defaultValue: 'flutter,compose,video',
  );
  testWidgets('same winter scene: three renderers, loops, overlay and pause', (
    tester,
  ) async {
    expect(seconds, greaterThanOrEqualTo(21));
    await app.main();
    await tester.pump();
    final state = tester.state<app.WinterLabState>(find.byType(app.WinterLab));
    Future<void> liveWait(Duration duration) =>
        tester.pump(duration).timeout(duration + const Duration(seconds: 10));
    final reports = <Map<String, dynamic>>[];
    final modes = order.split(',');
    expect(modes.length, 3);
    expect(modes.toSet(), {'flutter', 'compose', 'video'});
    for (final mode in modes) {
      await state.selectMode(mode);
      await tester.pump();
      // Warm up the platform view, decoder and first-use graphics work.
      await liveWait(const Duration(seconds: 5));
      expect(state.running, isTrue);
      final before = await state.snapshot();
      state.resetMetrics();
      final samples = <Map<String, dynamic>>[];
      final clock = Stopwatch()..start();
      var nextSampleSeconds = 10;
      // Small log records provide recoverable progress during sustained runs.
      // ignore: avoid_print
      print(
        'WINTER_START ${jsonEncode({'mode': mode, 'native': before['native']})}',
      );
      while (clock.elapsed < Duration(seconds: seconds)) {
        final remaining = Duration(seconds: seconds) - clock.elapsed;
        await liveWait(
          remaining < const Duration(seconds: 1)
              ? remaining
              : const Duration(seconds: 1),
        );
        expect(
          state.running,
          isTrue,
          reason: 'The lab lost foreground during measurement',
        );
        if (clock.elapsed.inSeconds >= nextSampleSeconds) {
          final sample = await state.snapshot();
          samples.add(sample);
          // ignore: avoid_print
          print(
            'WINTER_SAMPLE ${jsonEncode({'mode': mode, 'seconds': clock.elapsedMilliseconds / 1000, 'native': sample['native']})}',
          );
          nextSampleSeconds += 10;
          state.reveal();
        }
      }
      clock.stop();
      final after = await state.snapshot();
      expect(after['error'], isNull);
      // Guard against accidentally benchmarking the test binding's frame throttle.
      expect(after['flutterFrames'], greaterThan(seconds * 20));
      final native = (after['native'] as Map)['view'] as Map?;
      if (mode == 'compose') {
        expect(native?['sceneryWidth'], 1920);
        expect(native?['sceneryHeight'], 1080);
        expect(native?['draws'], greaterThan(10));
        expect(native?['absoluteFrame'], greaterThan(600));
      }
      if (mode == 'video') {
        expect(native?['error'], isNull);
        expect(native?['firstFrameMs'], isNotNull);
        expect(native?['renderedVideoFrames'], greaterThan(10));
        expect(native?['loops'], greaterThanOrEqualTo(1));
      }
      await state.setRunning(false);
      await liveWait(const Duration(milliseconds: 250));
      final pausedFrame = state.frame.value;
      final paused = await state.snapshot();
      await liveWait(const Duration(milliseconds: 500));
      final stillPaused = await state.snapshot();
      expect(state.frame.value, pausedFrame);
      if (mode != 'flutter') {
        final first = (paused['native'] as Map)['view'] as Map;
        final last = (stillPaused['native'] as Map)['view'] as Map;
        expect(
          last[mode == 'video' ? 'positionMs' : 'absoluteFrame'],
          first[mode == 'video' ? 'positionMs' : 'absoluteFrame'],
        );
      }
      await state.setRunning(true);
      await liveWait(const Duration(seconds: 1));
      final resumed = await state.snapshot();
      if (mode != 'flutter') {
        expect(((resumed['native'] as Map)['view'] as Map)['running'], isTrue);
      }
      final report = {
        'mode': mode,
        'measuredSeconds': clock.elapsedMilliseconds / 1000,
        'before': before,
        'after': after,
        'samples': samples,
        'pauseResumePassed': true,
      };
      reports.add(report);
      // Machine-readable marker; contains only synthetic workload measurements.
      // ignore: avoid_print
      print(
        'WINTER_COMPLETE ${jsonEncode({'mode': mode, 'measuredSeconds': report['measuredSeconds'], 'native': after['native'], 'pauseResumePassed': true})}',
      );
    }
    await state.setRunning(false);
    binding.reportData = {'schema': 1, 'reports': reports};
    expect(tester.takeException(), isNull);
  }, timeout: Timeout(Duration(seconds: seconds * 3 + 180)));
}
