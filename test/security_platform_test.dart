import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/security/android_key_store.dart';
import 'package:ruffle/security/platform_credential.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const credential = MethodChannel('ruffle/admin_credential');
  const keyChannel = MethodChannel('ruffle/database_key');
  const ownerChannel = MethodChannel('ruffle/database_owner');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(credential, null);
    messenger.setMockMethodCallHandler(keyChannel, null);
    messenger.setMockMethodCallHandler(ownerChannel, null);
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
  test(
    'ownership adapter forwards path and opaque lease without key access',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(ownerChannel, (call) async {
        calls.add(call);
        return call.method == 'acquire' ? 'opaque-lease' : null;
      });
      const keys = AndroidDatabaseKeyStore();
      expect(await keys.acquireOwnership('/private/database'), 'opaque-lease');
      await keys.releaseOwnership('/private/database', 'opaque-lease');
      expect(calls.map((call) => call.method), ['acquire', 'release']);
      expect(calls.first.arguments, '/private/database');
      expect(calls.last.arguments, {
        'path': '/private/database',
        'token': 'opaque-lease',
      });
      messenger.setMockMethodCallHandler(ownerChannel, (_) async => null);
      expect(await keys.acquireOwnership('/private/database'), isNull);
      messenger.setMockMethodCallHandler(ownerChannel, (_) async {
        throw PlatformException(code: 'OWNER_UNAVAILABLE');
      });
      await expectLater(
        keys.acquireOwnership('/private/database'),
        throwsA(isA<PlatformException>()),
      );
    },
  );
}
