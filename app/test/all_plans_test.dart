import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/doors.dart';
import 'package:oda_w_sala/src/core/geometry.dart';
import 'package:oda_w_sala/src/core/placement.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/core/scene_builder.dart';

import 'support.dart';

/// What every plan in the index must satisfy, whoever drew it.
void main() {
  final index = readJson('assets/plans/index.json');
  final catalog = loadCatalog();
  final summaries = {
    for (final c in parsePlanIndex(index))
      for (final p in c.plans) p.id: p,
  };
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
      test('room areas match the figures in the file', () {
        for (final r in raw['rooms'] as List) {
          final room = plan.roomById(r['id'] as String)!;
          var columns = 0.0;
          for (final part in room.outline.rects) {
            for (final c in plan.columns) {
              columns += part.intersect(c.rect)?.area ?? 0;
            }
          }
          final net = (room.outline.area - columns) / 10000;
          expect(net, closeTo((r['net_area_m2'] as num).toDouble(), 0.006), reason: room.id);
        }
      });

      test('says how many bedrooms it has and how each flat on the floor lies', () {
        final summary = summaries[id]!;
        expect(plan.rooms.where((r) => r.type == RoomType.bedroom), hasLength(summary.bedrooms));
        expect(plan.rooms.where((r) => r.type == RoomType.reception), hasLength(1));
        expect(summary.approx, (raw['status'] as String).contains('reconstruction'));
        // Odd numbers as drawn, even numbers mirrored left to right.
        expect(
          [for (var n = 1; n <= 8; n++) summary.flipForUnit(n)],
          [for (var n = 1; n <= 8; n++) PlanFlip(x: n.isEven)],
        );
      });

      // The four flats of a floor are mirror images; each must work like the one drawn.
      for (final flip in PlanFlip.values) {
        group('mirrored $flip', () {
          final flat = plan.flipped(flip);
          final rules = PlacementRules(flat);

          test('builds a scene that starts inside the entrance', () {
            final scene = ApartmentScene.build(flat);
            expect(scene.solids, isNotEmpty);
            expect(jsonEncode(scene.toJson()), isNotEmpty);
            expect(flat.roomAt(scene.spawn.x, scene.spawn.y)?.type, RoomType.reception);
            final paintedRooms = {for (final p in scene.paints) p.roomId};
            for (final r in flat.rooms.where((r) => r.furnishable)) {
              expect(paintedRooms, contains(r.id));
            }
          });

          test('doors open into a room, clear of the walls', () {
            for (final o in flat.openings.where((o) => o.kind == OpeningKind.door)) {
              final alongY = flat.runsAlongY(o);
              final leaf = DoorSwing.assumed(flat, o).leaf(o.rect, alongY);
              // Just short of the leaf's tip, when it stands open.
              final x = leaf.x + (leaf.openX - leaf.x) * 0.95 + (leaf.closedX - leaf.x).sign * 3;
              final y = leaf.y + (leaf.openY - leaf.y) * 0.95 + (leaf.closedY - leaf.y).sign * 3;
              final into = flat.roomAt(x, y);
              expect(into, isNotNull, reason: '${o.id} opens into a wall or out of the flat');
              final beside = flat.roomsBeside(o);
              expect(beside, contains(into), reason: o.id);
              // Into the room, not into the corridor people walk along.
              if (beside.any((r) => r.type != RoomType.corridor)) {
                expect(into!.type, isNot(RoomType.corridor), reason: o.id);
              }
              // The whole sweep stays on that room's floor.
              final sweep = RectCm(
                [leaf.x, leaf.openX, leaf.closedX].reduce((a, b) => a < b ? a : b),
                [leaf.y, leaf.openY, leaf.closedY].reduce((a, b) => a < b ? a : b),
                [leaf.x, leaf.openX, leaf.closedX].reduce((a, b) => a > b ? a : b),
                [leaf.y, leaf.openY, leaf.closedY].reduce((a, b) => a > b ? a : b),
              );
              final floor = into!.outline.rects.fold(0.0, (s, r) => s + (r.intersect(sweep)?.area ?? 0));
              expect(floor, closeTo(sweep.area, 1), reason: '${o.id} swings through a wall');
              expect(flat.columns.any((c) => c.rect.overlaps(sweep.inflate(-1))), isFalse, reason: o.id);
            }
          });

          test('a bed fits in every bedroom and a sofa in the reception', () {
            final items = <PlacedItem>[];
            for (final room in flat.rooms.where((r) => r.type == RoomType.bedroom)) {
              for (final type in ['bed_160', 'wardrobe_4']) {
                final spot = rules.findSpot('${room.id}_$type', catalog.find(type)!, items, preferred: room);
                expect(spot, isNotNull, reason: '$type in ${room.id}');
                expect(rules.roomOf(spot!)?.id, room.id);
                expect(rules.check(spot, items), isNull);
                // A wardrobe may end up where a door opens when the room leaves no other wall.
                if (type == 'bed_160') {
                  expect(rules.doorsInTheWay(spot), isEmpty, reason: '$type in ${room.id} blocks a door');
                }
                items.add(spot);
              }
            }
            final reception = flat.rooms.firstWhere((r) => r.type == RoomType.reception);
            for (final type in ['sofa_3', 'sofa_2']) {
              final spot = rules.findSpot(type, catalog.find(type)!, items, preferred: reception);
              expect(spot, isNotNull, reason: type);
              expect(rules.roomOf(spot!)?.id, reception.id);
              expect(rules.doorsInTheWay(spot), isEmpty, reason: '$type blocks a door');
              items.add(spot);
            }
          });
        });
      }
    });
  }
}
