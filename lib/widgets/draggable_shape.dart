import 'package:flutter/material.dart';
import '../models/shape.dart';

class DraggableShape extends StatelessWidget {
  final Shape shape;
  final double cellSize;
  final bool isDragging;
  final VoidCallback? onTap;

  const DraggableShape({
    super.key,
    required this.shape,
    required this.cellSize,
    this.isDragging = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: shape.width * cellSize,
        height: shape.height * cellSize,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white, width: 1),
        ),
        child: CustomPaint(
          painter: ShapePainter(
            shape: shape,
            cellSize: cellSize,
            isDragging: isDragging,
          ),
        ),
      ),
    );
  }
}

class ShapePainter extends CustomPainter {
  final Shape shape;
  final double cellSize;
  final bool isDragging;

  ShapePainter({
    required this.shape,
    required this.cellSize,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDragging 
          ? Color.fromRGBO(255, 255, 255, 0.5) 
          : Colors.white
      ..style = PaintingStyle.fill;

    for (int y = 0; y < shape.height; y++) {
      for (int x = 0; x < shape.width; x++) {
        if (shape.pattern[y][x]) {
          canvas.drawRect(
            Rect.fromLTWH(
              x * cellSize + 1,
              y * cellSize + 1,
              cellSize - 2,
              cellSize - 2,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(ShapePainter oldDelegate) {
    return oldDelegate.shape != shape ||
        oldDelegate.cellSize != cellSize ||
        oldDelegate.isDragging != isDragging;
  }
}

