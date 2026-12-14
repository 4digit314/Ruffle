import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'm5_operator_checks.dart';

/// Rehearse the physical operator/picker checks without repeating the load test.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Galaxy normal touch, speaker and document picker',
    checkOperator,
  );
}
