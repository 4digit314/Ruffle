import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/app/storage_bootstrap_gate.dart';
import 'package:ruffle/data/database/storage.dart';

void main() {
  testWidgets('startup waits for secure storage before displaying routes', (
    tester,
  ) async {
    final pending = Completer<void>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageBootstrapProvider.overrideWith((ref) => pending.future),
        ],
        child: const RuffleApp(),
      ),
    );
    expect(find.text('Home'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsWidgets);
  });

  testWidgets('key failure blocks routes and retry can open them', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageBootstrapProvider.overrideWith((ref) async {
            if (++attempts == 1) {
              throw const StoreException(StoreFailure.keyUnavailable);
            }
          }),
        ],
        child: const RuffleApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Secure storage unavailable'), findsOneWidget);
    expect(
      find.textContaining('existing data has not been replaced'),
      findsOneWidget,
    );
    expect(find.text('Home'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Home'), findsWidgets);
  });

  test(
    'bootstrap propagates key failure from the application database',
    () async {
      final container = ProviderContainer(
        overrides: [
          applicationDatabaseProvider.overrideWith(
            (ref) async =>
                throw const StoreException(StoreFailure.keyUnavailable),
          ),
        ],
      );
      addTearDown(container.dispose);
      await expectLater(
        container.read(storageBootstrapProvider.future),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.keyUnavailable,
          ),
        ),
      );
    },
  );
}
