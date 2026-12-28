import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/placement.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final plan = loadPlan();
  final catalog = loadCatalog();
  final rules = PlacementRules(plan);

  PlacedItem put(String type, double x, double y, [int turns = 0, String id = 'a']) =>
      PlacedItem(id: id, type: catalog.find(type)!, x: x, y: y, quarterTurns: turns);

  test('every catalogue shape stays inside its stated size', () {
    for (final t in catalog.all) {
      expect(catalog.categories.map((c) => c.id), contains(t.categoryId), reason: t.id);
      for (final p in t.parts) {
        expect(p.w > 0 && p.d > 0 && p.h > 0, isTrue, reason: '${t.id} has an empty part');
        expect(p.rect.x0, greaterThanOrEqualTo(-t.w / 2 - 1), reason: t.id);
        expect(p.rect.x1, lessThanOrEqualTo(t.w / 2 + 1), reason: t.id);
        expect(p.rect.y0, greaterThanOrEqualTo(-t.d / 2 - 1), reason: t.id);
        expect(p.rect.y1, lessThanOrEqualTo(t.d / 2 + 1), reason: t.id);
        expect(p.z, greaterThanOrEqualTo(0), reason: t.id);
      }
      expect(t.top, lessThanOrEqualTo(plan.ceiling), reason: t.id);
    }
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
