import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/authorization.dart';
import '../security/admin_session.dart';
import '../security/platform_credential.dart';

final adminSessionProvider = ChangeNotifierProvider<AdminSession>(
  (ref) => AdminSession(const PlatformDeviceCredential()),
);

final adminAuthorizationProvider = Provider<AdminAuthorization>(
  (ref) => ref.watch(adminSessionProvider),
);

final eventDraftDirtyProvider = StateProvider<bool>((ref) => false);
final eventSaveInProgressProvider = StateProvider<bool>((ref) => false);
final eventListRevisionProvider = StateProvider<int>((ref) => 0);

/// Prevents navigation while a registration outcome is not known.
final registrationPendingProvider =
    StateProvider<({String eventId, String name, String token})?>(
      (ref) => null,
    );

/// Refreshes the durable saved-entry confirmation after a write.
final registrationConfirmationRevisionProvider = StateProvider<int>((ref) => 0);
