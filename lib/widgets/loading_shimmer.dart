import 'package:flutter/material.dart';

class LoadingShimmer extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;
  final bool isCircle;

  const LoadingShimmer({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 8,
    this.isCircle = false,
  });

  const LoadingShimmer.card({
    super.key,
    this.width = double.infinity,
    this.height = 140,
    this.borderRadius = 16,
  }) : isCircle = false;

  const LoadingShimmer.circular({
    super.key,
    required double size,
  })  : width = size,
        height = size,
        borderRadius = size / 2,
        isCircle = true;

  @override
  State<LoadingShimmer> createState() => _LoadingShimmerState();
}

class _LoadingShimmerState extends State<LoadingShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFF262A30) : const Color(0xFFE6E8EC);
    final highlightColor = isDark ? const Color(0xFF383D45) : const Color(0xFFF4F5F7);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isCircle ? null : BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(-2.0 + (4.0 * _controller.value), -0.3),
              end: Alignment(-0.5 + (4.0 * _controller.value), 0.3),
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}
