import 'dart:typed_data';

/// Copy scalar durations, never retain VM FrameTiming objects or shift a list
/// on every frame. Fixed storage is allocated before the measured interval.
final class FrameSamples {
  FrameSamples([this.capacity = 4096])
    : build = Int64List(capacity),
      raster = Int64List(capacity) {
    if (capacity <= 0) throw ArgumentError.value(capacity);
  }
  final int capacity;
  final Int64List build, raster;
  int total = 0, slow = 0, _next = 0;
  int get count => total < capacity ? total : capacity;
  void add(int buildUs, int rasterUs, int totalUs) {
    build[_next] = buildUs;
    raster[_next] = rasterUs;
    _next = (_next + 1) % capacity;
    total++;
    if (totalUs > 16667) slow++;
  }

  double p95(Int64List source) {
    final sorted = source.take(count).toList()..sort();
    return sorted.isEmpty
        ? 0
        : sorted[((sorted.length - 1) * .95).floor()] / 1000;
  }
}
