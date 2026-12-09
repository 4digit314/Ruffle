/// The service layer must independently authorize each protected operation.
abstract interface class AdminAuthorization {
  bool get isAuthorized;
}

/// Until device authentication is implemented, production access is denied.
final class LockedAdminAuthorization implements AdminAuthorization {
  const LockedAdminAuthorization();
  @override
  bool get isAuthorized => false;
}
