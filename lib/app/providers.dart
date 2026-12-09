import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/authorization.dart';

/// Composition boundary: future infrastructure implementations are supplied here.
final adminAuthorizationProvider = Provider<AdminAuthorization>(
  (ref) => const LockedAdminAuthorization(),
);
