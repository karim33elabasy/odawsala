import 'package:oda_w_sala/src/core/geometry.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/core/scene_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

double volume(Iterable<Box3> boxes) => boxes.fold(0, (s, b) => s + b.rect.area * b.h);

void main() {
  final plan = loadPlan();
  final raw = readJson(planPath);
  final scene = ApartmentScene.build(plan);

  test('room areas match the figures in the source file', () {
    for (final r in raw['rooms'] as List) {
      final room = plan.roomById(r['id'] as String)!;
      // The file states net areas, so columns standing in the room are left out.
      var columns = 0.0;
      for (final part in room.outline.rects) {
        for (final c in plan.columns) {
          columns += part.intersect(c.rect)?.area ?? 0;
        }
      }
      final net = (room.outline.area - columns) / 10000;
      expect(net, closeTo((r['net_area_m2'] as num).toDouble(), 0.006), reason: room.id);
      expect(room.type, isNot(RoomType.other), reason: room.id);
    }
    expect(plan.openings, hasLength((raw['openings'] as List).length));
  });

  test('openings are really cut out of the walls', () {
    for (final wall in plan.walls) {
      final holes = plan.openings.where((o) => o.wallId == wall.id);
      final cut = holes.fold(0.0, (s, o) => s + o.rect.intersect(wall.rect)!.area * o.height);
      final inside = scene.solids
          .take(scene.solids.length - plan.columns.length)
          .where((b) => wall.rect.inflate(0.01).intersect(b.rect)?.area == b.rect.area);
      expect(inside, isNotEmpty, reason: wall.id);
      expect(volume(inside), closeTo(wall.rect.area * wall.height - cut, 1), reason: wall.id);
    }
  });

  test('wall paint never covers a door or window', () {
    for (final p in scene.paints) {
      for (final o in scene.openings) {
        final sameHeight = p.box.z < o.box.z + o.box.h - kEps && o.box.z < p.box.z + p.box.h - kEps;
        // Paint sits just in front of the wall, so widen the opening to reach it.
        final reach = o.alongY
            ? RectCm(o.box.rect.x0 - 1, o.box.rect.y0, o.box.rect.x1 + 1, o.box.rect.y1)
            : RectCm(o.box.rect.x0, o.box.rect.y0 - 1, o.box.rect.x1, o.box.rect.y1 + 1);
        final hit = p.box.rect.intersect(reach);
        // Column skins may overlap a neighbouring opening by their own thickness.
        if (sameHeight && hit != null) {
          expect(
            o.alongY ? hit.d : hit.w,
            lessThanOrEqualTo(ApartmentScene.paintCm + 0.01),
            reason: '${p.roomId} over ${o.opening.id}',
          );
        }
      }
    }
  });

  test('all walls of a room are painted except where it is open', () {
    double painted(String room) => scene.paints
        .where((p) => p.roomId == room && p.box.z == 0)
        .fold(0.0, (s, p) => s + (p.box.rect.w > p.box.rect.d ? p.box.rect.w : p.box.rect.d));
    // Kitchen perimeter 2 x (290 + 210), less the 78 cm door D02.
    expect(painted('kitchen'), closeTo(1000 - 78, 0.1));
    expect(scene.paints.any((p) => p.roomId == 'shaft'), isFalse);
  });

  test('a walk starts inside the entrance, facing in', () {
    expect((scene.spawn.x, scene.spawn.y, scene.spawn.yaw), (55, 55, 0));
  });

  test('a different schema is refused', () {
    expect(() => ApartmentPlan.fromJson('x', {...raw, 'units': 'm'}), throwsFormatException);
  });

  test('sloping rooms are refused rather than drawn wrong', () {
    final rooms = [...raw['rooms'] as List];
    rooms[0] = {
      ...rooms[0] as Map<String, dynamic>,
      'floor_polygon': [
        [0, 0],
        [600, 40],
        [600, 265],
        [0, 265],
      ],
    };
    expect(() => ApartmentPlan.fromJson('x', {...raw, 'rooms': rooms}), throwsFormatException);
  });
}
