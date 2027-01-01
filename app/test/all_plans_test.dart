import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/geometry.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/core/scene_builder.dart';

import 'support.dart';

/// What every plan in the index must satisfy, whoever drew it.
void main() {
  final index = readJson('assets/plans/index.json');
  for (final entry in index['plans'] as List) {
    final id = entry['id'] as String;
    group(id, () {
      final raw = readJson(entry['asset'] as String);
      final plan = ApartmentPlan.fromJson(id, raw);

      test('builds a scene', () {
        final scene = ApartmentScene.build(plan);
        expect(scene.solids, isNotEmpty);
        expect(plan.roomAt(scene.spawn.x, scene.spawn.y), isNotNull);
      });

      test('rooms are known, apart, and clear of the walls', () {
        for (final r in plan.rooms) {
          expect(r.type, isNot(RoomType.other), reason: r.id);
          for (final part in r.outline.rects) {
            for (final w in plan.walls) {
              expect((part.intersect(w.rect)?.area ?? 0) < 1, isTrue, reason: '${r.id} runs into ${w.id}');
            }
            for (final other in plan.rooms) {
              if (other == r) continue;
              for (final q in other.outline.rects) {
                expect((part.intersect(q)?.area ?? 0) < 1, isTrue, reason: '${r.id} overlaps ${other.id}');
              }
            }
          }
        }
      });

      test('openings lie in their walls and lead somewhere', () {
        for (final o in plan.openings) {
          final wall = plan.walls.firstWhere((w) => w.id == o.wallId).rect;
          expect(o.rect.intersect(wall)?.area, closeTo(o.rect.area, 1), reason: '${o.id} leaves ${o.wallId}');
          expect(o.head <= plan.ceiling + kEps, isTrue, reason: o.id);
          expect(plan.roomsBeside(o), isNotEmpty, reason: '${o.id} touches no room');
        }
      });

      test('has one way in, and every room has a way to it', () {
        final ways = plan.openings.where((o) => o.walkThrough).toList();
        final entrances = ways.where((o) => o.kind == OpeningKind.door && plan.roomsBeside(o).length == 1);
        expect(entrances, hasLength(1));

        final reached = {plan.roomsBeside(entrances.single).single.id};
        final open = [
          for (final c in raw['open_connections'] as List? ?? const [])
            [for (final id in c['between'] as List) id as String],
        ];
        var grew = true;
        while (grew) {
          grew = false;
          for (final pair in [
            ...open,
            for (final o in ways) [for (final r in plan.roomsBeside(o)) r.id],
          ]) {
            final before = reached.length;
            if (pair.any(reached.contains)) reached.addAll(pair);
            grew = grew || reached.length > before;
          }
        }
        for (final r in plan.rooms.where((r) => r.furnishable)) {
          expect(reached, contains(r.id), reason: '${r.id} cannot be reached');
        }
      });

      test('floor area fits the stated size', () {
        final net = plan.rooms.fold(0.0, (s, r) => s + r.outline.area) / 10000;
        final stated = (entry['area_m2'] as num).toDouble();
        expect(
          net,
          inInclusiveRange(stated * 0.68, stated * 1.0),
          reason: 'net $net m² for a $stated m² flat',
        );
      });
    });
  }
}
