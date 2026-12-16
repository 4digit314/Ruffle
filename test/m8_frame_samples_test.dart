import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/frame_samples.dart';

void main() {
  test(
    'telemetry keeps only its fixed tail while preserving full-run counters',
    () {
      final samples = FrameSamples(100);
      for (var i = 0; i < 10000; i++) {
        samples.add(i, i * 2, i.isEven ? 20000 : 10000);
      }
      expect(samples.count, 100);
      expect(samples.total, 10000);
      expect(samples.slow, 5000);
      expect(samples.build.lengthInBytes, 800);
      expect(samples.raster.lengthInBytes, 800);
      expect(samples.build.toSet(), {for (var i = 9900; i < 10000; i++) i});
      expect(samples.p95(samples.build), 9.994);
      expect(samples.p95(samples.raster), 19.988);
    },
  );
}
