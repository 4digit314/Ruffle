import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/security/admin_session.dart';

class FakeCredential implements DeviceCredential {
  Completer<CredentialResult>? pending;
  @override
  Future<CredentialResult> authenticate() =>
      (pending = Completer<CredentialResult>()).future;
}

void main() {
  late FakeCredential credential;
  late Duration now;
  late AdminSession session;
  setUp(() {
    credential = FakeCredential();
    now = Duration.zero;
    session = AdminSession(credential, now: () => now);
  });
  tearDown(() => session.dispose());

  test(
    'protected service checks require credential and expire by monotonic time',
    () async {
      expect(
        () => requireAdmin(session),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      final request = session.authenticate();
      credential.pending!.complete(CredentialResult.success);
      expect(await request, CredentialResult.success);
      requireAdmin(session);
      now = const Duration(seconds: 119);
      session.recordAdminActivity();
      now = const Duration(seconds: 238);
      expect(session.isAuthorized, isTrue);
      now = const Duration(seconds: 239);
      expect(session.isAuthorized, isFalse);
      expect(
        () => requireAdmin(session),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
    },
  );

  test('late success after lock cannot reopen access', () async {
    final request = session.authenticate();
    session.lock();
    credential.pending!.complete(CredentialResult.success);
    expect(await request, CredentialResult.cancelled);
    expect(session.isAuthorized, isFalse);
  });

  test(
    'fresh authentication revokes previous access and failure stays locked',
    () async {
      var request = session.authenticate();
      credential.pending!.complete(CredentialResult.success);
      await request;
      request = session.authenticate();
      expect(session.isAuthorized, isFalse);
      expect(await session.authenticate(), CredentialResult.unavailable);
      credential.pending!.complete(CredentialResult.failed);
      expect(await request, CredentialResult.failed);
      expect(session.isAuthorized, isFalse);
    },
  );
}
