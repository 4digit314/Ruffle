import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/raffle/application/media_playlist.dart';

void main() {
  test('single and ordered playlists advance predictably', () {
    final single = MediaPlaylist(
      ['a', 'b'],
      mode: MediaSelectionMode.single,
      identity: (value) => value,
    );
    expect([single.advance(), single.advance()], ['a', 'a']);
    final ordered = MediaPlaylist(
      ['a', 'b'],
      mode: MediaSelectionMode.ordered,
      identity: (value) => value,
    );
    expect(
      [ordered.advance(), ordered.advance(), ordered.advance()],
      ['a', 'b', 'a'],
    );
  });
  test('random playlist avoids immediate identical references, including duplicates', () {
    final values = [0, 0, 2, 0];
    final playlist = MediaPlaylist(
      ['a', 'a', 'b', 'c'],
      mode: MediaSelectionMode.random,
      identity: (value) => value,
      sample: (_) => values.removeAt(0),
    );
    final picks = [
      playlist.advance(),
      playlist.advance(),
      playlist.advance(),
      playlist.advance(),
    ];
    expect(picks, ['a', 'b', 'c', 'a']);
    final same = MediaPlaylist(
      ['a', 'a'],
      mode: MediaSelectionMode.random,
      identity: (value) => value,
      sample: (_) => 0,
    );
    expect([same.advance(), same.advance()], ['a', 'a']);
  });
  test('empty lists and invalid random values fail closed', () {
    expect(
      () => MediaPlaylist<String>(
        [],
        mode: MediaSelectionMode.single,
        identity: (value) => value,
      ),
      throwsArgumentError,
    );
    final playlist = MediaPlaylist(
      ['a', 'b'],
      mode: MediaSelectionMode.random,
      identity: (value) => value,
      sample: (maximum) => maximum,
    );
    expect(playlist.advance, throwsStateError);
    expect(playlist.current, isNull);
  });
}
