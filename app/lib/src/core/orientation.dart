import 'dart:math' as math;

import 'plan.dart';

/// The door from the stairs into the flat, if the plan has exactly one.
Opening? entranceOf(ApartmentPlan plan) {
  final doors = plan.openings.where((o) => o.kind == OpeningKind.door && plan.roomsBeside(o).length == 1);
  return doors.length == 1 ? doors.single : null;
}

/// A room that lies clearly to one side of someone who has just walked in
/// through the front door, so they can tell their flat from its mirror image.
class EntranceCue {
  const EntranceCue(this.room, {required this.onRight});
  final Room room;
  final bool onRight;
}

/// Null when the plan has no single entrance or nothing lies clearly aside.
EntranceCue? entranceCue(ApartmentPlan plan) {
  final door = entranceOf(plan);
  if (door == null) return null;
  final alongY = plan.runsAlongY(door);
  final r = door.rect;
  // The way in: towards the side of the wall that has a room.
  final positive = alongY ? plan.roomAt(r.x1 + 10, r.cy) != null : plan.roomAt(r.cx, r.y1 + 10) != null;
  final (dx, dy) = alongY ? (positive ? 1.0 : -1.0, 0.0) : (0.0, positive ? 1.0 : -1.0);
  // Plans have +y up, so the right hand of someone walking along (dx, dy) is (dy, -dx).
  EntranceCue? best;
  var bestLean = 0.5;
  // The easiest rooms to recognise first; a later one must lie further aside to win.
  for (final type in const [RoomType.balcony, RoomType.kitchen, RoomType.bathroom]) {
    for (final room in plan.rooms.where((x) => x.type == type)) {
      final b = room.outline.bounds;
      final ox = b.cx - r.cx, oy = b.cy - r.cy;
      final aside = ox * dy - oy * dx;
      final lean = aside.abs() / math.max(1, math.sqrt(ox * ox + oy * oy));
      if (lean > bestLean) {
        best = EntranceCue(room, onRight: aside > 0);
        bestLean = lean + 0.15;
      }
    }
  }
  return best;
}
