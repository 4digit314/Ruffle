import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../app/database_provider.dart';
import '../application/presentation_defaults_service.dart';

class PresentationSettings extends ConsumerStatefulWidget {
  const PresentationSettings({super.key});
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
      _request = database.presentationDefaults.read();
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
  });
  final ApplicationDatabase database;
  final PresentationDefaults initial;
  final VoidCallback reload;
  @override
  State<_DefaultsEditor> createState() => _DefaultsEditorState();
}

class _DefaultsEditorState extends State<_DefaultsEditor> {
  late double brightness = widget.initial.brightness;
  late double audio = widget.initial.audio;
  bool saving = false;
  String? message;

  Future<void> save() async {
    setState(() {
      saving = true;
      message = null;
    });
    try {
      await widget.database.presentationDefaults.save(
        expectedVersion: widget.initial.version,
        brightness: brightness,
        audio: audio,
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
      const Text('Presentation defaults for new raffles'),
      Text('Brightness: ${brightness.round()}%'),
      Slider(
        value: brightness,
        min: 0,
        max: 100,
        divisions: 100,
        label: '${brightness.round()}%',
        onChanged: saving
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
        onChanged: saving ? null : (value) => setState(() => audio = value),
      ),
      const Text(
        'Changes apply to new raffles. A started raffle keeps its saved settings.',
      ),
      if (message != null) Text(message!),
      FilledButton(
        onPressed: saving ? null : save,
        child: Text(saving ? 'Saving…' : 'Save defaults'),
      ),
      TextButton(
        onPressed: saving ? null : widget.reload,
        child: const Text('Reload settings'),
      ),
    ],
  );
}
