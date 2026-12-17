import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'm5_operator_checks.dart';

/// Reuses the isolated synthetic fixture; does not change device text settings.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('M6 Galaxy operator controls at 200% text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    try {
      await checkOperator(tester);
    } finally {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    }
  });
}
