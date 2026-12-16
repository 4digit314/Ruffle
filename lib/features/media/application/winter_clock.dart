import 'dart:async';

import 'package:flutter/foundation.dart';

/// One bounded 30-step clock. No per-vsync retained frames or growing timeline.
final class WinterClock extends ChangeNotifier
    implements ValueListenable<double> {
  Timer? _timer;
  int _frame = 0, _intro = 0, _celebration = 0;
  final introVisible = ValueNotifier<bool>(true);
  int get frame => _frame;
  @override
  double get value => _frame / 1800;
  double get seconds => _frame / 30;
  double get introProgress => _intro / 180;
  double? get celebrationProgress =>
      _celebration > 0 ? (90 - _celebration) / 90 : null;
  bool get isAnimating => _timer != null;
  void repeat() {
    if (_timer != null) return;
    var previous = 0;
    _timer = Timer.periodic(const Duration(microseconds: 33333), (timer) {
      final steps = timer.tick - previous;
      previous = timer.tick;
      _frame = (_frame + steps) % 1800;
      if (_intro < 180) {
        _intro = (_intro + steps).clamp(0, 180);
        if (_intro == 180) introVisible.value = false;
      }
      _celebration = (_celebration - steps).clamp(0, 90);
      notifyListeners();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void reset() {
    _frame = 0;
    _intro = 0;
    _celebration = 0;
    introVisible.value = true;
    notifyListeners();
  }

  void skipIntro() {
    _intro = 180;
    introVisible.value = false;
    notifyListeners();
  }

  void celebrate() {
    skipIntro();
    _celebration = 90;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    introVisible.dispose();
    super.dispose();
  }
}
