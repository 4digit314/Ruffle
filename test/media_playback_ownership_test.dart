import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/platform/media_playback.dart';

class Host extends MediaHostApi {
  String? current;
  final stopped = <String>[];
  @override
  Future<void> playBundled(String handle, String key) async {
    current = handle;
  }

  @override
  Future<int> command(
    String handle,
    String operation,
    int value,
    int generation,
  ) async {
    if (handle != current) throw StateError('Expired handle');
    if (operation == 'stop') {
      stopped.add(handle);
      current = null;
    }
    return 0;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'disposing an outgoing route cannot stop the incoming route player',
    () async {
      final host = Host();
      final first = MediaPlayback(host: host);
      await first.playBundled('ruffle.drift');
      final old = host.current!;
      final second = MediaPlayback(host: host);
      await second.playBundled('ruffle.aurora');
      final current = host.current!;
      first.dispose();
      expect(host.stopped, [old]);
      expect(host.current, current);
      await expectLater(first.seek(100), throwsStateError);
      await second.seek(100);
      expect(host.current, current);
      second.dispose();
      expect(host.stopped, [old, current]);
    },
  );
}
