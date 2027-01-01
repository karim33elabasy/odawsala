import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/doors.dart';
import 'package:oda_w_sala/src/core/geometry.dart';
import 'package:oda_w_sala/src/core/placement.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/core/scene_builder.dart';

import 'support.dart';

void main() {
  final plan = loadPlan();
  final catalog = loadCatalog();
  final flips = PlanFlip.values.where((f) => !f.isNone).toList();

  Matcher sameRect(RectCm r) => isA<RectCm>()
      .having((q) => q.x0, 'x0', closeTo(r.x0, 1e-6))
      .having((q) => q.y0, 'y0', closeTo(r.y0, 1e-6))
      .having((q) => q.x1, 'x1', closeTo(r.x1, 1e-6))
      .having((q) => q.y1, 'y1', closeTo(r.y1, 1e-6));

  void near((double, double) a, (double, double) b, [String? reason]) {
    expect(a.$1, closeTo(b.$1, 1e-6), reason: reason);
    expect(a.$2, closeTo(b.$2, 1e-6), reason: reason);
  }

  /// Pieces all over the flat, some standing well and some not.
  Design furnished() {
    final rules = PlacementRules(plan);
    final items = <PlacedItem>[];
    final corner = catalog.all.firstWhere((t) => t.shape == 'corner_sofa');
    final side = corner.optionList.firstWhere((o) => o.id == 'side');
    for (final t in [corner.withOption(side, 0), corner.withOption(side, 1), ...catalog.all.take(40)]) {
      final spot = rules.findSpot('ok${items.length}', t, items);
      if (spot != null) items.add(spot);
    }
    final random = math.Random(7);
    final types = [corner, corner.withOption(side, 1), ...catalog.all];
    final b = plan.bounds;
    for (var i = 0; i < 300; i++) {
      items.add(
        PlacedItem(
          id: 'any$i',
          type: types[random.nextInt(types.length)],
          x: b.x0 + random.nextInt(b.w ~/ 5) * 5,
          y: b.y0 + random.nextInt(b.d ~/ 5) * 5,
          quarterTurns: random.nextInt(4),
        ),
      );
    }
    final doors = plan.openings.where((o) => o.kind == OpeningKind.door).toList();
    return Design(
      planId: plan.id,
      items: items,
      wallColors: {plan.rooms.first.id: 0xFF112233},
      doors: {
        for (final (i, o) in doors.indexed) o.id: DoorSwing(hingeAtEnd: i.isEven, positiveSide: i % 3 == 0),
      },
    );
  }

  test('a flip has a value, a name in files and an inverse', () {
    expect(PlanFlip.fromJson(null), PlanFlip.none);
    for (final f in PlanFlip.values) {
      expect(PlanFlip.fromJson(f.toJson()), f);
      expect({f}, contains(PlanFlip(x: f.x, y: f.y)));
      expect(f.to(f), PlanFlip.none);
    }
    expect(const PlanFlip(x: true).to(const PlanFlip(y: true)), const PlanFlip(x: true, y: true));
  });

  test('a mirrored flat has the same rooms, walls and openings', () {
    for (final f in PlanFlip.values) {
      final m = plan.flipped(f);
      expect((m.id, m.flip), (plan.id, f));
      expect(m.bounds, sameRect(plan.bounds));
      for (final (i, room) in plan.rooms.indexed) {
        expect(m.rooms[i].id, room.id);
        expect(m.rooms[i].outline.area, closeTo(room.outline.area, 1e-6), reason: room.id);
        expect(m.rooms[i].outline.bounds, sameRect(f.rect(room.outline.bounds, plan.bounds)));
        final c = room.outline.rects.first;
        final at = f.point(c.cx, c.cy, plan.bounds);
        expect(m.roomAt(at.x, at.y)?.id, room.id);
      }
      for (final o in m.openings) {
        final wall = m.walls.firstWhere((w) => w.id == o.wallId).rect;
        expect(wall.inflate(0.01).containsRect(o.rect), isTrue, reason: '$f ${o.id}');
        expect(m.runsAlongY(o), plan.runsAlongY(plan.openings.firstWhere((p) => p.id == o.id)));
        expect(
          [for (final r in m.roomsBeside(o)) r.id],
          unorderedEquals([
            for (final r in plan.roomsBeside(plan.openings.firstWhere((p) => p.id == o.id))) r.id,
          ]),
        );
      }
      for (final (i, c) in plan.columns.indexed) {
        expect(m.columns[i].rect, sameRect(f.rect(c.rect, plan.bounds)));
      }
    }
  });

  test('flips count from the plan file, so they do not add up', () {
    const x = PlanFlip(x: true), both = PlanFlip(x: true, y: true);
    final viaX = plan.flipped(x).flipped(both), direct = plan.flipped(both);
    for (final (i, w) in direct.walls.indexed) {
      expect(viaX.walls[i].rect, sameRect(w.rect));
    }
    final back = plan.flipped(both).flipped(PlanFlip.none);
    expect(back.flip, PlanFlip.none);
    for (final (i, o) in plan.openings.indexed) {
      expect(back.openings[i].rect, sameRect(o.rect));
    }
    expect(identical(plan.flipped(PlanFlip.none), plan), isTrue);
  });

  test('a mirrored flat builds a scene of the same size', () {
    double volume(Iterable<Box3> boxes) => boxes.fold(0, (s, b) => s + b.rect.area * b.h);
    final scene = ApartmentScene.build(plan);
    for (final f in flips) {
      final m = ApartmentScene.build(plan.flipped(f));
      expect(volume(m.solids), closeTo(volume(scene.solids), 1));
      expect(volume(m.paints.map((p) => p.box)), closeTo(volume(scene.paints.map((p) => p.box)), 1));
      expect(m.floors, hasLength(scene.floors.length));
      expect(jsonEncode(m.toJson()), isNotEmpty);
      final at = f.point(scene.spawn.x, scene.spawn.y, plan.bounds);
      near((m.spawn.x, m.spawn.y), (at.x, at.y));
      // Yaw is clockwise from +y: still looking into the flat.
      final yaw = scene.spawn.yaw * math.pi / 180;
      final look = (math.sin(yaw) * (f.x ? -1 : 1), math.cos(yaw) * (f.y ? -1 : 1));
      final mirrored = m.spawn.yaw * math.pi / 180;
      near((math.sin(mirrored), math.cos(mirrored)), look);
    }
  });

  test('door areas and assumed swings are mirrored too', () {
    for (final f in flips) {
      final m = plan.flipped(f);
      expect(m.doorClearances, hasLength(plan.doorClearances.length));
      for (final c in plan.doorClearances) {
        final want = f.rect(c.rect, plan.bounds);
        expect(
          m.doorClearances.where((d) => d.door.id == c.door.id).map((d) => d.rect),
          contains(sameRect(want)),
          reason: '$f ${c.door.id}',
        );
      }
      for (final o in plan.openings.where((o) => o.kind == OpeningKind.door)) {
        final alongY = plan.runsAlongY(o), there = m.openings.firstWhere((p) => p.id == o.id);
        final swing = DoorSwing.assumed(plan, o), mirrored = DoorSwing.assumed(m, there);
        expect(mirrored, swing.flipped(f, alongY), reason: '$f ${o.id}');
        // The leaf itself lands on the mirror image.
        final a = swing.leaf(o.rect, alongY), b = mirrored.leaf(there.rect, alongY);
        for (final (p, q) in [
          (f.point(a.x, a.y, plan.bounds), (b.x, b.y)),
          (f.point(a.openX, a.openY, plan.bounds), (b.openX, b.openY)),
          (f.point(a.closedX, a.closedY, plan.bounds), (b.closedX, b.closedY)),
        ]) {
          near((p.x, p.y), q, '$f ${o.id}');
        }
      }
    }
  });

  test('a mirrored piece covers the mirror image of its footprint', () {
    final design = furnished();
    for (final f in flips) {
      for (final i in design.items) {
        final m = i.flipped(f, plan.bounds);
        expect(m.footprint, hasLength(i.footprint.length));
        for (final r in i.footprint) {
          expect(m.footprint, contains(sameRect(f.rect(r, plan.bounds))), reason: '$f ${i.id} ${i.type.id}');
        }
      }
    }
  });

  test('a design stands in a mirrored flat exactly as it stood before', () {
    final design = furnished();
    final rules = PlacementRules(plan);
    // Each against the pieces that were put down properly.
    Iterable<PlacedItem> others(Design d, PlacedItem i) =>
        d.items.where((o) => o.id.startsWith('ok') && o.id != i.id);
    final before = [for (final i in design.items) rules.check(i, others(design, i))];
    expect(before.where((b) => b == null).length, greaterThan(10));
    expect(before.toSet().length, greaterThan(3));
    for (final f in flips) {
      final m = design.flippedTo(f, plan);
      final there = PlacementRules(plan.flipped(f));
      expect(m.flip, f);
      expect(m.wallColors, design.wallColors);
      for (final (n, i) in m.items.indexed) {
        expect(there.check(i, others(m, i)), before[n], reason: '$f ${i.id} ${i.type.id}');
        expect(there.roomOf(i)?.id, rules.roomOf(design.items[n])?.id);
      }
      expect(there.doorsInTheWay(m.items.first).map((c) => c.door.id).toSet(), {
        ...rules.doorsInTheWay(design.items.first).map((c) => c.door.id),
      });
    }
  });

  test('flipping there and back, by any route, gives the design back', () {
    final design = furnished();
    final text = jsonEncode(design.toJson());
    for (final f in flips) {
      for (final via in PlanFlip.values) {
        // The plan may be handed over in any orientation.
        final back = design.flippedTo(f, plan).flippedTo(via, plan.flipped(f)).flippedTo(PlanFlip.none, plan);
        expect(jsonEncode(back.toJson()), text, reason: '$f via $via');
      }
      final there = design.flippedTo(f, plan);
      // The L-shaped sofa changes sides when one axis is mirrored, not when both are.
      expect(there.items.first.type.options['side'], f.x == f.y ? 0 : 1);
      final saved = Design.fromJson(jsonDecode(jsonEncode(there.toJson())) as Map<String, dynamic>, catalog);
      expect(saved.flip, f);
      expect(jsonEncode(saved.toJson()), jsonEncode(there.toJson()));
      expect(there.copyWith(items: const []).flip, f);
    }
    expect(design.toJson().containsKey('flip'), isFalse);
    expect(Design.fromJson(jsonDecode(text) as Map<String, dynamic>, catalog).flip, PlanFlip.none);
  });

  test('doors the user set open the mirrored way', () {
    const swing = DoorSwing(hingeAtEnd: false, positiveSide: true);
    expect(
      swing.flipped(const PlanFlip(x: true), true),
      const DoorSwing(hingeAtEnd: false, positiveSide: false),
    );
    expect(
      swing.flipped(const PlanFlip(x: true), false),
      const DoorSwing(hingeAtEnd: true, positiveSide: true),
    );
    expect(
      swing.flipped(const PlanFlip(y: true), true),
      const DoorSwing(hingeAtEnd: true, positiveSide: true),
    );
    final design = furnished();
    for (final f in flips) {
      final m = plan.flipped(f), there = design.flippedTo(f, plan);
      for (final o in plan.openings.where((o) => design.doors.containsKey(o.id))) {
        final alongY = plan.runsAlongY(o), q = m.openings.firstWhere((p) => p.id == o.id);
        final a = design.swingOf(plan, o).leaf(o.rect, alongY), b = there.swingOf(m, q).leaf(q.rect, alongY);
        final open = f.point(a.openX, a.openY, plan.bounds);
        near((open.x, open.y), (b.openX, b.openY), '$f ${o.id}');
      }
    }
  });

  group('flat numbers', () {
    Map<String, dynamic> entry([Map<String, dynamic> more = const {}]) => {
      'id': 'p',
      'category': 'c',
      'name_ar': 'ن',
      'summary_ar': '',
      'area_m2': 75,
      'asset': 'a.json',
      ...more,
    };

    test('an entry that says nothing gets four mirrored flats a floor', () {
      final p = PlanSummary.fromJson(entry());
      expect((p.generation, p.isOld, p.bedrooms, p.unitsPerFloor), ('new', false, 0, 4));
      expect([for (var n = 1; n <= 5; n++) p.flipForUnit(n)], [...PlanFlip.values, PlanFlip.none]);
      expect(
        [
          for (final n in [1, 4, 5, 8, 9, 24]) p.floorOfUnit(n),
        ],
        [0, 0, 1, 1, 2, 5],
      );
    });

    test('the index decides which flat is mirrored how', () {
      final p = PlanSummary.fromJson(
        entry({
          'generation': 'old',
          'bedrooms': 2,
          'units_per_floor': 2,
          'unit_flips': [
            [true, true],
            [false, true],
          ],
        }),
      );
      expect((p.isOld, p.bedrooms), (true, 2));
      expect(p.flipForUnit(1), const PlanFlip(x: true, y: true));
      expect(p.flipForUnit(4), const PlanFlip(y: true));
      expect(p.floorOfUnit(5), 2);
      expect(PlanSummary.fromJson(entry({'units_per_floor': 6})).unitFlips, hasLength(6));
      expect(
        () => PlanSummary.fromJson(
          entry({
            'units_per_floor': 2,
            'unit_flips': [
              [true, false],
            ],
          }),
        ),
        throwsFormatException,
      );
    });

    test('the plans shipped say what they are', () {
      final plans = parsePlanIndex(readJson('assets/plans/index.json')).expand((c) => c.plans);
      final a = plans.firstWhere((p) => p.id == 'social_90_a');
      expect((a.generation, a.bedrooms, a.unitsPerFloor), ('new', 3, 4));
      for (final p in plans) {
        expect({for (var n = 1; n <= p.unitsPerFloor; n++) p.flipForUnit(n)}, isNotEmpty);
      }
    });
  });
}
