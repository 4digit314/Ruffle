import 'package:flutter/widgets.dart';
import 'package:ruffle/presentation/android_presentation_platform.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const platform = AndroidPresentationPlatform();
  String? brightness;
  String? awake;
  try {
    brightness = await platform.capture('brightness');
    awake = await platform.capture('keepAwake');
    if (brightness == null || awake == null) throw StateError('capture');
    debugPrint('WP09 BASELINE $brightness');
    if (await platform.apply('brightness', '0.75', 'wp09-b') != 'applied') {
      throw StateError('brightness apply');
    }
    if (await platform.capture('brightness') != '0.75') {
      throw StateError('brightness capture');
    }
    if (await platform.apply('keepAwake', 'true', 'wp09-a') != 'applied') {
      throw StateError('awake apply');
    }
    debugPrint('WP09 ACTIVE');
    await Future<void>.delayed(const Duration(seconds: 15));
    if (await platform.restore('brightness', brightness, '0.75', 'wrong') !=
        'ownership_conflict') {
      throw StateError('token');
    }
    if (await platform.capture('brightness') != '0.75') {
      throw StateError('ownership');
    }
    if (await platform.restore('brightness', brightness, '0.75', 'wp09-b') !=
        'restored') {
      throw StateError('brightness restore');
    }
    if (await platform.restore('keepAwake', awake, 'true', 'wp09-a') !=
        'restored') {
      throw StateError('awake restore');
    }
    if (await platform.capture('brightness') != brightness ||
        await platform.capture('keepAwake') != awake) {
      throw StateError('baseline');
    }
    debugPrint('WP09 PLATFORM PROBE PASS');
  } catch (error) {
    debugPrint('WP09 PLATFORM PROBE FAIL: $error');
  } finally {
    if (brightness != null) {
      await platform.restore('brightness', brightness, '0.75', 'wp09-b');
    }
    if (awake != null) {
      await platform.restore('keepAwake', awake, 'true', 'wp09-a');
    }
  }
  runApp(const SizedBox.shrink());
}
