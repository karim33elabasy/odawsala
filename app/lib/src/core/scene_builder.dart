import 'dart:math' as math;

import 'geometry.dart';
import 'plan.dart';

/// A box in plan space: [rect] on the floor plane, from height [z] up by [h].
class Box3 {
  const Box3(this.rect, this.z, this.h);
  final RectCm rect;
  final double z, h;

  Map<String, dynamic> toJson() => {'x': rect.cx, 'y': rect.cy, 'z': z, 'w': rect.w, 'd': rect.d, 'h': h};
}

class RoomBox {
  const RoomBox(this.roomId, this.box);
  final String roomId;
  final Box3 box;
}

class OpeningBox {
  const OpeningBox(this.opening, this.alongY, this.box);
  final Opening opening;
  final bool alongY;
  final Box3 box;
}

/// Everything the 3D view needs to draw the empty flat, as plain boxes.
///
/// The renderer holds no plan logic of its own, so any plan that parses
/// (including future user-drawn ones) can be shown without touching Unity.
class ApartmentScene {
  ApartmentScene._(this.plan, this.solids, this.paints, this.floors, this.openings);

  factory ApartmentScene.build(ApartmentPlan plan) => ApartmentScene._(
    plan,
    [
      for (final w in plan.walls) ..._cutWall(w, plan),
      for (final c in plan.columns) Box3(c.rect, 0, c.height),
    ],
    [for (final r in plan.rooms.where((r) => r.furnishable)) ..._paintRoom(r, plan)],
    [
      for (final r in plan.rooms)
        for (final rect in r.outline.rects) RoomBox(r.id, Box3(rect, -floorCm, floorCm)),
      for (final o in plan.openings)
        if (o.sill == 0) RoomBox(thresholdId, Box3(o.rect, -floorCm, floorCm)),
    ],
    [for (final o in plan.openings) OpeningBox(o, plan.runsAlongY(o), Box3(o.rect, o.sill, o.height))],
  );

  /// Thickness of the coloured skin laid over the walls of each room.
  static const double paintCm = 0.4;
  static const double floorCm = 10;
  static const String thresholdId = 'threshold';

  final ApartmentPlan plan;
  final List<Box3> solids;
  final List<RoomBox> paints;
  final List<RoomBox> floors;
  final List<OpeningBox> openings;

  /// Where a walk starts: just inside the entrance, looking into the flat. Yaw is clockwise from +y.
  ({double x, double y, double yaw}) get spawn {
    for (final c in plan.doorClearances) {
      final inside = plan.roomAt(c.rect.cx, c.rect.cy);
      if (inside == null || c.door.kind != OpeningKind.door) continue;
      final dx = c.rect.cx - c.door.rect.cx, dy = c.rect.cy - c.door.rect.cy;
      if (plan.roomAt(c.door.rect.cx - dx, c.door.rect.cy - dy) != null) continue;
      return (x: c.rect.cx, y: c.rect.cy, yaw: math.atan2(dx, dy) * 180 / math.pi);
    }
    final r = plan.rooms.first.outline.rects.first;
    return (x: r.cx, y: r.cy, yaw: 0);
  }

  Map<String, dynamic> toJson() => {
    'ceiling': plan.ceiling,
    'spawn': {'x': spawn.x, 'y': spawn.y, 'yaw': spawn.yaw},
    'solids': [for (final s in solids) s.toJson()],
    'paints': [
      for (final p in paints) {'room': p.roomId, ...p.box.toJson()},
    ],
    'floors': [
      for (final f in floors) {'room': f.roomId, ...f.box.toJson()},
    ],
    'openings': [
      for (final o in openings)
        {
          'id': o.opening.id,
          'kind': o.opening.kind.name,
          'alongY': o.alongY,
          'sliding': o.opening.sliding,
          ...o.box.toJson(),
        },
    ],
    // Ways out of the flat, which a walk must not take.
    'barriers': [
      for (final o in plan.openings)
        if (plan.roomsBeside(o).length < 2) Box3(o.rect, 0, plan.ceiling).toJson(),
    ],
    'doorZones': [for (final c in plan.doorClearances) Box3(c.rect, 0, 1).toJson()],
  };

