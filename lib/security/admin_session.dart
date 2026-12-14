import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/authorization.dart';

enum CredentialResult { success, cancelled, unavailable, failed }

abstract interface class DeviceCredential {
  Future<CredentialResult> authenticate();
}

typedef MonotonicNow = Duration Function();

/// Keeps admin access scoped to explicit credential success and activity.
final class AdminSession extends ChangeNotifier implements AdminAuthorization {
  AdminSession(this._credential, {MonotonicNow? now})
    : _now = now ?? _stopwatchNow() {
    _lastSeen = _now();
  }

  final DeviceCredential _credential;
  final MonotonicNow _now;
  static const timeout = Duration(minutes: 2);
  late Duration _lastSeen;
  Duration? _deadline;
  Timer? _timer;
  int _generation = 0;
  bool _pending = false;
  int? _authenticationGeneration;
  bool _disposed = false;

  static MonotonicNow _stopwatchNow() {
    final clock = Stopwatch()..start();
    return () => clock.elapsed;
  }

  Duration _time() {
    final current = _now();
    if (current < _lastSeen) {
      lock();
      return _lastSeen;
    }
    _lastSeen = current;
    return current;
  }

  @override
  bool get isAuthorized {
    if (_disposed || _deadline == null) return false;
    final now = _time();
    if (_deadline != null && now >= _deadline!) lock();
    return _deadline != null;
  }

  /// True while the platform credential prompt is in progress.
  bool get isAuthenticating =>
      _pending && _generation == _authenticationGeneration;

  /// A fresh credential check always invalidates the previous session first.
  Future<CredentialResult> authenticate() async {
    if (_disposed || _pending) return CredentialResult.unavailable;
    _pending = true;
    _authenticationGeneration = _generation + 1;
    lock();
    final generation = ++_generation;
    _authenticationGeneration = generation;
    CredentialResult result;
    try {
      result = await _credential.authenticate();
    } catch (_) {
      result = CredentialResult.failed;
    } finally {
      _pending = false;
    }
    if (_disposed || generation != _generation) {
      if (!_disposed) notifyListeners();
      return CredentialResult.cancelled;
    }
    if (result == CredentialResult.success) {
      final now = _time();
      if (generation != _generation) return CredentialResult.cancelled;
      _deadline = now + timeout;
      _schedule();
      notifyListeners();
    }
    if (result != CredentialResult.success) notifyListeners();
    return result;
  }

  /// Capture the current session identity for a protected operation.
  int captureGrant() {
    requireAdmin(this);
    return _generation;
  }

  /// Reject work accepted under a session that has since been invalidated.
  void requireGrant(int grant) {
    if (!isAuthorized || grant != _generation) {
      throw const AdminAuthenticationRequired();
    }
  }

  /// Only explicit admin interaction may extend a live session.
  void recordAdminActivity() {
    if (!isAuthorized) return;
    final now = _time();
    if (_deadline == null) return;
    _deadline = now + timeout;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final now = _time();
    if (_deadline == null) return;
    final remaining = _deadline! - now;
    if (remaining <= Duration.zero) {
      lock();
      return;
    }
    _timer = Timer(remaining, () {
      if (!_disposed && isAuthorized) _schedule();
    });
  }

  /// Call on explicit lock, background, entering Play, or cancellation.
  void lock() {
    if (_disposed) return;
    _generation++;
    final wasAuthorized = _deadline != null;
    _deadline = null;
    _timer?.cancel();
    _timer = null;
    if (wasAuthorized) notifyListeners();
  }

  @override
  void dispose() {
    lock();
    _disposed = true;
    super.dispose();
  }
}

final class AdminAuthenticationRequired implements Exception {
  const AdminAuthenticationRequired();
}

/// Call inside the service boundary immediately before a protected mutation.
void requireAdmin(AdminAuthorization authorization) {
  if (!authorization.isAuthorized) throw const AdminAuthenticationRequired();
}
