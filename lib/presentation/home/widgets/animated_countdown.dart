import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rail_one/core/theme/app_colors.dart';

/// MM:SS countdown. Each digit flips on a horizontal axis in 3D.
class AnimatedCountdown extends StatelessWidget {
  const AnimatedCountdown({
    super.key,
    required this.remaining,
    required this.style,
  });

  final Duration remaining;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final totalSeconds = remaining.inSeconds.clamp(0, 99 * 60 + 59);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final text =
        '${minutes.toString().padLeft(2, '0')}'
        '${seconds.toString().padLeft(2, '0')}';
    final countStyle = style.copyWith(color: Color.fromARGB(255, 255, 47, 28));

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _FlipPair(value: text.substring(0, 2), style: countStyle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(':', style: countStyle),
        ),
        _FlipPair(value: text.substring(2), style: countStyle),
      ],
    );
  }
}

class _FlipPair extends StatefulWidget {
  const _FlipPair({required this.value, required this.style});

  final String value;
  final TextStyle style;

  @override
  State<_FlipPair> createState() => _FlipPairState();
}

class _FlipPairState extends State<_FlipPair>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 600);

  late final AnimationController _controller;
  late String _current;
  late String _previous;

  @override
  void initState() {
    super.initState();
    _current = widget.value;
    _previous = widget.value;
    _controller = AnimationController(vsync: this, duration: _duration);
  }

  @override
  void didUpdateWidget(covariant _FlipPair oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _current) return;
    _previous = _current;
    _current = widget.value;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _fontSize => widget.style.fontSize ?? 42;

  @override
  Widget build(BuildContext context) {
    final height = _fontSize * 1.15;
    final digitWidth = _fontSize * 0.6;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final flipping = _controller.isAnimating;
        final t = Curves.easeIn.transform(_controller.value);

        return ClipRect(
          child: SizedBox(
            width: digitWidth * 2 + 2,
            height: height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (flipping)
                  Transform.translate(
                    offset: Offset(0, t * height),
                    child: Transform(
                      alignment: Alignment.topCenter,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.004)
                        ..rotateX(t * math.pi / 2),
                      child: _PairFace(
                        value: _previous,
                        style: widget.style,
                        digitWidth: digitWidth,
                        height: height,
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(0, flipping ? (t - 1) * height : 0),
                  child: Transform(
                    alignment: Alignment.topCenter,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.004)
                      ..rotateX(flipping ? (t - 1) * math.pi / 2 : 0),
                    child: _PairFace(
                      value: _current,
                      style: widget.style,
                      digitWidth: digitWidth,
                      height: height,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PairFace extends StatelessWidget {
  const _PairFace({
    required this.value,
    required this.style,
    required this.digitWidth,
    required this.height,
  });

  final String value;
  final TextStyle style;
  final double digitWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < value.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          SizedBox(
            width: digitWidth,
            height: height,
            child: Center(child: Text(value[i], style: style)),
          ),
        ],
      ],
    );
  }
}
