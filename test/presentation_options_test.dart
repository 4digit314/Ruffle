import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/raffle/application/media_playlist.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';

void main() {
  test('old snapshots have explicit defaults and all choices round trip', () {
    expect(PresentationOptions.fromJson({}).dwellMs, 10000);
    const options = PresentationOptions(
      mode: MediaSelectionMode.random,
      dwellMs: 3000,
      crop: false,
      reducedMotion: true,
      counterCorner: 'bottomLeft',
      landscape: false,
      sound: false,
    );
    expect(
      PresentationOptions.fromJson(options.toJson()).toJson(),
      options.toJson(),
    );
    expect(BundledMedia.isBackground('ruffle.celebration'), isFalse);
    expect(BundledMedia.isBackground('ruffle.drift'), isTrue);
    expect(BundledMedia.isBackground('../../private/file'), isFalse);
  });
  test('corrupt settings fail closed rather than applying unsafe defaults', () {
    for (final value in [
      {'mediaMode': 'invalid'},
      {'dwellMs': 2999},
      {'dwellMs': 60001},
      {'crop': 'yes'},
      {'reducedMotion': 1},
      {'counterCorner': 'middle'},
      {'sound': 75},
    ]) {
      expect(() => PresentationOptions.fromJson(value), throwsFormatException);
    }
  });
}
