import 'package:flutter/services.dart';

import 'admin_session.dart';

final class PlatformDeviceCredential implements DeviceCredential {
  const PlatformDeviceCredential();
  static const _channel = MethodChannel('ruffle/admin_credential');

  @override
  Future<CredentialResult> authenticate() async {
    try {
      return switch (await _channel.invokeMethod<String>('authenticate')) {
        'success' => CredentialResult.success,
        'cancelled' => CredentialResult.cancelled,
        'unavailable' => CredentialResult.unavailable,
        _ => CredentialResult.failed,
      };
    } on PlatformException {
      return CredentialResult.unavailable;
    } on MissingPluginException {
      return CredentialResult.unavailable;
    }
  }
}
