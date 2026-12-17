import 'dart:async';

import 'package:flutter/foundation.dart';

import 'winter_scene_contract.dart';

/// One bounded 30-step clock. No per-vsync retained frames or growing timeline.
final class WinterClock extends ChangeNotifier
    implements ValueListenable<double> {
  Timer? _timer;
  int _frame = 0, _intro = 0, _celebration = 0;
  final introVisible = ValueNotifier<bool>(true);
  int get frame => _frame;
  @override
  double get value => _frame / (winterAmbientSeconds * sceneStepsPerSecond);
  double get seconds => _frame / sceneStepsPerSecond;
  double get introProgress =>
      _intro / (winterIntroSeconds * sceneStepsPerSecond);
  double? get celebrationProgress => _celebration > 0
      ? ((winterCelebrationSeconds * sceneStepsPerSecond) - _celebration) /
            (winterCelebrationSeconds * sceneStepsPerSecond)
      : null;
  bool get isAnimating => _timer != null;
  void repeat() {
    if (_timer != null) return;
    var previous = 0;
    _timer = Timer.periodic(const Duration(microseconds: 33333), (timer) {
      final steps = timer.tick - previous;
      previous = timer.tick;
      _frame = (_frame + steps) % (winterAmbientSeconds * sceneStepsPerSecond);
      if (_intro < (winterIntroSeconds * sceneStepsPerSecond)) {
        _intro = (_intro + steps).clamp(
          0,
          (winterIntroSeconds * sceneStepsPerSecond),
        );
        if (_intro == (winterIntroSeconds * sceneStepsPerSecond)) {
          introVisible.value = false;
        }
      }
      _celebration = (_celebration - steps).clamp(
        0,
        (winterCelebrationSeconds * sceneStepsPerSecond),
      );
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
    _intro = (winterIntroSeconds * sceneStepsPerSecond);
    introVisible.value = false;
    notifyListeners();
  }

  void celebrate() {
    skipIntro();
    _celebration = (winterCelebrationSeconds * sceneStepsPerSecond);
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    introVisible.dispose();
    super.dispose();
  }
}
