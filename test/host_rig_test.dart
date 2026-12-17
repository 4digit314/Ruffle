import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/host_motion.dart';
import 'package:ruffle/features/media/application/winter_scene_contract.dart';
import 'package:ruffle/features/media/presentation/host_rig.dart';

void main() {
  testWidgets('disposing while textures prepare releases pending resources', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final artwork = HostArtwork(HostSkin.inkWash);
      final pending = artwork.prepare();
      artwork.dispose();
      await pending;
      artwork.dispose();
      expect(artwork.pictureCount, 0);
      expect(artwork.imageCount, 0);
      expect(artwork.decodedBytes, 0);
    });
  });
  test('rig actions are finite, bounded and repeat without frame history', () {
    expect(HostSkin.values.length, 3);
    for (final action in HostAction.values) {
      for (var frame = 0; frame <= 1800; frame++) {
        final pose = HostPose.at(action, frame / 1800);
        expect(
          [
            pose.leftShoulder,
            pose.leftElbow,
            pose.rightShoulder,
            pose.rightElbow,
            pose.leftHip,
            pose.leftKnee,
            pose.rightHip,
            pose.rightKnee,
            pose.bob,
            pose.x,
          ].every((v) => v.isFinite),
          isTrue,
        );
        expect(pose.opacity, inInclusiveRange(0, 1));
        expect(pose.x.abs(), lessThanOrEqualTo(38));
      }
    }
    for (var t = 0; t < 60; t++) {
      expect(
        winterAmbientTimeline.moment(t.toDouble(), 314),
        winterAmbientTimeline.moment(t + 8 * 60 * 60.0, 314),
      );
    }
  });
  testWidgets(
    'render reusable skins, turnaround and articulated action review',
    (tester) async {
      await tester.runAsync(() async {
        final reviewFont = Platform.environment['RUFFLE_REVIEW_FONT'];
        if (reviewFont != null) {
          final font = FontLoader('M8Review')
            ..addFont(
              Future.value(
                ByteData.sublistView(await File(reviewFont).readAsBytes()),
              ),
            );
          await font.load();
        }
        final folder = Directory('build/m8-host-review');
        await folder.create(recursive: true);
        final art = [for (final skin in HostSkin.values) HostArtwork(skin)];
        for (final skin in art) {
          await skin.prepare();
          expect(skin.cacheFailed, isFalse);
          expect(skin.imageCount, 21);
          expect(skin.decodedBytes, lessThan(4 * 1024 * 1024));
          expect(skin.pictureCount, 0);
        }
        Future<void> save(
          String name,
          int width,
          int height,
          void Function(Canvas) draw,
        ) async {
          final recorder = ui.PictureRecorder();
          final c = Canvas(recorder);
          c.drawRect(
            Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
            Paint()..color = const Color(0xfff3efe7),
          );
          draw(c);
          final picture = recorder.endRecording();
          final image = await picture.toImage(width, height);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${folder.path}/$name.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
          picture.dispose();
        }

        void label(Canvas c, String text, Offset at) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: const TextStyle(
                color: Color(0xff34323b),
                fontSize: 15,
                fontFamily: 'M8Review',
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          painter.paint(c, at);
          painter.dispose();
        }

        await save('turnarounds', 1040, 1050, (c) {
          for (var s = 0; s < art.length; s++) {
            for (var v = 0; v < HostView.values.length; v++) {
              c.save();
              c.translate(v * 260 + 130, s * 350 + 225);
              c.scale(1.2);
              art[s].draw(
                c,
                HostPose.at(HostAction.idle, 0, view: HostView.values[v]),
              );
              c.restore();
              label(
                c,
                '0${[1, 2, 4][s]} · ${HostView.values[v].name}',
                Offset(v * 260 + 20, s * 350 + 325),
              );
            }
          }
        });
        for (var s = 0; s < art.length; s++) {
          await save('actions-0${[1, 2, 4][s]}', 960, 1050, (c) {
            for (var a = 0; a < HostAction.values.length; a++) {
              final action = HostAction.values[a];
              c.save();
              c.translate((a % 3) * 320 + 150, (a ~/ 3) * 350 + 225);
              c.scale(1.2);
              art[s].draw(
                c,
                HostPose.at(
                  action,
                  action == HostAction.walk
                      ? .16
                      : action.name.startsWith('enter')
                      ? .25
                      : action.name.startsWith('exit')
                      ? .75
                      : .5,
                ),
              );
              c.restore();
              label(
                c,
                action.name,
                Offset((a % 3) * 320 + 20, (a ~/ 3) * 350 + 325),
              );
            }
          });
        }
        for (var frame = 0; frame < 60; frame++) {
          final action = [
            HostAction.wave,
            HostAction.gift,
            HostAction.walk,
          ][frame ~/ 20];
          await save('motion-${frame.toString().padLeft(3, '0')}', 960, 350, (
            c,
          ) {
            for (var s = 0; s < art.length; s++) {
              c.save();
              c.translate(s * 320 + 145, 220);
              c.scale(1.15);
              art[s].draw(c, HostPose.at(action, (frame % 20) / 20));
              c.restore();
              label(
                c,
                '0${[1, 2, 4][s]} · ${action.name}',
                Offset(s * 320 + 20, 325),
              );
            }
          });
        }
        await save('expressions', 780, 350, (c) {
          for (var e = 0; e < HostExpression.values.length; e++) {
            c.save();
            c.translate(e * 260 + 120, 220);
            c.scale(1.2);
            art[0].draw(c, HostPose(expression: HostExpression.values[e]));
            c.restore();
            label(c, HostExpression.values[e].name, Offset(e * 260 + 20, 325));
          }
        });
        for (final skin in art) {
          expect(skin.imageCount, 21);
          skin.dispose();
          expect(skin.pictureCount, 0);
          expect(skin.imageCount, 0);
          skin.dispose();
        }
      });
    },
  );
}
