import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'providers.dart';
import 'storage_bootstrap_gate.dart';

class RuffleApp extends ConsumerStatefulWidget {
  const RuffleApp({super.key});
  @override
  ConsumerState<RuffleApp> createState() => _RuffleAppState();
}

class _RuffleAppState extends ConsumerState<RuffleApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      ref.read(adminSessionProvider).lock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Ruffle',
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    routerConfig: ref.watch(routerProvider),
    builder: (context, child) =>
        StorageBootstrapGate(child: child ?? const SizedBox.shrink()),
  );
}
