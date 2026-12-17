import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'winter_scene.dart';

const labChannel = MethodChannel('ruffle/winter_lab');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scene = WinterScene.fromJson(
    await rootBundle.loadString('assets/winter.json'),
  );
  runApp(
    MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: WinterLab(scene: scene),
    ),
  );
}

class WinterLab extends StatefulWidget {
  const WinterLab({super.key, required this.scene});
  final WinterScene scene;
  @override
  State<WinterLab> createState() => WinterLabState();
}

class WinterLabState extends State<WinterLab>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final frame = ValueNotifier<int>(0);
  late final Ticker _ticker;
  late final AnimationController _wheel;
  late final AnimationController _celebration;
  late final ui.Picture _scenery;
  final _buildUs = <int>[];
  final _rasterUs = <int>[];
  int _timingsSeen = 0;
  int _overBudget = 0;
  int _baseFrame = 0;
  String mode = 'flutter';
  bool running = true;
  bool _nativeReady = false;
  String? _error;
  int _sample = 42;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SchedulerBinding.instance.addTimingsCallback(_timings);
    _scenery = widget.scene.recordScenery();
    _wheel = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _celebration = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _ticker = createTicker((elapsed) {
      frame.value =
          (_baseFrame + elapsed.inMicroseconds * widget.scene.fps ~/ 1000000) %
          (widget.scene.fps * widget.scene.seconds);
    })..start();
    if (_android) {
      unawaited(labChannel.invokeMethod<void>('window', {'running': true}));
    }
  }

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _timings(List<ui.FrameTiming> timings) {
    for (final t in timings) {
      _timingsSeen++;
      if (t.buildDuration.inMicroseconds > 16667 ||
          t.rasterDuration.inMicroseconds > 16667) {
        _overBudget++;
      }
      // A bounded ring: long soaks must not grow a timings list indefinitely.
      if (_buildUs.length < 4096) {
        _buildUs.add(t.buildDuration.inMicroseconds);
        _rasterUs.add(t.rasterDuration.inMicroseconds);
      } else {
        final slot = (_timingsSeen - 1) % 4096;
        _buildUs[slot] = t.buildDuration.inMicroseconds;
        _rasterUs[slot] = t.rasterDuration.inMicroseconds;
      }
    }
  }

  Future<void> selectMode(String next) async {
    if (mode == next) return;
    final request = ++_epoch;
    await setRunning(false);
    if (!mounted || request != _epoch) return;
    setState(() {
      mode = next;
      frame.value = 0;
      _baseFrame = 0;
      _nativeReady = false;
      _error = null;
    });
    resetMetrics();
    if (next == 'flutter') await setRunning(true);
  }

  void resetMetrics() {
    _buildUs.clear();
    _rasterUs.clear();
    _timingsSeen = 0;
    _overBudget = 0;
  }

  Future<void> _nativeControl() async {
    if (!_android || !_nativeReady || mode == 'flutter') return;
    try {
      await labChannel.invokeMethod<void>('control', {'running': running});
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    }
  }

  Future<void> setRunning(bool value) async {
    if (value == running) return;
    if (value) {
      _baseFrame = frame.value;
      if (mode == 'flutter') _ticker.start();
      _wheel.repeat();
    } else {
      _ticker.stop();
      _wheel.stop();
      _celebration.stop();
    }
    if (mounted) {
      setState(() {
        running = value;
      });
    }
    await _nativeControl();
    if (_android) {
      await labChannel.invokeMethod<void>('window', {'running': value});
    }
  }

  void reveal() {
    if (!running) return;
    setState(() {
      _sample++;
    });
    _celebration.forward(from: 0);
  }

  Future<Map<String, dynamic>> snapshot() async {
    double p95(List<int> values) {
      if (values.isEmpty) return 0;
      final sorted = [...values]..sort();
      return sorted[(sorted.length * 0.95).ceil() - 1] / 1000;
    }

    final native = _android
        ? await labChannel.invokeMapMethod<String, dynamic>('snapshot')
        : null;
    return {
      'mode': mode,
      'running': running,
      'sceneVersion': widget.scene.json['version'],
      'sceneFps': widget.scene.fps,
      'loopSeconds': widget.scene.seconds,
      'flutterFrames': _timingsSeen,
      'flutterFramesOver16667us': _overBudget,
      'timingWindow': _buildUs.length,
      'flutterBuildP95Ms': p95(_buildUs),
      'flutterRasterP95Ms': p95(_rasterUs),
      'error': _error,
      'native': native,
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(setRunning(false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SchedulerBinding.instance.removeTimingsCallback(_timings);
    _ticker.dispose();
    _wheel.dispose();
    _celebration.dispose();
    frame.dispose();
    _scenery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget background = CustomPaint(
      painter: WinterPainter(widget.scene, _scenery, frame),
    );
    final viewEpoch = _epoch;
    final viewMode = mode;
    if (mode != 'flutter' && _android) {
      background = AndroidView(
        key: ValueKey('$mode/$_epoch'),
        viewType: 'winter/$mode',
        onPlatformViewCreated: (_) async {
          if (!mounted || viewEpoch != _epoch || viewMode != mode) return;
          _nativeReady = true;
          await setRunning(true);
          await _nativeControl();
        },
      );
    }
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: background),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Card(
                    color: const Color(0xe6101e39),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Ruffle winter lab · synthetic preview'),
                          for (final name in [
                            'flutter',
                            if (_android) ...['compose', 'video'],
                          ])
                            OutlinedButton(
                              onPressed: () => selectMode(name),
                              child: Text(name == mode ? '● $name' : name),
                            ),
                          FilledButton(
                            onPressed: () => setRunning(!running),
                            child: Text(running ? 'Pause' : 'Resume'),
                          ),
                          OutlinedButton(
                            onPressed: () async {
                              final report = const JsonEncoder.withIndent('  ')
                                  .convert(await snapshot());
                              if (!context.mounted) return;
                              showDialog<void>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text(
                                    'Local renderer measurements',
                                  ),
                                  content: SingleChildScrollView(
                                    child: SelectableText(report),
                                  ),
                                ),
                              );
                            },
                            child: const Text('Measurements'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  Card(
                    color: const Color(0xe6101e39),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('WINTER RAFFLE · PREVIEW ONLY'),
                          Text(
                            _sample.toString().padLeft(4, '0'),
                            style: const TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(
                            width: 160,
                            height: 60,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _WheelPainter(_wheel),
                              ),
                            ),
                          ),
                          FilledButton(
                            onPressed: running ? reveal : null,
                            child: const Text('Simulate reveal'),
                          ),
                          if (_error != null) Text('Renderer error: $_error'),
                          if (!running)
                            const Text('Paused · resume explicitly'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _celebration,
              builder: (_, _) =>
                  CustomPaint(painter: _CelebrationPainter(_celebration.value)),
            ),
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8 + animation.value * math.pi * 2;
      canvas.drawCircle(
        Offset(
          size.width / 2 + math.cos(a) * 65,
          size.height / 2 + math.sin(a) * 22,
        ),
        4,
        Paint()
          ..color = i.isEven
              ? const Color(0xffffdb8c)
              : const Color(0xff95dbea),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) => false;
}

class _CelebrationPainter extends CustomPainter {
  _CelebrationPainter(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    for (var i = 0; i < 60; i++) {
      final x =
          size.width / 2 + math.cos(i * 2.4) * size.width * progress * 0.6;
      final y =
          size.height * 0.65 -
          math.sin(i * 1.7).abs() * size.height * progress +
          size.height * progress * progress * 0.6;
      canvas.drawCircle(
        Offset(x, y),
        4,
        Paint()
          ..color =
              (i.isEven ? const Color(0xffffdb8c) : const Color(0xff95dbea))
                  .withValues(alpha: 1 - progress),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
