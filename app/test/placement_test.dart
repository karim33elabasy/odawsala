import 'package:oda_w_sala/src/core/catalog.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/floors.dart';
import 'package:oda_w_sala/src/core/placement.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/core/shapes.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final plan = loadPlan();
  final catalog = loadCatalog();
  final rules = PlacementRules(plan);

  PlacedItem put(String type, double x, double y, [int turns = 0, String id = 'a']) =>
      PlacedItem(id: id, type: catalog.find(type)!, x: x, y: y, quarterTurns: turns);

  // Listed size, then every mix of smallest and largest.
  Iterable<FurnitureType> sizes(FurnitureType made) sync* {
    yield made;
    for (final pick in [
      for (final w in const [0, 1])
        for (final d in const [0, 1])
          for (final h in const [0, 1]) {Measure.w: w, Measure.d: d, Measure.h: h},
    ]) {
      var v = made;
      for (final m in made.measures.where((m) => m != Measure.z)) {
        final (lo, hi) = v.range(m, plan.ceiling);
        v = v.resized(m, pick[m] == 0 ? lo : hi);
      }
      yield v;
    }
  }

  Iterable<FurnitureType> variants(FurnitureType t) sync* {
    var settings = [t];
    for (final o in t.optionList) {
      settings = [
        for (final s in settings)
          if (o.isLength) ...[
            s.withOption(o, o.lo),
            s.withOption(o, o.hi),
          ] else
            for (var i = 0; i < o.choices.length; i++) s.withOption(o, o.first + i),
      ];
    }
    // Every mix of options on every design would be thousands; spread them out.
    for (final (n, design) in t.designs.indexed) {
      for (final s
          in settings.length == 1 ? settings : [for (var i = n; i < settings.length; i += 7) settings[i]]) {
        yield* sizes(s.designed(design));
      }
    }
  }

  test('every design stays inside its stated size, however it is resized', () {
    final wrong = <String>{};
    for (final listed in catalog.all) {
      expect(catalog.categories.map((c) => c.id), contains(listed.categoryId), reason: listed.id);
      expect(listed.designs.length, greaterThan(1), reason: listed.shape);
      expect({for (final d in listed.designs) d.id}, hasLength(listed.designs.length));
      for (final t in variants(listed)) {
        final what = '${t.shape}/${t.design.id} ${t.w}x${t.d}x${t.h} ${t.options}';
        for (final p in t.parts) {
          if (!(p.w > 0 && p.d > 0 && p.h > 0)) wrong.add('$what: empty part');
          if (p.z < -0.01) wrong.add('$what: below its base');
          if (p.rect.x0 < -t.w / 2 - 1 || p.rect.x1 > t.w / 2 + 1) wrong.add('$what: too wide');
          if (p.rect.y0 < -t.d / 2 - 1 || p.rect.y1 > t.d / 2 + 1) wrong.add('$what: too deep');
        }
        if (t.mainFinish == null && t.accents.isEmpty) wrong.add('$what: nothing to colour');
        if (t.top > plan.ceiling + 0.01) wrong.add('$what: through the ceiling');
      }
    }
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('every catalogue piece fits somewhere in the empty flat', () {
    final homeless = [
      for (final t in catalog.all)
        if (rules.findSpot('a', t, const []) == null) t.id,
    ];
    expect(homeless, isEmpty);
  });

  test('furniture is kept off walls, columns, doors, the shaft and each other', () {
    expect(rules.check(put('nightstand', 500, 1100), const []), isNull);
    expect(rules.check(put('nightstand', 224, 730), const []), PlacementIssue.outsideRoom);
    expect(rules.check(put('nightstand', 675, 1100), const []), PlacementIssue.outsideRoom);
    expect(rules.check(put('nightstand', 337, 955), const []), PlacementIssue.hitsColumn);
    expect(
      rules.check(put('nightstand', 500, 1100), [put('nightstand', 520, 1100, 0, 'b')]),
      PlacementIssue.overlapsItem,
    );
  });

  test('a piece may stand in the way of a door, and the door is reported', () {
    final item = put('nightstand', 370, 940);
    expect(rules.check(item, const []), isNull);
    expect(rules.doorsInTheWay(item).single.door.id, 'D05');
    expect(rules.doorsInTheWay(put('nightstand', 500, 1100)), isEmpty);
  });

  test('the sliding balcony door keeps no floor area', () {
    expect(plan.openings.singleWhere((o) => o.id == 'D08').sliding, isTrue);
    expect(plan.doorClearances.where((c) => c.door.id == 'D08'), isEmpty);
    expect(rules.doorsInTheWay(put('coffee_table', 545, 145)), isEmpty);
  });

  test('new pieces are put clear of doors while there is room', () {
    for (final t in catalog.all) {
      expect(rules.doorsInTheWay(rules.findSpot('a', t, const [])!), isEmpty, reason: t.id);
    }
  });

  test('the corridor keeps a 60 cm walkway', () {
    expect(rules.check(put('nightstand', 383, 420, 1), const []), PlacementIssue.blocksCorridor);
    expect(rules.check(put('mirror', 401.5, 420, 3), const []), isNull);
  });

  test('rugs go under furniture and wall units go over it', () {
    expect(rules.check(put('rug_200', 500, 1050), [put('nightstand', 500, 1050, 0, 'b')]), isNull);
    final base = put('kitchen_base_80', 100, 410, 2, 'b');
    expect(rules.check(put('kitchen_wall_80', 100, 396.5, 2), [base]), isNull);
    expect(
      rules.check(put('kitchen_wall_80', 100, 396.5, 2), [put('fridge', 100, 415, 2, 'b')]),
      PlacementIssue.overlapsItem,
    );
  });

  test('the free corner of an L sofa can hold a table', () {
    final sofa = put('corner_left', 240, 180);
    expect(rules.check(sofa, const []), isNull);
    expect(rules.check(put('coffee_table', 300, 125, 0, 'b'), [sofa]), isNull);
    expect(rules.check(put('coffee_table', 170, 125, 0, 'b'), [sofa]), PlacementIssue.overlapsItem);
  });

  test('turning keeps parts and footprint in step', () {
    for (final id in ['corner_left', 'corner_right']) {
      final type = catalog.find(id)!;
      for (final p in type.parts) {
        final covered = type.footprint.fold(0.0, (s, r) => s + (r.intersect(p.rect)?.area ?? 0));
        expect(covered, closeTo(p.rect.area, 1), reason: id);
      }
    }
    // At rest the back is at +y; a quarter turn counter-clockwise sends it to -x.
    final parts = catalog.find('sofa_3')!.parts;
    final backrest = parts.reduce((a, b) => a.z + a.h >= b.z + b.h ? a : b);
    final back = backrest.rect.rotated(1);
    expect(back.cx, lessThan(0));
  });

  test('snapping pulls a piece flush with the wall', () {
    final s = rules.snap(put('nightstand', 500, 1163), const []);
    expect(s.bounds.y1, closeTo(1190, 0.001));
  });

  group('editor', () {
    EditorController editor([void Function(Design)? onSave]) => EditorController(
      plan: plan,
      catalog: catalog,
      design: Design(planId: plan.id),
      onSave: onSave,
    );

    test('an illegal drop returns the piece and says why', () {
      final c = editor()..add(catalog.find('nightstand')!);
      final before = c.selected!;
      c
        ..dragTo(before.id, 224, 730)
        ..endDrag();
      expect((c.selected!.x, c.selected!.y), (before.x, before.y));
      expect(c.takeNotice(), PlacementIssue.outsideRoom.messageAr);
      expect(c.takeNotice(), isNull);
    });

    test('undo and redo cover adding, moving and painting', () {
      final c = editor()..add(catalog.find('nightstand')!);
      final id = c.selectedId!;
      c
        ..dragTo(id, 500, 1100)
        ..endDrag()
        ..paintRoom('kitchen', 0xFF112233);
      expect(c.design.wallColor('kitchen'), 0xFF112233);
      c.undo();
      expect(c.design.wallColor('kitchen'), Design.defaultWallColor);
      expect(c.selected!.y, 1100);
      c
        ..undo()
        ..undo();
      expect(c.design.items, isEmpty);
      expect(c.canUndo, isFalse);
      c
        ..redo()
        ..redo()
        ..redo();
      expect(c.design.wallColor('kitchen'), 0xFF112233);
    });

    test('a design survives saving', () {
      Design? saved;
      editor((d) => saved = d)
        ..add(catalog.find('bed_160')!)
        ..rotateSelected()
        ..colorSelected(0xFF010203)
        ..paintRoom('reception', 0xFF2F6B72);
      final back = Design.fromJson(saved!.toJson(), catalog);
      expect(back.toJson(), saved!.toJson());
      expect(back.items.single.color, 0xFF010203);
    });

    test('a piece keeps its size, design, material and colours', () {
      Design? saved;
      final c = editor((d) => saved = d)..add(catalog.find('sofa_3')!);
      c
        ..resizeTo(Measure.w, 240)
        ..endResize()
        ..designSelected(c.selected!.type.designs[1])
        ..materialSelected(Finish.leather)
        ..accentSelected(Finish.soft, 0xFF112233);
      final back = Design.fromJson(saved!.toJson(), catalog).items.single;
      expect((back.type.w, back.type.design.id), (240, 'modern'));
      expect(back.toJson(), c.selected!.toJson());
      expect(back.type.parts.map(back.finishOf), contains(Finish.leather));
      c.resetSelected();
      expect(c.selected!.customised, isFalse);
    });

    test('resizing keeps the back on the wall and refuses what cannot fit', () {
      final c = editor()..add(catalog.find('wardrobe_4')!);
      final before = c.selected!;
      final walls = rules.wallsTouched(before);
      c
        ..resizeTo(Measure.d, 75)
        ..endResize();
      expect(c.selected!.type.d, 75);
      expect(rules.wallsTouched(c.selected!), walls);
      expect(rules.check(c.selected!, c.items), isNull);
      c
        ..resizeTo(Measure.w, 380)
        ..endResize();
      expect(c.takeNotice(), contains('المقاس'));
      expect(c.selected!.type.w, before.type.w);
    });

    test('small appliances stand on a counter, travel with it and come down', () {
      final c = editor()
        ..selectRoom('kitchen')
        ..add(catalog.find('kitchen_base_80')!);
      final counter = c.selected!;
      c.add(catalog.find('microwave')!);
      final micro = c.selected!;
      expect(micro.type.z, counter.type.top);
      c.selectItem(counter.id);
      final offset = (micro.x - counter.x, micro.y - counter.y);
      c
        ..dragTo(counter.id, 150, 485)
        ..endDrag();
      final moved = c.items.firstWhere((i) => i.id == counter.id);
      final rider = c.items.firstWhere((i) => i.id == micro.id);
      expect(rider.x - moved.x, closeTo(offset.$1, 0.01));
      expect(rider.y - moved.y, closeTo(offset.$2, 0.01));
      c.removeSelected();
      expect(c.items.single.type.z, 0);
    });

    test('dropping a card on the plan puts the piece there', () {
      final c = editor()..addAt(catalog.find('nightstand')!, 500, 1150);
      expect(c.selected!.x, closeTo(500, 10));
      expect(c.selected!.bounds.y1, closeTo(1190, 0.01));
      expect(c.recent.single.id, 'nightstand');
    });

    test('what a walker adds lands in the room they stand in, near what they look at', () {
      final c = editor()..add(catalog.find('bed_160')!);
      expect(rules.roomOf(c.selected!)!.type, RoomType.bedroom);
      // In the middle kids' room, looking right.
      final room = plan.roomAt(520, 720)!;
      c.walkTo(const Viewpoint(480, 720, 600, 720));
      for (final id in ['wardrobe_kids', 'nightstand', 'sofa_2', 'coffee_table', 'rug_kids', 'chandelier']) {
        c.add(catalog.find(id)!);
        expect(rules.roomOf(c.selected!), room, reason: id);
        if (id == 'wardrobe_kids') {
          expect(c.selected!.footprint.any((r) => r.inflate(20).contains(480, 720)), isFalse);
        }
      }
      // What cannot fit there is refused, not sent to another room.
      final count = c.items.length;
      c.add(catalog.find('corner_left')!);
      expect(c.items, hasLength(count));
      expect(c.takeNotice(), contains(room.nameAr));
      c.walkTo(null);
      expect(c.selectedRoomId, room.id);
    });

    test('the next piece goes where the last one went, if it belongs there', () {
      final c = editor()..addAt(catalog.find('nightstand')!, 520, 720);
      final room = rules.roomOf(c.selected!);
      c.add(catalog.find('chest')!);
      expect(rules.roomOf(c.selected!), room);
      c.add(catalog.find('coffee_table')!);
      expect(rules.roomOf(c.selected!)!.type, RoomType.reception);
    });

    test('an L-shaped sofa can change sides and lose its side backrest', () {
      Design? saved;
      final c = editor((d) => saved = d)..add(catalog.find('corner_left')!);
      ShapeOption option(String id) => c.selected!.type.optionList.firstWhere((o) => o.id == id);
      double backs() => c.selected!.type.parts.where((p) => p.d > 100 && p.z + p.h > 75).length.toDouble();
      expect(backs(), 1);
      c.optionSelected(option('back'), 1);
      expect(backs(), 0);
      c.optionSelected(option('side'), 1);
      expect(c.selected!.type.footprint.last.x1, c.selected!.type.w / 2);
      c
        ..stretchTo(option('leg'), 110)
        ..endResize();
      expect(c.selected!.type.footprint.last.w, 110);
      final back = Design.fromJson(saved!.toJson(), catalog).items.single;
      expect(back.type.options, c.selected!.type.options);
      expect(back.looksLike(c.selected!), isTrue);
      c.resetSelected();
      expect(c.selected!.customised, isFalse);
    });

    test('floors and door swings are saved and undone', () {
      Design? saved;
      final c = editor((d) => saved = d);
      final door = c.doors.firstWhere((d) => d.id == 'D05');
      final assumed = c.swingOf(door);
      c
        ..layFloor('kitchen', const Floor(FloorKind.checker, 0xFFEEEEEE))
        ..selectDoor('D05')
        ..flipHinge();
      expect(c.swingOf(door).hingeAtEnd, !assumed.hingeAtEnd);
      final back = Design.fromJson(saved!.toJson(), catalog);
      expect(back.floors['kitchen']!.kind, FloorKind.checker);
      expect(back.swingOf(plan, door).hingeAtEnd, !assumed.hingeAtEnd);
      c
        ..undo()
        ..undo();
      expect(c.design.floors, isEmpty);
    });

    test('doors open into rooms, not the corridor', () {
      final c = editor();
      for (final door in c.doors.where((d) => !d.sliding)) {
        final leaf = c.swingOf(door).leaf(door.rect, plan.runsAlongY(door));
        final x = (leaf.openX + leaf.x) / 2, y = (leaf.openY + leaf.y) / 2;
        final into = plan.roomsBeside(door).where((r) => r.type.name != 'corridor');
        expect(
          into.any((r) => r.outline.rects.any((q) => q.inflate(1).contains(x, y))),
          isTrue,
          reason: door.id,
        );
      }
    });

    test('search forgives spelling, and suggestions fit the room', () {
      expect(catalog.search('ثلاجه').first.shape, 'fridge');
      expect(catalog.search('كنبه').first.shape, 'sofa');
      expect(catalog.search('   '), isEmpty);
      final kitchen = plan.rooms.firstWhere((r) => r.id == 'kitchen').type;
      final first = catalog.suggest(kitchen, const {});
      expect(first.first.rooms, contains(kitchen));
      expect(catalog.suggest(kitchen, {first.first.id}).first.id, isNot(first.first.id));
    });

    test('filling the flat never yields an illegal layout, and then says it is full', () {
      final c = editor();
      for (var i = 0; i < 25; i++) {
        c.add(catalog.find('wardrobe_4')!);
      }
      expect(c.design.items.length, inInclusiveRange(3, 24));
      expect(c.takeNotice(), contains('مفيش مكان'));
      for (final i in c.items) {
        expect(rules.check(i, c.items), isNull);
      }
    });
  });
}
