import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/security/admin_session.dart';

class SyntheticCredential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

bool rendered(bool Function(Widget) predicate) {
  var found = false;
  void visit(Element element) {
    if (predicate(element.widget)) found = true;
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

Future<void> waitFor(bool Function(Widget) predicate) async {
  final deadline = Stopwatch()..start();
  while (deadline.elapsedMilliseconds < 10000) {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    if (rendered(predicate)) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw StateError('Interactive route did not render');
}

Future<void> main() async {
  final startup = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final root = await getApplicationSupportDirectory();
    if (!root.path.contains('/com.example.ruffle.m6release/')) {
      throw StateError('Isolated M6 release package required');
    }
    final existing = await File('${root.path}/ruffle.db').exists();
    final admin = AdminSession(SyntheticCredential());
    final container = ProviderContainer(
      overrides: [adminSessionProvider.overrideWith((ref) => admin)],
    );
    runApp(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    final db = await container.read(applicationDatabaseProvider.future);
    await waitFor((widget) => widget is MediaSurface);
    if (!rendered(
      (widget) => widget is FilledButton && widget.onPressed != null,
    )) {
      throw StateError('Home action unavailable');
    }
    startup.stop();
    debugPrint(
      'M6_STARTUP_HOME existing_database=$existing dart_main_to_interactive_us=${startup.elapsedMicroseconds}',
    );
    if (startup.elapsedMilliseconds > 3000) {
      throw StateError('Interactive home exceeds target');
    }
    await admin.authenticate();
    if ((await db.playCatalog.list()).events.isEmpty) {
      final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      await db.adminMutations.execute((tx) async {
        for (var i = 0; i < 50; i++) {
          final number = i.toString().padLeft(2, '0');
          await tx.execute(
            "INSERT INTO events VALUES (?,?,'org','',?,NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
            ['m6-$number', 'Synthetic startup $number', date],
          );
          await tx.execute('INSERT INTO ticket_ranges VALUES (?,0,1,100)', [
            'm6-$number',
          ]);
        }
      });
    }
    final router = container.read(routerProvider);
    final samples = <int>[];
    for (var i = 0; i < 10; i++) {
      router.go('/home');
      await waitFor((widget) => widget is MediaSurface);
      final clock = Stopwatch()..start();
      router.go('/play');
      await waitFor(
        (widget) => widget is Text && widget.data == 'Synthetic startup 00',
      );
      samples.add(clock.elapsedMicroseconds);
    }
    samples.sort();
    debugPrint(
      'M6_STARTUP_WARM_LIST samples=10 events=50 p50_us=${samples[4]} p95_us=${samples[9]} max_us=${samples.last}',
    );
    if (samples.last > 500000) throw StateError('Warm list exceeds target');
    debugPrint('M6_STARTUP_PASS');
  } catch (error, stack) {
    debugPrint('M6_STARTUP_FAILED $error');
    debugPrintStack(stackTrace: stack);
  }
}
