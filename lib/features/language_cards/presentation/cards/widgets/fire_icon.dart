import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// GPU-rendered flame via a small GLSL fragment shader.
/// Intensity (0..1) scales brightness and is meant to follow the
/// current streak — bigger streak → brighter, more aggressive flame.
class FireIcon extends StatefulWidget {
  const FireIcon({super.key, this.size = 28, this.intensity = 0.0});

  final double size;
  final double intensity;

  /// Precompile and cache the fragment program at app startup so the
  /// first mount of any [FireIcon] doesn't incur a GLSL compile hitch
  /// on iOS / Impeller. Call from `main()` before `runApp`.
  static Future<void> precompile() async {
    await _loadProgram();
  }

  // Cache the *Future*, not the result — so two concurrent first mounts
  // await the same load instead of both racing `FragmentProgram.fromAsset`.
  static Future<ui.FragmentProgram>? _programFuture;

  static Future<ui.FragmentProgram> _loadProgram() {
    return _programFuture ??=
        ui.FragmentProgram.fromAsset('shaders/fire.frag');
  }

  @override
  State<FireIcon> createState() => _FireIconState();
}

class _FireIconState extends State<FireIcon>
    with SingleTickerProviderStateMixin {
  ui.FragmentShader? _shader;
  Ticker? _ticker;
  double _time = 0;

  // True in test bindings — skip the perpetual ticker so pumpAndSettle
  // can complete. The flame is rendered as a single static frame instead.
  // Production runtime uses [WidgetsFlutterBinding]; both
  // TestWidgetsFlutterBinding and IntegrationTestWidgetsFlutterBinding
  // are distinct types, so a precise `is!` check is enough.
  static final bool _isTestBinding =
      WidgetsBinding.instance is! WidgetsFlutterBinding;

  @override
  void initState() {
    super.initState();
    if (!_isTestBinding) {
      _ticker = createTicker(_onTick)..start();
    }
    _loadShader();
  }

  Future<void> _loadShader() async {
    final program = await FireIcon._loadProgram();
    if (!mounted) return;
    setState(() => _shader = program.fragmentShader());
  }

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    setState(() {
      _time = elapsed.inMicroseconds / 1e6;
    });
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) {
      // Fallback while shader loads — keep parent layout stable.
      return widget.size.isFinite
          ? SizedBox.square(dimension: widget.size)
          : const SizedBox.expand();
    }
    final painter = _FirePainter(
      shader: shader,
      time: _time,
      intensity: widget.intensity,
    );
    // If a finite size was supplied, paint exactly that square;
    // otherwise let parent constraints decide (used by the bottom strip).
    return widget.size.isFinite
        ? CustomPaint(
            size: Size.square(widget.size),
            painter: painter,
          )
        : SizedBox.expand(child: CustomPaint(painter: painter));
  }
}

class _FirePainter extends CustomPainter {
  _FirePainter({
    required this.shader,
    required this.time,
    required this.intensity,
  });

  final ui.FragmentShader shader;
  final double time;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, intensity);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _FirePainter old) =>
      old.time != time || old.intensity != intensity;
}
