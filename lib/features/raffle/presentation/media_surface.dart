import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../platform/media_playback.dart';

/// Muted background playback; any player failure leaves a static background.
class MediaSurface extends StatefulWidget {
  const MediaSurface({
    required this.db,
    required this.runId,
    required this.sessionId,
    required this.position,
    super.key,
  });
  final ApplicationDatabase db;
  final String runId;
  final String sessionId;
  final int position;
  @override
  State<MediaSurface> createState() => _MediaSurfaceState();
}

class _MediaSurfaceState extends State<MediaSurface> {
  MediaPlayback? player;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    unawaited(open());
  }

  Future<void> open() async {
    if (!Platform.isAndroid) {
      if (mounted) setState(() => failed = true);
      return;
    }
    try {
      final source = await widget.db.playbackSources.openVideo(
        runId: widget.runId,
        sessionId: widget.sessionId,
        role: 'background',
        position: widget.position,
      );
      if (!mounted) {
        source.close();
        return;
      }
      final playback = MediaPlayback();
      player = playback;
      playback.addListener(changed);
      await playback.play(source);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void changed() {
    if (!mounted) return;
    setState(() {
      if (player?.playbackState == 'error') failed = true;
    });
  }

  @override
  void dispose() {
    player?.removeListener(changed);
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => failed
      ? const ColoredBox(color: Colors.black)
      : Semantics(
          label: player?.playbackState == 'ready'
              ? 'Background video playing'
              : 'Background video loading',
          child: const AndroidView(
            viewType: 'ruffle/media_surface',
            creationParamsCodec: StandardMessageCodec(),
          ),
        );
}
