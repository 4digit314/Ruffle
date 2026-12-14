import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/platform/media_api.g.dart',
    kotlinOut: 'android/app/src/main/kotlin/com/example/ruffle/MediaApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.example.ruffle'),
  ),
)
@HostApi()
abstract class MediaHostApi {
  bool available();
  void play(String handle, int length, int generation);
  void playBundled(String handle, String key);
  void configure(bool loop, bool crop);
  void celebrate(double gain);
  int command(String handle, String operation, int value, int generation);
  void seek(int positionMs, int generation);
  int position();
  void pause();
  void resume();
  void stop();
}

@FlutterApi()
abstract class MediaBytesApi {
  @asyncCallback
  Uint8List read(String handle, int generation, int offset, int length);
  @asyncCallback
  void state(String handle, String state);
}
