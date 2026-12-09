import '../../../core/app_error.dart';

/// A bounded event-list projection; presentation never receives database rows.
final class EventSummary {
  const EventSummary({required this.id, required this.name});
  final String id;
  final String name;
}

/// Implemented by the event application module when event storage is ready.
abstract interface class EventCatalog {
  Future<AppResult<List<EventSummary>>> list({
    required int limit,
    String? after,
  });
}
