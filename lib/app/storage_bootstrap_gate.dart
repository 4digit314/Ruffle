import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database/storage.dart';
import 'database_provider.dart';

/// The application cannot use its routes until the encrypted store is open.
final storageBootstrapProvider = FutureProvider<void>((ref) async {
  if (!ref.watch(applicationForegroundProvider)) {
    throw StateError('Application is in the background');
  }
  await ref.watch(applicationDatabaseProvider.future);
});

class StorageBootstrapGate extends ConsumerWidget {
  const StorageBootstrapGate({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(storageBootstrapProvider);
    return state.when(
      data: (_) => child,
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Secure storage unavailable',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(_message(error)),
                FilledButton(
                  onPressed: () {
                    ref.invalidate(applicationDatabaseProvider);
                    ref.invalidate(storageBootstrapProvider);
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _message(Object error) {
  if (error is StoreException) {
    return switch (error.failure) {
      StoreFailure.keyUnavailable => 'The secure key could not be accessed. Your existing data has not been replaced.',
      StoreFailure.databaseCorrupt => 'The stored data could not be read. Your existing data has not been replaced.',
      StoreFailure.unsupportedFormat =>
        'The stored data format is not supported by this version.',
      StoreFailure.storageFull => 'Free up device storage and retry.',
      StoreFailure.busy => 'Secure storage is busy. Try again.',
      StoreFailure.storageUnavailable =>
        'Device storage could not be accessed. Try again.',
    };
  }
  return 'Secure storage could not be opened. Try again.';
}
