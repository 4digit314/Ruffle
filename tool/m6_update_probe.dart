import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/security/admin_session.dart';

import 'm6_probe_support.dart';

class _SyntheticCredential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

/// A small ordinary update rehearsal, not a stress or final-signing acceptance.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final errors = <String>[];
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
    original?.call(details);
  };
  try {
    const stage = String.fromEnvironment('RUFFLE_M6_UPDATE_STAGE');
    require(stage == 'seed' || stage == 'verify', 'Explicit update stage');
    final root = await getApplicationSupportDirectory();
    require(
      root.path.contains('/com.example.ruffle.m6release/'),
      'Isolated M6 package required',
    );
    final checkpoint = File('${root.path}/m6-update-checkpoint.json');
    final envelope = File('${root.parent.path}/files/database-key-envelope-v1');
    if (stage == 'seed') {
      require(!await checkpoint.exists(), 'Fresh fixture required');
      require(
        !await File('${root.path}/ruffle.db').exists(),
        'Fresh store required',
      );
    } else {
      require(await checkpoint.exists(), 'Update must preserve checkpoint');
      require(await envelope.exists(), 'Update must preserve key envelope');
    }
    final admin = AdminSession(_SyntheticCredential());
    final container = ProviderContainer(
      overrides: [adminSessionProvider.overrideWith((ref) => admin)],
    );
    runApp(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    final db = await container.read(applicationDatabaseProvider.future);
    await admin.authenticate();
    await waitUntil(
      () => hasText('Ready for the next winning ticket'),
      'real Home',
    );
    final router = container.read(routerProvider);

    Future<Map<String, Object?>> logicalState(String runId) async {
      // Entering Play intentionally locks Admin; the fixture inspector reauthenticates.
      await admin.authenticate();
      return {
        'tables': await db.adminMutations.execute(
          (tx) async => {
            for (final entry in {
              'events': 'SELECT * FROM events ORDER BY id',
              'ranges': 'SELECT * FROM ticket_ranges ORDER BY event_id,ordinal',
              'guests': 'SELECT * FROM guests ORDER BY id',
              'media': 'SELECT * FROM media_assets ORDER BY id',
              'assignments': 'SELECT * FROM media_assignments ORDER BY owner_type,owner_id,role,position',
              'settings': 'SELECT * FROM settings ORDER BY scope,scope_id',
              'runs': 'SELECT * FROM raffle_runs ORDER BY id',
              'pool':
                  'SELECT * FROM remaining_tickets ORDER BY run_id,position',
              'draws': 'SELECT * FROM draws ORDER BY run_id,ordinal',
              'intents': 'SELECT * FROM draw_intents ORDER BY request_id',
            }.entries)
              entry.key: await tx.select(entry.value),
          },
        ),
        'media_sha256': await db.adminMutations.execute((tx) async {
          final chunks = await tx.select(
            "SELECT bytes FROM media_chunks WHERE asset_id='update-image' ORDER BY chunk_index",
          );
          final bytes = BytesBuilder(copy: false);
          for (final row in chunks) {
            bytes.add(row['bytes'] as Uint8List);
          }
          return sha256.convert(bytes.takeBytes()).toString();
        }),
        'envelope_sha256': sha256
            .convert(await envelope.readAsBytes())
            .toString(),
        'result_tickets': [
          for (final d in (await db.results.read(runId))!.draws) d.ticket,
        ],
      };
    }

    Future<void> stop() async {
      await activate('Stop');
      await activate('Stop presentation');
      await waitUntil(() => hasText('Results'), 'Results after Stop');
    }

    late final String runId;
    if (stage == 'seed') {
      final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      final image = (await rootBundle.load('assets/media/still.png')).buffer
          .asUint8List();
      await db.adminMutations.execute((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('update','Synthetic update rehearsal','org','',?,NULL,'UTC',0,'GB','city',2,3,'Open',0,NULL,0,1,1)",
          [date],
        );
        await tx.execute(
          "INSERT INTO ticket_ranges VALUES ('update',0,101,110)",
        );
        await tx.execute(
          "INSERT INTO media_assets (id,kind,byte_length,mime,width,height,state,created_at) VALUES ('update-image','image',?,'image/png',1280,720,'Importing',1)",
          [image.length],
        );
        for (var offset = 0; offset < image.length; offset += 256 * 1024) {
          await tx.execute(
            "INSERT INTO media_chunks VALUES ('update-image',?,?)",
            [
              offset ~/ (256 * 1024),
              Uint8List.sublistView(
                image,
                offset,
                (offset + 256 * 1024).clamp(0, image.length),
              ),
            ],
          );
        }
        await tx.execute(
          "UPDATE media_assets SET state='Ready' WHERE id='update-image'",
        );
      });
      for (final name in ['Synthetic Alpha', 'Synthetic Beta']) {
        final token = newRequestId();
        await db.guests.append('update', name, token);
        await db.guests.acknowledgeConfirmation(token);
      }
      await db.presentationDefaults.save(
        expectedVersion: 0,
        brightness: 75,
        audio: 0,
        options: const PresentationOptions(landscape: false, sound: false),
      );
      await db.mediaDefaults.replaceEventDefaults(const [
        DefaultEventMedia(
          role: 'background',
          position: 0,
          assetId: 'update-image',
        ),
      ], expectedVersion: 0);
      final run = await db.enterPlay(
        (await db.playCatalog.lookup('update'))!,
        newRequestId(),
      );
      runId = run.id;
      router.go('/presentation/$runId');
      for (var ordinal = 0; ordinal < 2; ordinal++) {
        await activate('Spin');
        await waitUntil(
          () => hasText('Acknowledge result'),
          'committed result',
        );
        if (ordinal == 0) {
          await activate('Acknowledge result');
          await waitUntil(() => hasText('Spin'), 'acknowledged first result');
        }
      }
      await stop();
      final snapshot = (await db.presentationSnapshots.read(runId))!;
      require(
        snapshot.drawCount == 2 && snapshot.pendingTicket != null,
        'Two results, second pending',
      );
      await checkpoint.writeAsString(
        jsonEncode({
          'run_id': runId,
          'pending_ticket': snapshot.pendingTicket,
          'pending_draw_id': snapshot.pendingDrawId,
          'state': await logicalState(runId),
        }),
        flush: true,
      );
      require(errors.isEmpty, 'No Flutter errors: $errors');
      debugPrint(
        'M6_UPDATE_SEEDED guests=2 draws=2 remaining_tickets=8 pending=true encrypted_image=true',
      );
    } else {
      final expected =
          jsonDecode(await checkpoint.readAsString()) as Map<String, dynamic>;
      runId = expected['run_id'] as String;
      require(
        jsonEncode(await logicalState(runId)) == jsonEncode(expected['state']),
        'Records, snapshot, pool, order, media and envelope preserved',
      );
      final snapshot = (await db.presentationSnapshots.read(runId))!;
      require(
        snapshot.pendingTicket == expected['pending_ticket'] &&
            snapshot.pendingDrawId == expected['pending_draw_id'] &&
            snapshot.drawCount == 2,
        'Pending identity preserved',
      );
      final run = await db.enterPlay(
        (await db.playCatalog.lookup('update'))!,
        newRequestId(),
      );
      require(run.id == runId && run.resumed, 'Resume reuses existing run');
      router.go('/presentation/$runId');
      await waitUntil(
        () => hasText('Acknowledge result'),
        'pending result shown',
      );
      await waitUntil(
        () =>
            elementWhere((w) {
              if (w is! Image) return false;
              var provider = w.image;
              while (provider is ResizeImage) {
                provider = provider.imageProvider;
              }
              return provider is MemoryImage;
            }) !=
            null,
        'encrypted image loaded',
      );
      await stop();
      require(
        jsonEncode(await logicalState(runId)) == jsonEncode(expected['state']),
        'Resume/Stop did not redraw or alter protected state',
      );
      require(errors.isEmpty, 'No Flutter errors: $errors');
      debugPrint(
        'M6_UPDATE_VERIFIED guests=2 draws=2 remaining_tickets=8 pending_identity=true frozen_settings=true media_hash=true envelope_hash=true resume_stop=true',
      );
    }
    require(errors.isEmpty, 'No Flutter errors: $errors');
  } catch (error, stack) {
    debugPrint('M6_UPDATE_FAILED $error');
    debugPrintStack(stackTrace: stack);
  } finally {
    FlutterError.onError = original;
  }
}
