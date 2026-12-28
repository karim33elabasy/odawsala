import 'package:flutter/widgets.dart';

import '../core/catalog.dart';
import '../core/shapes.dart';

/// Draws a furniture piece from above, from the same parts Unity renders.
/// Expects a canvas in plan units, centred on the piece, with +y pointing up.
void paintFurniture(Canvas canvas, FurnitureType type, int color) {
  final parts = [...type.parts]..sort((a, b) => (a.z + a.h).compareTo(b.z + b.h));
  final outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = const Color(0x59000000);
  for (final p in parts) {
    final base = Color(p.argb(color));
    // Higher surfaces catch more light, which keeps same-coloured parts legible.
    final lift = ((p.z + p.h) / type.h).clamp(0.0, 1.0);
    final shade = Color.lerp(const Color(0xFF000000), base, 0.78 + 0.22 * lift)!;
    final rect = Rect.fromLTRB(p.rect.x0, p.rect.y0, p.rect.x1, p.rect.y1);
    final fill = Paint()..color = p.finish.clear ? shade.withValues(alpha: 0.7) : shade;
    if (p.kind == PartKind.box || p.kind == PartKind.cushion) {
      final round = p.kind == PartKind.box ? p.bevel : rect.shortestSide * 0.3;
      final r = RRect.fromRectAndRadius(rect, Radius.circular(round));
      canvas
        ..drawRRect(r, fill)
        ..drawRRect(r, outline);
    } else {
      canvas
        ..drawOval(rect, fill)
        ..drawOval(rect, outline);
    }
  }
}

class FurnitureThumb extends StatelessWidget {
  const FurnitureThumb(this.type, {super.key});

  final FurnitureType type;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ThumbPainter(type), size: Size.infinite);
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.type);

  final FurnitureType type;

  @override
  void paint(Canvas canvas, Size size) {
    final fit = [size.width / type.w, size.height / type.d].reduce((a, b) => a < b ? a : b);
    final scale = fit * 0.9;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale, -scale);
    paintFurniture(canvas, type, type.color);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.type != type;
}