  static Iterable<Box3> _cutWall(Solid wall, ApartmentPlan plan) sync* {
    final r = wall.rect;
    final alongY = r.d > r.w;
    RectCm slice(double a, double b) => alongY ? RectCm(r.x0, a, r.x1, b) : RectCm(a, r.y0, b, r.y1);

    final holes = plan.openings.where((o) => o.wallId == wall.id).toList()
      ..sort((a, b) => alongY ? a.rect.y0.compareTo(b.rect.y0) : a.rect.x0.compareTo(b.rect.x0));
    var at = alongY ? r.y0 : r.x0;
    final end = alongY ? r.y1 : r.x1;
    for (final o in holes) {
      final from = math.max(at, alongY ? o.rect.y0 : o.rect.x0);
      final to = math.min(end, alongY ? o.rect.y1 : o.rect.x1);
      if (from - at > kEps) yield Box3(slice(at, from), 0, wall.height);
      if (o.sill > kEps) yield Box3(slice(from, to), 0, o.sill);
      if (wall.height - o.head > kEps) yield Box3(slice(from, to), o.head, wall.height - o.head);
      at = to;
    }
    if (end - at > kEps) yield Box3(slice(at, end), 0, wall.height);
  }

  static Iterable<RoomBox> _paintRoom(Room room, ApartmentPlan plan) sync* {
    for (final e in room.outline.edges) {
      // Sample just outside the room: that is where a bounding wall must be.
      final probe = e.at - e.inward * 1.0;
      bool behind(RectCm r) => e.vertical ? probe > r.x0 && probe < r.x1 : probe > r.y0 && probe < r.y1;
      double lo(RectCm r) => e.vertical ? r.y0 : r.x0;
      double hi(RectCm r) => e.vertical ? r.y1 : r.x1;

      final walls = plan.walls.where((s) => behind(s.rect)).toList();
      final columns = plan.columns.where((s) => behind(s.rect)).toList();
      final openings = plan.openings.where((o) => behind(o.rect)).toList();

      final cuts = <double>{
        e.from,
        e.to,
        for (final r in [
          ...walls.map((s) => s.rect),
          ...columns.map((s) => s.rect),
          ...openings.map((o) => o.rect),
        ]) ...[lo(r), hi(r)],
      }.where((c) => c >= e.from && c <= e.to).toList()..sort();

      for (var i = 0; i + 1 < cuts.length; i++) {
        final a = cuts[i], b = cuts[i + 1];
        if (b - a <= kEps) continue;
        final mid = (a + b) / 2;
        bool spans(RectCm r) => lo(r) < mid && mid < hi(r);
        final column = columns.where((s) => spans(s.rect)).firstOrNull;
        final solid = column ?? walls.where((s) => spans(s.rect)).firstOrNull;
        if (solid == null) continue;

        final p0 = e.inward > 0 ? e.at : e.at - paintCm;
        final p1 = p0 + paintCm;
        final rect = e.vertical ? RectCm(p0, a, p1, b) : RectCm(a, p0, b, p1);
        final hole = column == null ? openings.where((o) => spans(o.rect)).firstOrNull : null;
        if (hole == null) {
          yield RoomBox(room.id, Box3(rect, 0, solid.height));
          continue;
        }
        if (hole.sill > kEps) yield RoomBox(room.id, Box3(rect, 0, hole.sill));
        if (solid.height - hole.head > kEps) {
          yield RoomBox(room.id, Box3(rect, hole.head, solid.height - hole.head));
        }
      }
    }
    // Columns standing inside the room get a skin on every side.
    for (final c in plan.columns) {
      for (final part in room.outline.rects) {
        final piece = part.intersect(c.rect);
        if (piece != null) yield RoomBox(room.id, Box3(piece.inflate(paintCm), 0, c.height));
      }
    }
  }
}
