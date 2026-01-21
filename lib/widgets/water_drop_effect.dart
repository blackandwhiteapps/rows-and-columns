import 'package:flutter/material.dart';

class WaterDropEffect extends StatefulWidget {
  final VoidCallback? onComplete;
  final Color color;

  const WaterDropEffect({
    super.key,
    this.onComplete,
    this.color = Colors.white,
  });

  @override
  State<WaterDropEffect> createState() => _WaterDropEffectState();
}

class _WaterDropEffectState extends State<WaterDropEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200), // Slower animation
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 2.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _opacityAnimation = Tween<double>(begin: 0.8, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
      ),
    );

    _controller.forward().then((_) {
      widget.onComplete?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: WaterDropPainter(
            scale: _scaleAnimation.value,
            opacity: _opacityAnimation.value,
            color: widget.color,
          ),
          size: MediaQuery.of(context).size,
        );
      },
    );
  }
}

class WaterDropPainter extends CustomPainter {
  final double scale;
  final double opacity;
  final Color color;

  WaterDropPainter({
    required this.scale,
    required this.opacity,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width > size.height ? size.width : size.height;

    // Draw multiple concentric circles for ripple effect
    for (int i = 0; i < 3; i++) {
      final rippleScale = scale - (i * 0.3);
      if (rippleScale < 0) continue;
      
      final rippleRadius = maxRadius * rippleScale * 0.5;
      final rippleOpacity = opacity * (1.0 - i * 0.3);
      
      if (rippleOpacity > 0 && rippleRadius > 0) {
        final paint = Paint()
          ..color = color.withOpacity(rippleOpacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0 - (i * 0.5);

        canvas.drawCircle(center, rippleRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(WaterDropPainter oldDelegate) {
    return oldDelegate.scale != scale || oldDelegate.opacity != opacity;
  }
}

