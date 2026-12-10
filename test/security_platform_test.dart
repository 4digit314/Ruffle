import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/security/android_key_store.dart';
import 'package:ruffle/security/platform_credential.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const credential = MethodChannel('ruffle/admin_credential');
  const keyChannel = MethodChannel('ruffle/database_key');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(credential, null);
    messenger.setMockMethodCallHandler(keyChannel, null);
  });

  test('device credential maps platform errors to unavailable', () async {
    messenger.setMockMethodCallHandler(credential, (_) async => 'success');
    expect(
      await const PlatformDeviceCredential().authenticate(),
      CredentialResult.success,
    );
    messenger.setMockMethodCallHandler(
      credential,
      (_) async => throw PlatformException(code: 'UNAVAILABLE'),
    );
    expect(
      await const PlatformDeviceCredential().authenticate(),
      CredentialResult.unavailable,
    );
  });

  test(
    'database key adapter preserves missing and platform failures',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(keyChannel, (call) async {
        calls.add(call.method);
        if (call.method == 'read') return null;
        if (call.method == 'write') {
          throw PlatformException(code: 'KEY_UNAVAILABLE');
        }
        return null;
      });
      const keys = AndroidDatabaseKeyStore();
      expect(await keys.read(), isNull);
      await expectLater(
        keys.write('0' * 64),
        throwsA(isA<PlatformException>()),
      );
      await keys.syncDirectory('/private');
      expect(calls, ['read', 'write', 'syncDirectory']);
    },
  );
}
