import 'dart:math';

import 'package:country_picker/country_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../app/database_provider.dart';
import '../../../app/providers.dart';
import '../application/event_service.dart';
import '../domain/event_draft.dart';
import '../domain/event_time.dart';
import '../domain/ticket_ranges.dart';

/// Draft state is kept locally until the user saves an authenticated change.
class EventEditor extends ConsumerStatefulWidget {
  const EventEditor({this.eventId, this.cloneSource, super.key});
  final String? eventId;
  final String? cloneSource;
  @override
  ConsumerState<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends ConsumerState<EventEditor> {
  final zones = EventTimeZones();
  final fields = {
    for (final key in [
      'name',
      'organiser',
      'description',
      'date',
      'time',
      'zone',
      'country',
      'city',
      'capacity',
      'prizes',
      'start',
      'count',
      'ranges',
    ])
      key: TextEditingController(),
  };
  final form = GlobalKey<FormState>();
  late final String requestId = _uuid();
  bool loading = true, saving = false, rangeMode = false;
  int? version, offset;
  String? error;
  List<EventMediaReference> cloneMedia = const [];
  bool cloneLoaded = false;

  static String _uuid() {
    final random = Random.secure();
    final b = List.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final hex = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  @override
  void initState() {
    super.initState();
    fields['capacity']!.text = '0';
    fields['prizes']!.text = '1';
    if (widget.cloneSource != null) {
      _loadClone();
    } else if (widget.eventId == null) {
      loading = false;
    } else {
      _load();
    }
  }

  Future<void> _loadClone() async {
    try {
      final database = await ref.read(applicationDatabaseProvider.future);
      final template = await database.events.cloneTemplate(widget.cloneSource!);
      if (!mounted) return;
      final source = template.fields;
      final name = (source['name'] as String).characters.take(123).toString();
      fields['name']!.text = '$name copy';
      fields['organiser']!.text = source['organiser'] as String;
      fields['description']!.text = source['description'] as String;
      fields['zone']!.text = source['zone_id'] as String;
      fields['country']!.text = source['country_code'] as String;
      fields['city']!.text = source['city'] as String;
      fields['capacity']!.text = '${source['guest_capacity']}';
      fields['prizes']!.text = '${source['prize_count']}';
      fields['ranges']!.text = template.ranges
          .map((r) => '${r.start}-${r.end}')
          .join('\n');
      cloneMedia = template.media;
      rangeMode = true;
      cloneLoaded = true;
      ref.read(eventDraftDirtyProvider.notifier).state = true;
    } catch (_) {
      error = 'This event cannot be cloned. Return to Events and try again.';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _load() async {
    try {
      final database = await ref.read(applicationDatabaseProvider.future);
      final record = await database.events.load(widget.eventId!, zones);
      if (!mounted) return;
      final d = record.draft;
      fields['name']!.text = d.name;
      fields['organiser']!.text = d.organiser;
      fields['description']!.text = d.description;
      fields['date']!.text =
          '${d.wallTime.year.toString().padLeft(4, '0')}-${d.wallTime.month.toString().padLeft(2, '0')}-${d.wallTime.day.toString().padLeft(2, '0')}';
      fields['time']!.text =
          '${d.wallTime.hour.toString().padLeft(2, '0')}:${d.wallTime.minute.toString().padLeft(2, '0')}';
      fields['zone']!.text = d.zoneId;
      fields['country']!.text = d.countryCode;
      fields['city']!.text = d.city;
      fields['capacity']!.text = '${d.guestCapacity}';
      fields['prizes']!.text = '${d.prizeCount}';
      fields['ranges']!.text = d.tickets.ranges
          .map((r) => '${r.start}-${r.end}')
          .join('\n');
      version = record.version;
      offset = d.selectedOffset;
      rangeMode = true;
    } catch (_) {
      error = 'This event cannot be edited. Return to Events and try again.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  DateTime _wall() {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
        .firstMatch(fields['date']!.text.trim());
    final clock = RegExp(r'^(\d{2}):(\d{2})$')
        .firstMatch(fields['time']!.text.trim());
    if (match == null || clock == null) {
      throw const FormatException('Use YYYY-MM-DD and HH:mm.');
    }
    final y = int.parse(match[1]!);
    final m = int.parse(match[2]!);
    final d = int.parse(match[3]!);
    final h = int.parse(clock[1]!);
    final minute = int.parse(clock[2]!);
    final result = DateTime.utc(y, m, d, h, minute);
    if (y < 1 ||
        result.year != y ||
        result.month != m ||
        result.day != d ||
        h > 23 ||
        minute > 59) {
      throw const FormatException('Enter a valid date and time.');
    }
    return result;
  }

  String _dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  void _updateSchedule(String key, String value) {
    ref.read(eventDraftDirtyProvider.notifier).state = true;
    setState(() {
      fields[key]!.text = value;
      offset = null;
    });
  }

  Future<void> _chooseDate() async {
    final text = fields['date']!.text.trim();
    final parsed = DateTime.tryParse(text);
    DateTime today = DateTime.now();
    try {
      today = tz.TZDateTime.now(tz.getLocation(fields['zone']!.text.trim()));
    } catch (_) {
      // A time zone may not have been selected yet.
    }
    final chosen = await showDatePicker(
      context: context,
      initialDate:
          parsed != null &&
              parsed.year >= 1 &&
              parsed.year <= 9999 &&
              _dateText(parsed) == text
          ? parsed
          : today,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (chosen != null && mounted && !saving) {
      _updateSchedule('date', _dateText(chosen));
    }
  }

  TicketRanges _tickets() {
    if (!rangeMode) {
      return TicketRanges.fromCount(
        int.parse(fields['start']!.text.trim()),
        int.parse(fields['count']!.text.trim()),
      );
    }
    final lines = fields['ranges']!.text.trim().split('\n');
    return TicketRanges.fromRanges([for (final line in lines) _range(line)]);
  }

  TicketRange _range(String line) {
    final m = RegExp(r'^\s*(\d+)\s*-\s*(\d+)\s*$').firstMatch(line);
    if (m == null) {
      throw const FormatException('Enter one start-end range per line.');
    }
    return TicketRange(int.parse(m[1]!), int.parse(m[2]!));
  }

  Future<void> _changeMode(bool next) async {
    try {
      final current = _tickets();
      if (next) {
        fields['ranges']!.text = current.ranges
            .map((r) => '${r.start}-${r.end}')
            .join('\n');
      } else if (current.ranges.length == 1) {
        fields['start']!.text = '${current.ranges.single.start}';
        fields['count']!.text = '${current.count}';
      } else {
        throw const FormatException('A count cannot represent gaps.');
      }
    } catch (_) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Switch ticket input?'),
          content: const Text(
            'The current tickets cannot be converted exactly. The other input will need to be checked before saving.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Switch'),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
      if (next) {
        fields['ranges']!.clear();
      } else {
        fields['start']!.clear();
        fields['count']!.clear();
      }
    }
    if (mounted) setState(() => rangeMode = next);
  }

  Future<void> _save() async {
    if (saving || !form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      saving = true;
      error = null;
    });
    ref.read(eventSaveInProgressProvider.notifier).state = true;
    try {
      final wall = _wall();
      final validOffsets = zones.offsets(fields['zone']!.text.trim(), wall);
      if (validOffsets.isEmpty) {
        throw const FormatException(
          'That local time does not exist; choose another time.',
        );
      }
      if (validOffsets.length > 1 && !validOffsets.contains(offset)) {
        throw const FormatException(
          'This time occurs twice. Choose a UTC offset.',
        );
      }
      final draft = EventDraft(
        name: fields['name']!.text,
        organiser: fields['organiser']!.text,
        description: fields['description']!.text,
        wallTime: wall,
        zoneId: fields['zone']!.text.trim(),
        selectedOffset: validOffsets.length == 1
            ? validOffsets.single
            : offset!,
        countryCode: fields['country']!.text,
        city: fields['city']!.text,
        guestCapacity: int.parse(fields['capacity']!.text.trim()),
        prizeCount: int.parse(fields['prizes']!.text.trim()),
        tickets: _tickets(),
        zones: zones,
      );
      final db = await ref.read(applicationDatabaseProvider.future);
      if (widget.eventId == null) {
        await db.events.create(requestId, draft, media: cloneMedia);
      } else {
        await db.events.update(widget.eventId!, version!, draft);
      }
      if (mounted) {
        ref.read(eventSaveInProgressProvider.notifier).state = false;
        ref.read(eventDraftDirtyProvider.notifier).state = false;
        ref.read(eventListRevisionProvider.notifier).state++;
        context.go('/events');
      }
    } on EventWriteException catch (e) {
      error = switch (e.failure) {
        EventWriteFailure.stale => 'This event changed while you were editing. Reopen it to see the latest version.',
        EventWriteFailure.capacity =>
          'Guest capacity cannot be below the current number of guests.',
        EventWriteFailure.locked =>
          'This event is locked and can no longer be edited.',
        EventWriteFailure.closed => 'This event is closed.',
        EventWriteFailure.archived => 'This event is archived.',
        EventWriteFailure.missing => 'This event is no longer available.',
        EventWriteFailure.requestConflict =>
          'This save request conflicts with an existing event.',
      };
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not save this event. Check your entries and admin access, then try again.';
    }
    if (mounted) {
      ref.read(eventSaveInProgressProvider.notifier).state = false;
      setState(() => saving = false);
      if (error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error!)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    Widget input(
      String key,
      String label, {
      int lines = 1,
      bool required = true,
      Widget? suffixIcon,
      String? helperText,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: fields[key],
        readOnly: saving,
        maxLines: lines,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: suffixIcon,
          helperText: helperText,
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null
            : null,
        onChanged: (value) {
          ref.read(eventDraftDirtyProvider.notifier).state = true;
          if (key == 'date' || key == 'time' || key == 'zone') {
            setState(() => offset = null);
          } else if (key == 'start' ||
              key == 'count' ||
              key == 'ranges' ||
              key == 'prizes') {
            setState(() {});
          }
        },
      ),
    );
    List<int> offsets = [];
    try {
      offsets = zones.offsets(fields['zone']!.text.trim(), _wall());
    } catch (_) {}
    TicketRanges? preview;
    try {
      preview = _tickets();
    } catch (_) {}
    return AbsorbPointer(
      absorbing: saving,
      child: ExcludeFocus(
        excluding: saving,
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                widget.cloneSource != null
                    ? 'Clone event'
                    : widget.eventId == null
                    ? 'New event'
                    : 'Edit event',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              input('name', 'Event name'),
              input('organiser', 'Organiser'),
              input('description', 'Description', required: false),
              input(
                'date',
                'Date (YYYY-MM-DD)',
                suffixIcon: IconButton(
                  tooltip: 'Choose event date',
                  onPressed: saving ? null : _chooseDate,
                  icon: const Icon(Icons.calendar_today),
                ),
              ),
              input(
                'time',
                'Start time (HH:mm)',
                suffixIcon: PopupMenuButton<String>(
                  tooltip: 'Choose start time',
                  enabled: !saving,
                  initialValue: fields['time']!.text,
                  icon: const Icon(Icons.arrow_drop_down),
                  onSelected: (value) => _updateSchedule('time', value),
                  itemBuilder: (_) => [
                    for (var minute = 0; minute < 24 * 60; minute += 30)
                      PopupMenuItem(
                        value:
                            '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}',
                        child: Text(
                          '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}',
                        ),
                      ),
                  ],
                ),
              ),
              input('zone', 'IANA time zone, e.g. Europe/London'),
              if (offsets.length > 1)
                DropdownButtonFormField<int>(
                  initialValue: offsets.contains(offset) ? offset : null,
                  decoration: const InputDecoration(
                    labelText: 'Choose occurrence (UTC offset)',
                  ),
                  items: [
                    for (final value in offsets)
                      DropdownMenuItem(
                        value: value,
                        child: Text(
                          'UTC ${value >= 0 ? '+' : '-'}${(value.abs() ~/ 3600000).toString().padLeft(2, '0')}:${((value.abs() % 3600000) ~/ 60000).toString().padLeft(2, '0')}',
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    ref.read(eventDraftDirtyProvider.notifier).state = true;
                    setState(() => offset = value);
                  },
                ),
              input(
                'country',
                'Country code',
                required: false,
                helperText: 'Optional',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showCountryPicker(
                    context: context,
                    showSearch: true,
                    onSelect: (country) {
                      if (!mounted) return;
                      ref.read(eventDraftDirtyProvider.notifier).state = true;
                      setState(
                        () => fields['country']!.text = country.countryCode,
                      );
                    },
                  ),
                  child: const Text('Search countries'),
                ),
              ),
              input('city', 'City', required: false, helperText: 'Optional'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () async {
                    final city = await showSearch<String?>(
                      context: context,
                      delegate: _CitySearch(),
                    );
                    if (city != null && mounted) {
                      ref.read(eventDraftDirtyProvider.notifier).state = true;
                      setState(() => fields['city']!.text = city);
                    }
                  },
                  child: const Text('Search city suggestions'),
                ),
              ),
              input('capacity', 'Guest capacity (0–1000)'),
              input('prizes', 'Number of prizes'),
              SwitchListTile(
                title: const Text('Enter ticket ranges'),
                value: rangeMode,
                onChanged: (value) {
                  ref.read(eventDraftDirtyProvider.notifier).state = true;
                  _changeMode(value);
                },
              ),
              if (rangeMode)
                input('ranges', 'Ranges, one start-end per line', lines: 4)
              else ...[
                input('start', 'First ticket number'),
                input('count', 'Ticket count'),
              ],
              if (preview != null)
                Text(
                  '${preview.ranges.map((r) => '${r.start}–${r.end}').join(', ')} · ${preview.count} eligible tickets',
                ),
              FilledButton(
                onPressed:
                    saving ||
                        (widget.eventId != null && version == null) ||
                        (widget.cloneSource != null &&
                            (!cloneLoaded ||
                                fields['date']!.text.trim().isEmpty ||
                                fields['time']!.text.trim().isEmpty))
                    ? null
                    : _save,
                child: Text(saving ? 'Saving…' : 'Save event'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Searchable offline IANA place names; arbitrary cities remain editable.
class _CitySearch extends SearchDelegate<String?> {
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
  );
  @override
  Widget buildResults(BuildContext context) => _suggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) => _suggestions(context);
  Widget _suggestions(BuildContext context) {
    final names =
        tz.timeZoneDatabase.locations.keys
            .where((name) => name.contains('/'))
            .map((name) => name.split('/').last.replaceAll('_', ' '))
            .toSet()
            .toList()
          ..sort();
    final matches = names
        .where(
          (name) => name.toLowerCase().contains(query.trim().toLowerCase()),
        )
        .take(50)
        .toList();
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) => ListTile(
        title: Text(matches[index]),
        onTap: () => close(context, matches[index]),
      ),
    );
  }
}
