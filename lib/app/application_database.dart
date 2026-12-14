import 'dart:io';

import '../data/database/storage.dart';
import '../security/admin_mutation_executor.dart';
import '../security/admin_session.dart';
import '../presentation/presentation_coordinator.dart';
import '../presentation/android_presentation_platform.dart';
import '../features/events/application/event_service.dart';
import '../features/registration/application/guest_service.dart';
import '../features/raffle/application/play_catalog.dart';
import '../features/raffle/application/playback_sources.dart';
import '../features/raffle/application/draw_service.dart';
import '../features/raffle/application/media_defaults_service.dart';
import '../features/raffle/application/presentation_defaults_service.dart';
import '../features/raffle/application/presentation_snapshot.dart';
import '../features/raffle/application/raffle_start_service.dart';

/// Owns one encrypted store and exposes administrator writes through a guard.
/// Lifecycle coordination and participant-facing operations are separate work.
final class ApplicationDatabase {
  ApplicationDatabase._(this._database, AdminSession session)
    : adminMutations = AdminMutationExecutor(_database, session),
      events = EventService(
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
      playCatalog = PlayCatalog(_database, now: DateTime.now),
      raffleStart = RaffleStartService(_database, now: DateTime.now),
      presentation = PresentationCoordinator(
        _database,
        const AndroidPresentationPlatform(),
      ) {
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
  final AdminMutationExecutor adminMutations;
  final EventService events;
  final GuestService guests;
  final MediaDefaultsService mediaDefaults;
  final PresentationDefaultsService presentationDefaults;
  final PresentationSnapshotService presentationSnapshots;
  final PlayCatalog playCatalog;
  final RaffleStartService raffleStart;
  final PresentationCoordinator presentation;
  late final DrawService draws;
  late final PlaybackSources playbackSources;

  static Future<ApplicationDatabase> open({
    required Directory directory,
    required DatabaseKeyStore keys,
    required AdminSession session,
    DatabaseSpaceProbe space = const PlatformDatabaseSpaceProbe(),
  }) async {
    final db = await EncryptedDatabase.open(
      File('${directory.path}${Platform.pathSeparator}ruffle.db'),
      keys,
      space: space,
    );
    return ApplicationDatabase._(db, session);
  }

  Future<void> close() => _database.close();
}
