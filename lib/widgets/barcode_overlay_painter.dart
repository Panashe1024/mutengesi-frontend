import 'package:flutter/material.dart';
import 'package:flutter_barcode_sdk/dynamsoft_barcode.dart';

class BarcodeOverlayPainter extends CustomPainter {
  const BarcodeOverlayPainter({
    required this.results,
    required this.sourceSize,
    required this.accentColor,
  });

  final List<BarcodeResult> results;
  final Size sourceSize;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (results.isEmpty || sourceSize.width <= 0 || sourceSize.height <= 0) {
      return;
    }

    final strokePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final labelPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;

    final scaleX = size.width / sourceSize.width;
    final scaleY = size.height / sourceSize.height;

    for (final result in results) {
      final points = <Offset>[
        Offset(result.x1 * scaleX, result.y1 * scaleY),
        Offset(result.x2 * scaleX, result.y2 * scaleY),
        Offset(result.x3 * scaleX, result.y3 * scaleY),
        Offset(result.x4 * scaleX, result.y4 * scaleY),
      ];

      final path = Path()
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[1].dx, points[1].dy)
        ..lineTo(points[2].dx, points[2].dy)
        ..lineTo(points[3].dx, points[3].dy)
        ..close();

      canvas.drawPath(path, strokePaint);

      final label = '${result.format}: ${result.text}';
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '...',
      )..layout(maxWidth: size.width * 0.72);

      final minX = points
          .map((point) => point.dx)
          .reduce((value, element) => value < element ? value : element);
      final minY = points
          .map((point) => point.dy)
          .reduce((value, element) => value < element ? value : element);

      final labelLeft = (minX + 6).clamp(
        10.0,
        size.width - textPainter.width - 18,
      );
      final labelTop = (minY - textPainter.height - 14).clamp(
        10.0,
        size.height - textPainter.height - 16,
      );
      final labelRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          labelLeft,
          labelTop,
          textPainter.width + 12,
          textPainter.height + 8,
        ),
        const Radius.circular(10),
      );

      canvas.drawRRect(labelRect, labelPaint);
      textPainter.paint(canvas, Offset(labelLeft + 6, labelTop + 4));
    }
  }

  @override
  bool shouldRepaint(covariant BarcodeOverlayPainter oldDelegate) {
    return oldDelegate.results != results ||
        oldDelegate.sourceSize != sourceSize ||
        oldDelegate.accentColor != accentColor;
  }
}
