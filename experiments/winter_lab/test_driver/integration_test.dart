import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  timeout: const Duration(hours: 2),
  responseDataCallback: (data) async {
    final directory = Directory('build')..createSync(recursive: true);
    File('${directory.path}/winter-report.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data));
  },
);
