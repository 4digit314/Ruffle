import 'package:flutter/services.dart';

import 'presentation_coordinator.dart';

/// Production Android window controls. Unsupported capabilities stay manual.
final class AndroidPresentationPlatform implements PresentationPlatform {
  const AndroidPresentationPlatform();
  static const _channel = MethodChannel('ruffle/presentation');

  @override
  Future<String?> capture(String capability) =>
      _channel.invokeMethod<String>('capture', {'capability': capability});

  @override
  Future<String> apply(String capability, String? value, String token) async =>
      await _channel.invokeMethod<String>('apply', {
        'capability': capability,
        'value': value,
        'token': token,
      }) ??
      'unavailable';

  @override
  Future<String> restore(
    String capability,
    String? original,
    String? applied,
    String token,
  ) async =>
      await _channel.invokeMethod<String>('restore', {
        'capability': capability,
        'original': original,
        'applied': applied,
        'token': token,
      }) ??
      'unavailable';

  @override
  Future<void> releaseTransientResources() =>
      _channel.invokeMethod<void>('release');
}
