import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/presentation/android_presentation_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ruffle/presentation');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test('adapter passes recovery identity and preserves failures', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'capture' => '-1.0',
        'apply' => 'applied',
        'restore' => 'restored',
        _ => null,
      };
    });
    const adapter = AndroidPresentationPlatform();
    expect(await adapter.capture('brightness'), '-1.0');
    expect(await adapter.apply('brightness', '0.75', 'token'), 'applied');
    expect(
      await adapter.restore('brightness', '-1.0', '0.75', 'token'),
      'restored',
    );
    expect((calls.last.arguments as Map)['token'], 'token');
    await adapter.releaseTransientResources();
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'PRESENTATION_UNAVAILABLE'),
    );
    await expectLater(
      adapter.restore('brightness', '-1.0', '0.75', 'token'),
      throwsA(isA<PlatformException>()),
    );
  });
}
