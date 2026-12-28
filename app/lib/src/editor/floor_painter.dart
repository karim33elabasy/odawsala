import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../core/floors.dart';

/// Draws a floor finish over [area], in centimetres. The pattern starts at the
/// origin, so neighbouring rectangles of a room line up.
void paintFloor(Canvas canvas, Rect area, Floor floor) {
  final base = Color(floor.color);
  Color tone(double k) =>
      k < 0 ? Color.lerp(base, const Color(0xFF000000), -k)! : Color.lerp(base, const Color(0xFFFFFFFF), k)!;
  final line = Paint()
    ..color = tone(-0.16)
    ..strokeWidth = 0.8;
  canvas
    ..save()
    ..clipRect(area)
    ..drawRect(area, Paint()..color = base);

  void cells(double w, double d, void Function(Rect cell, int i, int j) draw) {
    for (var i = (area.left / w).floor(); i * w < area.right; i++) {
      for (var j = (area.top / d).floor(); j * d < area.bottom; j++) {
        draw(Rect.fromLTWH(i * w, j * d, w, d), i, j);
      }
    }
  }

  void grid(double size) {
    for (var x = (area.left / size).ceil() * size; x < area.right; x += size) {
      canvas.drawLine(Offset(x, area.top), Offset(x, area.bottom), line);
    }
    for (var y = (area.top / size).ceil() * size; y < area.bottom; y += size) {
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), line);
    }
  }

  double noise(int i, int j) => ((i * 73856093) ^ (j * 19349663)).abs() % 97 / 97;

  switch (floor.kind) {
    case FloorKind.tile:
      grid(60);
    case FloorKind.smallTile:
      grid(30);
    case FloorKind.marbleTile:
      cells(60, 60, (c, i, j) {
        canvas.drawLine(
          c.topLeft + Offset(60 * noise(i, j), 0),
          c.bottomLeft + Offset(60 * noise(j, i), 0),
          Paint()
            ..color = tone(-0.13)
            ..strokeWidth = 1.4,
        );
      });
      grid(60);
    case FloorKind.planks:
      cells(120, 15, (c, i, j) {
        final plank = c.shift(Offset(j.isOdd ? 60 : 0, 0));
        canvas
          ..drawRect(plank, Paint()..color = tone(-0.1 * noise(i, j)))
          ..drawLine(plank.topLeft, plank.topRight, line)
          ..drawLine(plank.topLeft, plank.bottomLeft, line);
      });
    case FloorKind.herringbone:
      cells(24, 24, (c, i, j) {
        for (final at in const [0.0, 12.0]) {
          canvas.drawLine(
            c.topLeft + Offset(0, i.isEven ? at : at + 24),
            c.topRight + Offset(0, i.isEven ? at + 24 : at),
            line,
          );
        }
      });
    case FloorKind.terrazzo:
      cells(9, 9, (c, i, j) {
        final k = noise(i, j);
        canvas.drawCircle(
          c.topLeft + Offset(9 * k, 9 * noise(j, i)),
          0.6 + 1.5 * k,
          Paint()..color = tone(k < 0.5 ? -0.35 : 0.5),
        );
      });
      grid(40);
    case FloorKind.checker:
      cells(30, 30, (c, i, j) {
        if ((i + j).isEven) canvas.drawRect(c, Paint()..color = tone(-0.78));
      });
    case FloorKind.cement:
      cells(20, 20, (c, i, j) {
        final dark = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = tone(-0.42);
        canvas
          ..drawCircle(c.center, 4, Paint()..color = tone(-0.42))
          ..drawCircle(c.topLeft, 8, dark)
          ..drawCircle(c.center, 8, dark);
      });
      grid(20);
    case FloorKind.concrete:
      grid(300);
    case FloorKind.carpet:
      final thread = Paint()
        ..color = tone(-0.07)
        ..strokeWidth = 1;
      for (var y = (area.top / 4).ceil() * 4.0; y < area.bottom; y += 4) {
        canvas.drawLine(Offset(area.left, y), Offset(math.max(area.right, area.left), y), thread);
      }
  }
  canvas.restore();
}
