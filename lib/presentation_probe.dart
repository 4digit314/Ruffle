import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class PresentationProbe extends StatefulWidget {
  const PresentationProbe({super.key});

  @override
  State<PresentationProbe> createState() => _PresentationProbeState();
}

class _PresentationProbeState extends State<PresentationProbe>
    with WidgetsBindingObserver {
  static const channel = MethodChannel('ruffle/wp05');
  Map<Object?, Object?> status = {};
  String message = 'Inspecting device capabilities';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    try {
      final value = await channel.invokeMapMethod<Object?, Object?>('inspect');
      if (mounted) {
        setState(() {
          status = value ?? {};
          message = 'Device inspected';
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          status = {};
          message = 'Inspection failed: ${error.code}';
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          status = {};
          message = 'Device probe unavailable on this platform';
        });
      }
    }
  }

  Future<void> action(String name) async {
    try {
      await channel.invokeMethod<Object?>(name);
      await refresh();
      if (mounted && name == 'sound') {
        setState(
          () => message = 'Sound request accepted; confirm audibility manually',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => message = 'Action failed: ${error.code}');
    } on MissingPluginException {
      if (mounted) {
        setState(() => message = 'Device probe unavailable on this platform');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = status['active'];
    final granted = status['dndAccess'];
    return Scaffold(
      appBar: AppBar(title: const Text('Presentation device probe')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(message),
            Text(
              'Brightness / immersive request: ${status['windowStatus'] ?? "Unknown"}; visually verify the bars.',
            ),
            Text(
              'App sound request: ${status['soundStatus'] ?? "Unknown"}; system sound: ${status['systemSoundStatus'] ?? "Unknown"}.',
            ),
            Text(
              'DND: ${status['dndStatus'] ?? "Unknown"}; manual preparation remains available.',
            ),
            Text(
              'Orientation and windowing: ${status['orientationStatus'] ?? "Unknown"}.',
            ),
            Text(
              'Presentation: ${active == null
                  ? "unknown"
                  : active == true
                  ? "active"
                  : "stopped or backgrounded"}',
            ),
            Text(
              'Window brightness override: ${status['brightness'] ?? "unknown"}',
            ),
            Text(
              'DND access: ${granted == null
                  ? "unknown"
                  : granted == true
                  ? "granted"
                  : "not granted"}; current filter: ${status['dndFilter'] ?? "unknown"}',
            ),
            Text(
              'Restoration: ${status['restoration'] ?? "unknown"}; DND cleanup pending: ${status['dndCleanupPending'] ?? "unknown"}',
            ),
            Text(
              'Multi-window: ${status['multiWindow'] ?? "unknown"}; orientation: ${status['orientation'] ?? "unknown"}',
            ),
            const Text(
              'The optional DND probe creates an app-owned rule. System volume, Bluetooth and auto-rotate are controlled manually.',
            ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: () => action('enter'),
                  child: const Text('Enter / Resume'),
                ),
                FilledButton(
                  onPressed: () => action('stop'),
                  child: const Text('Stop'),
                ),
                OutlinedButton(
                  onPressed: () => action('sound'),
                  child: const Text('Sound check'),
                ),
                OutlinedButton(
                  onPressed: () => action('settings'),
                  child: const Text('DND access settings'),
                ),
                OutlinedButton(
                  onPressed: () => action('dndApply'),
                  child: const Text('Apply DND probe rule'),
                ),
                OutlinedButton(
                  onPressed: refresh,
                  child: const Text('Inspect'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
