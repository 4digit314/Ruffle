import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/admin_session.dart';

class Keys implements DatabaseKeyStore {
  String? key;
  @override
  Future<String?> read() async => key;
  @override
  Future<void> write(String value) async {
    key = value;
  }

  @override
  Future<void> syncDirectory(String path) async {}
}

class Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String path) async => 4 * 1024 * 1024 * 1024;
}

class Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('background closes storage before a foreground reopen', (
    tester,
  ) async {
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('wp09-life-'),
    ))!;
    final keys = Keys();
    final session = AdminSession(Credential());
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('ruffle/presentation'),
      (_) async => null,
    );
    Future<ApplicationDatabase> open() => ApplicationDatabase.open(
      directory: dir,
      keys: keys,
      session: session,
      space: Space(),
    );
    final first = (await tester.runAsync(open))!;
    final reopened = Completer<ApplicationDatabase>();
    var opens = 0;
    final container = ProviderContainer(
      overrides: [
        adminSessionProvider.overrideWith((ref) => session),
        applicationDatabaseProvider.overrideWith((ref) {
          opens++;
          return opens == 1 ? Future.value(first) : reopened.future;
        }),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    await tester.pumpAndSettle();
    expect(opens, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(container.read(applicationForegroundProvider), isFalse);
    ApplicationDatabase? second;
    // pump advances fake time; the database worker needs real time to close.
    for (var attempt = 0; attempt < 100 && second == null; attempt++) {
      await tester.pump(const Duration(milliseconds: 20));
      second = await tester.runAsync<ApplicationDatabase?>(() async {
        try {
          return await open();
        } on StoreException catch (error) {
          if (error.failure != StoreFailure.busy) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 100));
          return null;
        }
      });
    }
    expect(second, isNotNull, reason: 'storage did not close');
    reopened.complete(second!);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(container.read(applicationForegroundProvider), isTrue);
    expect(opens, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.runAsync(() => second!.close());
    messenger.setMockMethodCallHandler(
      const MethodChannel('ruffle/presentation'),
      null,
    );
    await tester.runAsync(() => dir.delete(recursive: true));
  });
}
