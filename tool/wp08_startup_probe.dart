import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/app/storage_bootstrap_gate.dart';

void main() => runApp(const ProviderScope(child: StartupProbe()));

class StartupProbe extends ConsumerWidget {
  const StartupProbe({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(storageBootstrapProvider, (_, value) {
      if (value.hasValue) debugPrint('WP08 STARTUP PASS');
      if (value.hasError) debugPrint('WP08 STARTUP FAIL');
    });
    return const RuffleApp();
  }
}
