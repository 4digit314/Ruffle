import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/feasibility/playback_gate.dart';

void main() {
  test(
    'rejects old requests and late replies after seek or replacement',
    () async {
      final gate = PlaybackGate()
        ..start('one')
        ..update('one', 1);
      final delayed = Completer<Uint8List>();
      final pending = gate.read('one', 1, () => delayed.future);
      gate.update('one', 2);
      delayed.complete(Uint8List.fromList([1]));
      await expectLater(pending, throwsStateError);
      var called = false;
      await expectLater(
        gate.read('one', 1, () async {
          called = true;
          return Uint8List(0);
        }),
        throwsStateError,
      );
      expect(called, isFalse);
      gate.start('two');
      gate.update('one', 3);
      await expectLater(
        gate.read('one', 3, () async => Uint8List(0)),
        throwsStateError,
      );
      gate.update('two', 4);
      expect(await gate.read('two', 4, () async => Uint8List.fromList([2])), [
        2,
      ]);
    },
  );
}
