import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/presentation_defaults_service.dart';
import '../application/presentation_options.dart';
import '../application/media_playlist.dart';

class PresentationSettings extends ConsumerStatefulWidget {
  const PresentationSettings({this.eventId, super.key});
  final String? eventId;
  @override
  ConsumerState<PresentationSettings> createState() =>
      _PresentationSettingsState();
}

class _PresentationSettingsState extends ConsumerState<PresentationSettings> {
  Future<PresentationDefaults>? _request;
  ApplicationDatabase? _database;

  Future<PresentationDefaults> _load(ApplicationDatabase database) {
    if (_database != database || _request == null) {
      _database = database;
      _request = database.presentationDefaults.read(eventId: widget.eventId);
    }
    return _request!;
  }

  void _reload() => setState(() => _request = null);

  @override
  Widget build(BuildContext context) => ref
      .watch(applicationDatabaseProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Settings are unavailable.')),
        data: (database) => FutureBuilder<PresentationDefaults>(
          future: _load(database),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData) {
              return Center(
                child: TextButton(
                  onPressed: _reload,
                  child: const Text('Settings unavailable. Retry'),
                ),
              );
            }
            return _DefaultsEditor(
              key: ValueKey(snapshot.data!.version),
              database: database,
              initial: snapshot.data!,
              reload: _reload,
              eventId: widget.eventId,
            );
          },
        ),
      );
}

class _DefaultsEditor extends StatefulWidget {
  const _DefaultsEditor({
    super.key,
    required this.database,
    required this.initial,
    required this.reload,
    this.eventId,
  });
  final ApplicationDatabase database;
  final PresentationDefaults initial;
  final VoidCallback reload;
  final String? eventId;
  @override
  State<_DefaultsEditor> createState() => _DefaultsEditorState();
}

class _DefaultsEditorState extends State<_DefaultsEditor> {
  late double brightness = widget.initial.brightness;
  late double audio = widget.initial.audio;
  late MediaSelectionMode mode = widget.initial.options.mode;
  late double dwell = widget.initial.options.dwellMs / 1000;
  late bool crop = widget.initial.options.crop;
  late bool reducedMotion = widget.initial.options.reducedMotion;
  late bool landscape = widget.initial.options.landscape;
  late bool sound = widget.initial.options.sound;
  late bool reminder = widget.initial.options.bluetoothReminder;
  late String corner = widget.initial.options.counterCorner;
  bool saving = false;
  bool get disabled => saving || !widget.initial.editable;
  String? message;

  Future<void> save() async {
    setState(() {
      saving = true;
      message = null;
    });
    try {
      await widget.database.presentationDefaults.save(
        expectedVersion: widget.initial.version,
        eventId: widget.eventId,
        brightness: brightness,
        audio: audio,
        options: PresentationOptions(
          mode: mode,
          dwellMs: (dwell * 1000).round(),
          crop: crop,
          reducedMotion: reducedMotion,
          landscape: landscape,
          sound: sound,
          bluetoothReminder: reminder,
          counterCorner: corner,
        ),
      );
      if (!mounted) return;
      widget.reload();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        saving = false;
        message = 'Could not save. Reload settings and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('Settings', style: Theme.of(context).textTheme.headlineMedium),
      if (!widget.initial.editable)
        const Text('Locked event settings · read-only'),
      TextButton(
        onPressed: () => context.go('/settings/media'),
        child: const Text('Media library'),
      ),
      const Text('Presentation defaults for new raffles'),
      TextButton(
        onPressed: disabled ? null : () => context.go('/settings/assignments'),
        child: const Text('Home and event media'),
      ),
      const Text('Media'),
      DropdownButton<MediaSelectionMode>(
        value: mode,
        isExpanded: true,
        items: [
          for (final item in MediaSelectionMode.values)
            DropdownMenuItem(value: item, child: Text(item.name)),
        ],
        onChanged: disabled ? null : (value) => setState(() => mode = value!),
      ),
      Text('Still / GIF dwell: ${dwell.round()} seconds'),
      Slider(
        value: dwell,
        min: 3,
        max: 60,
        divisions: 57,
        onChanged: disabled ? null : (value) => setState(() => dwell = value),
      ),
      SwitchListTile(
        title: const Text('Crop media to fill'),
        value: crop,
        onChanged: disabled ? null : (value) => setState(() => crop = value),
      ),
      const Text('Display'),
      DropdownButton<String>(
        value: corner,
        isExpanded: true,
        items: [
          for (final item in [
            'topLeft',
            'topRight',
            'bottomLeft',
            'bottomRight',
          ])
            DropdownMenuItem(value: item, child: Text('Counter: $item')),
        ],
        onChanged: disabled ? null : (value) => setState(() => corner = value!),
      ),
      SwitchListTile(
        title: const Text('Reduced motion'),
        value: reducedMotion,
        onChanged: disabled
            ? null
            : (value) => setState(() => reducedMotion = value),
      ),
      SwitchListTile(
        title: const Text('Prefer landscape'),
        value: landscape,
        onChanged: disabled
            ? null
            : (value) => setState(() => landscape = value),
      ),
      const Text('Sound and preparation'),
      SwitchListTile(
        title: const Text('Committed result sound'),
        value: sound,
        onChanged: disabled ? null : (value) => setState(() => sound = value),
      ),
      SwitchListTile(
        title: const Text('Remind me to check speaker routing'),
        value: reminder,
        onChanged: disabled
            ? null
            : (value) => setState(() => reminder = value),
      ),
      Text('Brightness: ${brightness.round()}%'),
      Slider(
        value: brightness,
        key: const ValueKey('brightness'),
        min: 0,
        max: 100,
        divisions: 100,
        label: '${brightness.round()}%',
        onChanged: disabled
            ? null
            : (value) => setState(() => brightness = value),
      ),
      Text('App sound: ${audio.round()}%'),
      Slider(
        value: audio,
        min: 0,
        max: 100,
        divisions: 100,
        label: '${audio.round()}%',
        onChanged: disabled ? null : (value) => setState(() => audio = value),
      ),
      const Text(
        'Changes apply to new raffles. A started raffle keeps its saved settings.',
      ),
      if (message != null) Text(message!),
      FilledButton(
        onPressed: disabled ? null : save,
        child: Text(saving ? 'Saving…' : 'Save defaults'),
      ),
      TextButton(
        onPressed: disabled ? null : widget.reload,
        child: const Text('Reload settings'),
      ),
    ],
  );
}
