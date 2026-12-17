import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/application_database.dart';
import '../../../platform/media_playback.dart';
import '../../media/application/bundled_media.dart';
import '../../media/application/theme_library.dart';
import '../../media/presentation/bundled_theme_scene.dart';
import '../application/media_playlist.dart';
import '../application/presentation_options.dart';
import '../application/presentation_snapshot.dart';
import '../application/playback_sources.dart';
import 'winter_glow.dart';

/// One decoder at a time. Failures retain the bundled still and never touch draws.
class MediaSurface extends StatefulWidget {
  const MediaSurface({
    required this.db,
    required this.runId,
    required this.sessionId,
    this.position,
    this.entries = const [],
    this.options = const PresentationOptions(),
    this.paused = false,
    this.revealing = false,
    this.celebration = 0,
    super.key,
  });
  final ApplicationDatabase db;
  final String runId, sessionId;
  final int? position;
  final List<PresentationMedia> entries;
  final PresentationOptions options;
  final bool paused, revealing;
  final int celebration;
  @override
  State<MediaSurface> createState() => _MediaSurfaceState();
}

class _MediaSurfaceState extends State<MediaSurface>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  MediaPlayback? player;
  late final MediaPlaylist<PresentationMedia> playlist;
  late final AnimationController orbit;
  PresentationMedia? current;
  Uint8List? image;
  Timer? timer;
  final clock = Stopwatch();
  Duration left = Duration.zero;
  bool failed = false, video = false, deferred = false;
  int epoch = 0, resumeMs = 0;
  bool foreground = true, tickerEnabled = true, started = false;
  late bool previousFrozen, previousSuspended;
  bool get suspended => widget.paused || !foreground || !tickerEnabled;
  bool get frozen => suspended || widget.revealing;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    previousFrozen = frozen;
    previousSuspended = suspended;
    orbit = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    );
    playlist = MediaPlaylist(
      widget.entries.isNotEmpty
          ? widget.entries
          : [
              if (widget.position != null)
                PresentationMedia(widget.position!, null, null, 'video', null)
              else
                PresentationMedia(
                  0,
                  null,
                  widget.runId.isEmpty
                      ? 'ruffle.winter.v1.evening'
                      : 'ruffle.still',
                  'bundled',
                  null,
                ),
            ],
      mode: widget.options.mode,
      identity: (item) => item.assetId ?? item.bundledKey ?? item.position,
    );
    current = playlist.advance();
    if (!suspended) unawaited(open());
  }

  void discardPlayer() {
    player?.removeListener(changed);
    player?.dispose();
    player = null;
  }

  Future<PlaybackSource> sourceFor(
    PresentationMedia item, {
    required bool videoOnly,
  }) => widget.runId.isEmpty
      ? widget.db.playbackSources.openHome(item.position)
      : widget.db.playbackSources.openVideo(
          videoOnly: videoOnly,
          runId: widget.runId,
          sessionId: widget.sessionId,
          role: 'background',
          position: item.position,
        );

  Future<void> open({bool resume = false}) async {
    started = true;
    final token = ++epoch;
    timer?.cancel();
    clock.reset();
    discardPlayer();
    if (!resume) {
      image = null;
      failed = false;
      resumeMs = 0;
      left = Duration(milliseconds: current!.dwellMs ?? widget.options.dwellMs);
    }
    final item = current!;
    final bundled = BundledMedia.lookup(item.bundledKey);
    video = item.kind == 'video' || bundled?.kind == BundledMediaKind.video;
    try {
      if (video) {
        if (!Platform.isAndroid) throw StateError('Player unavailable');
        final playback = MediaPlayback();
        player = playback;
        playback.addListener(changed);
        await playback.configure(
          loop: widget.options.mode == MediaSelectionMode.single,
          crop: widget.options.crop,
        );
        if (!mounted || token != epoch) return;
        if (bundled != null) {
          await playback.playBundled(bundled.key);
        } else {
          final source = await sourceFor(item, videoOnly: true);
          if (!mounted || token != epoch) {
            source.close();
            return;
          }
          await playback.play(source);
        }
        if (resumeMs > 0) await playback.seek(resumeMs);
        if (suspended) await playback.pause();
      } else if (item.assetId != null) {
        final source = await sourceFor(item, videoOnly: false);
        try {
          final bytes = BytesBuilder(copy: false);
          for (
            var offset = 0;
            offset < source.byteLength;
            offset += 256 * 1024
          ) {
            if (!mounted || token != epoch || suspended) return;
            bytes.add(
              await source.read(
                offset,
                (source.byteLength - offset).clamp(0, 256 * 1024),
                generation: source.generation,
              ),
            );
          }
          image = bytes.takeBytes();
        } finally {
          source.close();
        }
      }
      if (!mounted || token != epoch) return;
      if (!video) schedule();
      setState(() {});
    } catch (_) {
      if (!mounted || token != epoch) return;
      discardPlayer();
      setState(() {
        failed = true;
        video = false;
        image = null;
      });
    }
  }

  void schedule() {
    if (frozen || widget.options.mode == MediaSelectionMode.single || failed) {
      return;
    }
    timer?.cancel();
    clock.start();
    timer = Timer(left, advance);
  }

  void advance() {
    if (!mounted) return;
    if (frozen) {
      deferred = true;
      return;
    }
    deferred = false;
    current = playlist.advance();
    unawaited(open());
  }

  void changed() {
    if (!mounted) return;
    if (player?.playbackState == 'error') {
      setState(() {
        failed = true;
        video = false;
      });
    } else if (player?.playbackState == 'ended' &&
        widget.options.mode != MediaSelectionMode.single) {
      advance();
    }
  }

  @override
  void didUpdateWidget(MediaSurface old) {
    super.didUpdateWidget(old);
    reconcile();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    tickerEnabled = TickerMode.valuesOf(context).enabled;
    reconcile();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => foreground = state == AppLifecycleState.resumed);
    reconcile();
  }

  void reconcile() {
    if (frozen && !previousFrozen) {
      timer?.cancel();
      clock.stop();
      left = left - clock.elapsed;
      if (left.isNegative) left = Duration.zero;
      clock.reset();
    }
    if (suspended && !previousSuspended) {
      ++epoch;
      orbit.stop();
      if (video) unawaited(pauseVideo());
    } else if (!suspended && previousSuspended) {
      if (!started || failed) {
        unawaited(open());
      } else if (video) {
        unawaited(open(resume: true));
      } else if (image == null && current!.assetId != null) {
        unawaited(open(resume: true));
      }
    }
    if (!frozen && previousFrozen) {
      if (deferred) {
        advance();
      } else if (!video) {
        schedule();
      }
    }
    previousFrozen = frozen;
    previousSuspended = suspended;
  }

  Future<void> pauseVideo() async {
    final playback = player;
    if (playback == null) return;
    try {
      await playback.pause();
      resumeMs = await playback.position();
    } catch (_) {}
    if (suspended && identical(playback, player)) discardPlayer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ++epoch;
    timer?.cancel();
    discardPlayer();
    orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fit = widget.options.crop ? BoxFit.cover : BoxFit.contain;
    Widget still() => Image.asset(
      'assets/media/still.png',
      fit: fit,
      excludeFromSemantics: true,
    );
    if (failed || current?.bundledKey == 'ruffle.still') return still();
    // Retain the M6 key without replacing the newer compiled theme router.
    if (current?.bundledKey == 'ruffle.winter') {
      return WinterGlow(
        paused: frozen,
        reducedMotion: widget.options.reducedMotion,
      );
    }
    final theme = ThemeLibrary.lookup(current?.bundledKey);
    if (theme != null) {
      orbit.stop();
      return BundledThemeScene(
        entry: theme,
        paused: suspended,
        revealing: widget.revealing,
        reducedMotion: widget.options.reducedMotion,
        celebration: widget.celebration,
      );
    }
    if (video && Platform.isAndroid) {
      return const AndroidView(
        viewType: 'ruffle/media_surface',
        creationParamsCodec: StandardMessageCodec(),
      );
    }
    if (image != null) {
      return TickerMode(
        enabled: !suspended,
        child: Image.memory(
          image!,
          gaplessPlayback: true,
          fit: fit,
          cacheWidth: current?.kind == 'animation' ? 1024 : 1920,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => still(),
        ),
      );
    }
    if (current?.bundledKey == 'ruffle.motion') {
      if (!frozen &&
          !widget.options.reducedMotion &&
          !MediaQuery.disableAnimationsOf(context)) {
        if (!orbit.isAnimating) orbit.repeat();
      } else {
        orbit.stop();
      }
      return AnimatedBuilder(
        animation: orbit,
        builder: (_, _) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1 + 2 * orbit.value, -1),
              end: Alignment(1 - 2 * orbit.value, 1),
              colors: const [
                Color(0xff0a1732),
                Color(0xff194862),
                Color(0xff251d45),
              ],
            ),
          ),
        ),
      );
    }
    return still();
  }
}
