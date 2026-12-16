// Profile-only measurement entry point. Uses the production Flutter binding,
// not the integration-test binding or its continuous frame scheduler.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_commands.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/media/presentation/winter_scene.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/security/admin_session.dart';

import 'support/frame_samples.dart';

const control = MethodChannel('ruffle/m8_test');
void event(String name, [Map<String, dynamic> data = const {}]) =>
    debugPrintSynchronously('M8_EVENT ${jsonEncode({'event': name, ...data})}');
void require(bool condition, String reason) {
  if (!condition) throw StateError(reason);
}

Future<Map<String, dynamic>> snapshot() async => Map<String, dynamic>.from(
  (await control.invokeMapMethod<String, dynamic>('snapshot'))!,
);

class _Keys implements DatabaseKeyStore {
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

class _Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String directory) async => 4000000000;
}

class _Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  try {
    require(
      binding.runtimeType == WidgetsFlutterBinding,
      'Non-production Flutter binding',
    );
    await measure(binding);
  } catch (error, stack) {
    debugPrintSynchronously('$error\n$stack');
    event('failure', {'type': error.runtimeType.toString()});
  }
}

Future<void> measure(WidgetsBinding binding) async {
  const seconds = int.fromEnvironment('RUFFLE_M8_SECONDS', defaultValue: 60);
  require(seconds >= 15 && seconds <= 1800, 'Invalid duration');
  final directory = await (await getTemporaryDirectory()).createTemp(
    'm8-probe-',
  );
  final admin = AdminSession(_Credential());
  await admin.authenticate();
  final db = await ApplicationDatabase.open(
    directory: directory,
    keys: _Keys(),
    session: admin,
    space: _Space(),
  );
  String? session;
  Map<String, dynamic>? report;
  final frames = FrameSamples();
  final hcppSupported = await HybridAndroidViewController.checkIfSupported();
  void timings(List<FrameTiming> batch) {
    for (final frame in batch) {
      frames.add(
        frame.buildDuration.inMicroseconds,
        frame.rasterDuration.inMicroseconds,
        frame.totalSpan.inMicroseconds,
      );
    }
  }

  final errors = <String>[];
  final previousError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (errors.length < 8) errors.add(details.exceptionAsString());
    FlutterError.presentError(details);
  };
  try {
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('m8','Synthetic winter raffle','org','',?,NULL,'UTC',0,'GB','city',0,1000,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('m8',0,1,100000)");
    });
    await db.presentationDefaults.save(
      expectedVersion: 0,
      brightness: 75,
      audio: 0,
      options: const PresentationOptions(
        sound: false,
        bluetoothReminder: false,
      ),
    );
    await db.mediaDefaults.replaceEventDefaults(const [
      DefaultEventMedia(
        role: 'background',
        position: 0,
        bundledKey: 'ruffle.winter.v1.evening',
      ),
    ], expectedVersion: 0);
    final run = await db.enterPlay(
      (await db.playCatalog.lookup('m8'))!,
      newRequestId(),
    );
    session = (await db.presentationSnapshots.read(run.id))!.sessionId!;
    final commands = PresentationCommands(
      runId: run.id,
      sessionId: session,
      draws: db.draws,
      snapshots: db.presentationSnapshots,
      presentation: db.presentation,
      newRequestId: newRequestId,
    );
    await commands.spin();
    await commands.acknowledge();
    runApp(
      ProviderScope(
        overrides: [
          applicationDatabaseProvider.overrideWith((ref) async => db),
        ],
        child: MaterialApp(home: PresentationScreen(runId: run.id)),
      ),
    );
    Map<String, dynamic>? ready;
    for (var attempt = 0; attempt < 80; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final data = await snapshot();
      final views = data['views'] as List;
      if (views.length == 1 &&
          views.single['active'] == true &&
          views.single['draws'] > 2) {
        ready = data;
        break;
      }
    }
    require(ready != null, 'Native scene did not become ready');
    final beforeWarmup = await snapshot();
    const warmupSeconds = 120;
    event('warmup', {'seconds': warmupSeconds});
    await Future<void>.delayed(const Duration(seconds: warmupSeconds));
    await binding.endOfFrame;
    final panels = <Element>[], backgrounds = <Element>[];
    WinterHostPainter? host;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is Card && widget.color == Colors.transparent) {
        panels.add(element);
      }
      if (widget is MediaSurface) backgrounds.add(element);
      if (widget is CustomPaint && widget.painter is WinterHostPainter) {
        host = widget.painter as WinterHostPainter;
      }
      element.visitChildElements(visit);
    }

    visit(binding.rootElement!);
    require(host != null, 'Expected one host rig');
    final artwork = host!.artwork;
    require(
      artwork.imageCount == 21 &&
          artwork.pictureCount == 0 &&
          artwork.decodedBytes < 4 * 1024 * 1024 &&
          !artwork.cacheFailed,
      'Host cache did not prepare within budget',
    );
    require(
      panels.length == 1 && backgrounds.length == 1,
      'Expected one transparent panel and media surface',
    );
    double bottom(Element element) {
      final box = element.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero).dy + box.size.height;
    }

    final gap = bottom(backgrounds.single) - bottom(panels.single);
    require(gap >= 20 && gap <= 40, 'Panel is not at the bottom');
    event('capture', {'name': 'presentation'});
    await Future<void>.delayed(const Duration(seconds: 2));
    SchedulerBinding.instance.addTimingsCallback(timings);
    final initial = await snapshot();
    final clock = Stopwatch()..start();
    event('start', {
      'seconds': seconds,
      'binding': binding.runtimeType.toString(),
      'hcppSupported': hcppSupported,
      'snapshot': initial,
    });
    final samples = <Map<String, dynamic>>[];
    var nextSample = 10;
    while (clock.elapsed.inSeconds < seconds) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (clock.elapsed.inSeconds >= nextSample) {
        final sample = {
          'seconds': clock.elapsedMilliseconds / 1000,
          ...await snapshot(),
        };
        final views = sample['views'] as List;
        require(
          views.length == 1 &&
              views.single['active'] == true &&
              views.single['particles'] == 120,
          'Native scene stopped',
        );
        require(errors.isEmpty, 'Flutter reported an error');
        samples.add(sample);
        event('sample', sample);
        nextSample += 10;
      }
    }
    final after = await snapshot();
    host = null;
    visit(binding.rootElement!);
    require(
      host != null &&
          identical(host!.artwork, artwork) &&
          artwork.imageCount == 21 &&
          artwork.pictureCount == 0,
      'Host cache changed during playback',
    );
    event('measurementEnd', {'seconds': clock.elapsedMilliseconds / 1000});
    final saved = (await db.presentationSnapshots.read(run.id))!;
    require(
      saved.drawCount == 1 && saved.pendingDrawId == null,
      'Synthetic draw changed during ambient playback',
    );
    require(errors.isEmpty, 'Flutter reported an error');
    report = {
      'binding': binding.runtimeType.toString(),
      'hcppSupported': hcppSupported,
      'warmupSeconds': warmupSeconds,
      'beforeWarmup': beforeWarmup,
      'hostCache': {
        'images': artwork.imageCount,
        'pictures': artwork.pictureCount,
        'decodedBytes': artwork.decodedBytes,
        'sameCacheAtEnd': true,
      },
      'smoke': {'transparentBottomPanel': true, 'syntheticDrawCount': 1},
      'before': initial,
      'after': after,
      'seconds': clock.elapsedMilliseconds / 1000,
      'samples': samples,
      'flutterFrames': frames.total,
      'flutterFramesOver16667us': frames.slow,
      'frameTimingScope': 'Normal Flutter pipeline; native compositor deadlines excluded; p95 uses final bounded window',
      'timingsWindowFrames': frames.count,
      'buildP95ms': frames.p95(frames.build),
      'rasterP95ms': frames.p95(frames.raster),
    };
  } finally {
    SchedulerBinding.instance.removeTimingsCallback(timings);
    FlutterError.onError = previousError;
    runApp(const SizedBox());
    await binding.endOfFrame;
    if (session != null) await db.presentation.stop(session);
    await db.close();
    admin.dispose();
    await directory.delete(recursive: true);
  }
  await control.invokeMethod<void>('saveReport', jsonEncode(report));
  event('complete', {
    'seconds': report['seconds'],
    'snapshot': report['after'],
  });
}
