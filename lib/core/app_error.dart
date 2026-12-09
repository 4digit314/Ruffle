/// Stable application failures. Infrastructure exceptions must be translated
/// at the application boundary before reaching presentation.
enum AppError {
  authenticationRequired,
  authenticationUnavailable,
  eventClosed,
  eventLocked,
  archivedEvent,
  staleVersion,
  dateIneligible,
  capacityExceeded,
  invalidRange,
  runComplete,
  busy,
  storageFull,
  keyUnavailable,
  databaseCorrupt,
  unsupportedMedia,
  permissionDenied,
  capabilityManual,
  importCancelled,
}

sealed class AppResult<T> {
  const AppResult();
}

final class AppSuccess<T> extends AppResult<T> {
  const AppSuccess(this.value);
  final T value;
}

final class AppFailure<T> extends AppResult<T> {
  const AppFailure(this.error);
  final AppError error;
}
