import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/features/media/application/winter_clock.dart';

void main(){
  testWidgets('winter clock wraps, pauses, skips intro and bounds celebration', (tester)async{
    final clock=WinterClock();clock.repeat();
    await tester.pump(const Duration(seconds:2));
    expect(clock.frame,greaterThan(0));expect(clock.introVisible.value,isTrue);
    clock.stop();final frozen=clock.frame;
    await tester.pump(const Duration(seconds:2));expect(clock.frame,frozen);
    clock.skipIntro();expect(clock.introVisible.value,isFalse);
    clock.celebrate();expect(clock.celebrationProgress,0);
    await tester.pump(const Duration(seconds:2));expect(clock.celebrationProgress,0);
    clock.repeat();await tester.pump(const Duration(seconds:4));expect(clock.celebrationProgress,isNull);
    await tester.pump(const Duration(hours:8));expect(clock.frame,inInclusiveRange(0,1799));
    clock.reset();expect(clock.frame,0);expect(clock.introVisible.value,isTrue);
    clock.dispose();await tester.pump(const Duration(seconds:10));
  });
}
