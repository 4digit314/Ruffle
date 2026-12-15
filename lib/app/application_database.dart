import 'dart:io';

import '../data/database/storage.dart';
import '../features/media/application/media_library.dart';
import '../security/admin_mutation_executor.dart';
import '../security/admin_session.dart';
import '../presentation/presentation_coordinator.dart';
import '../presentation/android_presentation_platform.dart';
import '../features/events/application/event_service.dart';
import '../features/events/application/event_lifecycle_service.dart';
import '../features/registration/application/guest_service.dart';
import '../features/raffle/application/play_catalog.dart';
import '../features/raffle/application/playback_sources.dart';
import '../features/raffle/application/draw_service.dart';
import '../features/raffle/application/media_defaults_service.dart';
import '../features/raffle/application/presentation_defaults_service.dart';
import '../features/raffle/application/presentation_snapshot.dart';
import '../features/raffle/application/raffle_start_service.dart';
import '../features/raffle/application/request_id.dart';
import '../features/raffle/application/raffle_results.dart';

/// Owns one encrypted store and exposes administrator writes through a guard.
/// Lifecycle coordination and participant-facing operations are separate work.
final class ApplicationDatabase {
  ApplicationDatabase._(
    this._database,
    AdminSession session,
    this._directory,
    this._space,
    PresentationPlatform platform,
  ) : adminMutations = AdminMutationExecutor(_database, session),
      events = EventService(
        AdminMutationExecutor(_database, session),
        now: DateTime.now,
      ),
      lifecycle = EventLifecycleService(
        AdminMutationExecutor(_database, session),
        now: DateTime.now,
      ),
      guests = GuestService(
        _database,
        AdminMutationExecutor(_database, session),
        now: DateTime.now,
      ),
      mediaDefaults = MediaDefaultsService(
        AdminMutationExecutor(_database, session),
        now: DateTime.now,
      ),
      presentationDefaults = PresentationDefaultsService(
        AdminMutationExecutor(_database, session),
        now: DateTime.now,
      ),
      presentationSnapshots = PresentationSnapshotService(_database),
      results = RaffleResultsService(_database),
      playCatalog = PlayCatalog(_database, now: DateTime.now),
      raffleStart = RaffleStartService(_database, now: DateTime.now),
      presentation = PresentationCoordinator(_database, platform) {
    mediaLibrary = MediaLibrary(
      _database,
      session,
      availableBytes: () => _space.availableBytes(_directory.path),
    );
    playbackSources = PlaybackSources(
      _database,
      foreground: () => presentation.isForeground,
      epoch: () => presentation.mediaEpoch,
    );
    draws = DrawService(
      _database,
      now: DateTime.now,
      foreground: () => presentation.isForeground,
    );
  }

  final EncryptedDatabase _database;
  final Directory _directory;
  final DatabaseSpaceProbe _space;
  final AdminMutationExecutor adminMutations;
  final EventService events;
  final EventLifecycleService lifecycle;
  final GuestService guests;
  final MediaDefaultsService mediaDefaults;
  final PresentationDefaultsService presentationDefaults;
  final PresentationSnapshotService presentationSnapshots;
  final RaffleResultsService results;
  final PlayCatalog playCatalog;
  final RaffleStartService raffleStart;
  final PresentationCoordinator presentation;
  late final MediaLibrary mediaLibrary;
  late final DrawService draws;
  late final PlaybackSources playbackSources;
  Future<void> _admissionTail = Future.value();

  static Future<ApplicationDatabase> open({
    required Directory directory,
    required DatabaseKeyStore keys,
    required AdminSession session,
    DatabaseSpaceProbe space = const PlatformDatabaseSpaceProbe(),
    PresentationPlatform platform = const AndroidPresentationPlatform(),
  }) async {
    final db = await EncryptedDatabase.open(
      File('${directory.path}${Platform.pathSeparator}ruffle.db'),
      keys,
      space: space,
    );
    try {
      await MediaLibrary.cleanInterrupted(db);
      return ApplicationDatabase._(db, session, directory, space, platform);
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  /// Serialize admission through lease acquisition so competing starts cannot
  /// lock two events after observing the same empty presentation lease.
  Future<StartedRun> enterPlay(PlayEvent event, String requestId) {
    final result = _admissionTail.then((_) async {
      await ensurePlaySpace();
      final current = await playCatalog.preview(event.id);
      final isCommittedRetry =
          event.kind == PlayKind.start &&
          event.runId == null &&
          current?.event.runId == requestId &&
          current?.event.version == event.version + 1;
      if (current == null ||
          (!isCommittedRetry &&
              (current.event.version != event.version ||
                  current.event.runId != event.runId)) ||
          !supportsAndroidPlayback(current)) {
        throw StateError('Event or media is no longer ready');
      }
      await presentation.ensureAvailableForRun(current.event.runId);
      final run = await raffleStart.start(
        event.id,
        event.version,
        requestId,
        requireAndroidPlayback: true,
      );
      final saved = await presentationSnapshots.read(run.id);
      if (saved == null) {
        throw StateError('Saved raffle failed integrity checks');
      }
      var session = saved.sessionId;
      if (session == null) {
        session = newRequestId();
        await presentation.acquire(
          session,
          run.id,
          DateTime.now().toUtc().millisecondsSinceEpoch,
        );
        await presentation.prepareFromSnapshot(session);
        await presentation.begin(session);
      } else if (saved.sessionMode == 'Paused' ||
          saved.sessionMode == 'Recovery') {
        await presentation.resume(session);
        await presentation.prepareFromSnapshot(session);
        await presentation.begin(session);
      } else if (saved.sessionMode == 'Preparing') {
        await presentation.prepareFromSnapshot(session);
        await presentation.begin(session);
      } else if (saved.sessionMode != 'Running') {
        throw StateError('Presentation is unavailable');
      }
      return run;
    });
    _admissionTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  /// Conservative preflight; the draw transaction still handles write errors.
  Future<void> ensurePlaySpace() async {
    final available = await _space.availableBytes(_directory.path);
    if (available < 256 * 1024 * 1024) {
      throw const StoreException(StoreFailure.storageFull);
    }
  }

  Future<void> close() {
    mediaLibrary.cancelActive();
    return _database.close();
  }
}
