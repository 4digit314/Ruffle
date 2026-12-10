import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'providers.dart';
import 'storage_bootstrap_gate.dart';
import 'database_provider.dart';

class RuffleApp extends ConsumerStatefulWidget {
  const RuffleApp({super.key});
  @override
  ConsumerState<RuffleApp> createState() => _RuffleAppState();
}

class _RuffleAppState extends ConsumerState<RuffleApp>
    with WidgetsBindingObserver {
  Future<void> _suspended = Future.value();
  bool _inBackground = false;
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
      if (!_inBackground) {
        _inBackground = true;
        _suspended = _suspended.then((_) => _suspend());
      }
    } else if (state == AppLifecycleState.resumed && _inBackground) {
      _inBackground = false;
      unawaited(_resume());
    }
  }

  Future<void> _suspend() async {
    ref.read(applicationForegroundProvider.notifier).state = false;
    try {
      final database = await ref.read(applicationDatabaseProvider.future);
      try {
        await database.presentation.background();
      } finally {
        await database.close();
      }
    } catch (_) {
      // Startup or cleanup failed; persisted intent is inspected on next open.
    }
    if (mounted) ref.invalidate(applicationDatabaseProvider);
  }

  Future<void> _resume() async {
    await _suspended;
    if (!mounted || _inBackground) return;
    ref.read(applicationForegroundProvider.notifier).state = true;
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
