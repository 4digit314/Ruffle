import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/media/application/media_library.dart';
import 'package:ruffle/features/media/platform/local_media_picker.dart';
import 'package:ruffle/features/media/presentation/media_library_screen.dart';
import 'package:ruffle/security/admin_session.dart';

import 'event_management_ui_test.dart' as fixture;
import 'm5_presentation_checks.dart';
import 'm5_operator_checks.dart';

/// A real H.264 file plus an ISO BMFF free box, generated one chunk at a time.
class PaddedVideoSource implements MediaImportSource {
  PaddedVideoSource(this.source, this.originalLength);
  final LocalMediaSource source;
  final int originalLength;
  int padding = 0;
  bool ended = false;
  @override
  Future<MediaDescription> inspect() => source.inspect();
  @override
  Future<Uint8List?> next() async {
    if (!ended) {
      final bytes = await source.next();
      if (bytes != null) return bytes;
      ended = true;
    }
    final total = maximumImportBytes - originalLength;
    if (padding == total) return null;
    final chunk = Uint8List((total - padding).clamp(0, 256 * 1024));
    if (padding == 0) {
      ByteData.sublistView(chunk).setUint32(0, total);
      chunk.setRange(4, 8, [102, 114, 101, 101]);
    }
    padding += chunk.length;
    return chunk;
  }

  @override
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int, int) read,
  ) => source.verifyStored(read);
  @override
  Future<void> close() => source.close();
}

class CorruptedSource implements MediaImportSource {
  CorruptedSource(this.source);
  final LocalMediaSource source;
  bool first = true;
  @override
  Future<MediaDescription> inspect() => source.inspect();
  @override
  Future<Uint8List?> next() async {
    final bytes = await source.next();
    if (first && bytes != null) {
      first = false;
      return Uint8List(bytes.length);
    }
    return bytes;
  }

  @override
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int, int) read,
  ) => source.verifyStored(read);
  @override
  Future<void> close() => source.close();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ruffle/media_import');
  Future<LocalMediaSource> source(String name) async => LocalMediaSource(
    (await channel.invokeMapMethod<String, Object?>('fixture', name))!,
  );
  testWidgets(
    'Galaxy validates local media, imports encrypted chunks and retains Ready assets',
    (tester) async {
      final directory = await (await getTemporaryDirectory()).createTemp(
        'ruffle-m5-import-',
      );
      final session = AdminSession(fixture.Credential());
      await session.authenticate();
      final db = await ApplicationDatabase.open(
        directory: directory,
        keys: fixture.Keys(),
        session: session,
        space: const PlatformDatabaseSpaceProbe(),
      );
      ProviderContainer? container;
      try {
        final ids = <String>[];
        for (final name in ['still', 'drift', 'aurora', 'gif']) {
          final selected = await source(name);
          final metadata = await selected.inspect();
          expect(metadata.thumbnail, isNotEmpty);
          final id = await db.mediaLibrary.import(selected);
          ids.add(id);
          debugPrint(
            'M5_IMPORT $name ${metadata.width}x${metadata.height} ${metadata.byteLength} bytes ${metadata.durationMs} ms',
          );
        }
        expect(
          (await db.mediaLibrary.list()).map((asset) => asset.id).toSet(),
          ids.toSet(),
        );
        expect(await db.mediaLibrary.import(await source('drift')), ids[1]);
        await expectLater(
          db.mediaLibrary.import(CorruptedSource(await source('drift'))),
          throwsA(isA<PlatformException>()),
        );
        final token = MediaImportCancellation();
        await expectLater(
          db.mediaLibrary.import(
            await source('aurora'),
            cancellation: token,
            progress: (_, _) => token.cancel(),
          ),
          throwsA(isA<MediaImportCancelled>()),
        );
        for (final name in [
          'unsupported',
          'oversize',
          'gif-long',
          'gif-wide',
          'hevc',
        ]) {
          await expectLater(source(name), throwsA(isA<PlatformException>()));
        }
        expect(await db.mediaLibrary.list(), hasLength(4));
        container = ProviderContainer(
          overrides: [
            adminSessionProvider.overrideWith((ref) => session),
            applicationDatabaseProvider.overrideWith((ref) async => db),
          ],
        );
        WidgetController.hitTestWarningShouldBeFatal = true;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: const Scaffold(body: MediaLibraryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (
          var i = 0;
          i < 100 && find.textContaining('Imported media:').evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.ensureVisible(find.text('Choose local media'));
        expect(find.text('Choose local media'), findsOneWidget);
        expect(find.textContaining('Imported media:'), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint(
          'M5_IMPORT_UI_PASS ready=${(await db.mediaLibrary.list()).length}',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        container = null;
        final maximumMetadata = (await channel.invokeMapMethod<String, Object?>(
          'fixture',
          'drift',
        ))!;
        final originalLength = maximumMetadata['byteLength'] as int;
        maximumMetadata['byteLength'] = maximumImportBytes;
        final maximumId = await db.mediaLibrary.import(
          PaddedVideoSource(LocalMediaSource(maximumMetadata), originalLength),
        );
        expect(
          (await db.mediaLibrary.list())
              .firstWhere((item) => item.id == maximumId)
              .byteLength,
          maximumImportBytes,
        );
        debugPrint('M5_MAXIMUM_IMPORT_PASS bytes=$maximumImportBytes');
        ids.add(maximumId);
        final cancelledMetadata = (await channel
            .invokeMapMethod<String, Object?>('fixture', 'drift'))!;
        final originalCancelledLength = cancelledMetadata['byteLength'] as int;
        cancelledMetadata['byteLength'] = maximumImportBytes;
        final maxCancellation = MediaImportCancellation();
        await expectLater(
          db.mediaLibrary.import(
            PaddedVideoSource(
              LocalMediaSource(cancelledMetadata),
              originalCancelledLength,
            ),
            cancellation: maxCancellation,
            progress: (received, _) {
              if (received >= 4 * 1024 * 1024) maxCancellation.cancel();
            },
          ),
          throwsA(isA<MediaImportCancelled>()),
        );
        expect(await db.mediaLibrary.list(), hasLength(5));
        debugPrint('M5_MAXIMUM_CANCEL_PASS');
        await checkPresentation(tester, db, session, ids);
        if (const bool.fromEnvironment('RUFFLE_M5_MANUAL')) {
          await checkOperator(tester);
        }
      } finally {
        WidgetController.hitTestWarningShouldBeFatal = false;
        await tester.pumpWidget(const SizedBox.shrink());
        container?.dispose();
        await channel.invokeMethod<void>('cancel');
        await db.close();
        session.dispose();
        await directory.delete(recursive: true);
      }
    },
  );
}
