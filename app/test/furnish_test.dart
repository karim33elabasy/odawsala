import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/furnish.dart';
import 'package:oda_w_sala/src/core/placement.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';

import 'furnish_support.dart';
import 'support.dart';

void main() {
  final catalog = loadCatalog();
  final plans = planVariants();
  final all = {...plans, ...indexedPlans()};

  test('every style only asks for pieces and designs the catalogue has', () {
    final ids = <String>{};
    for (final style in furnishStyles) {
      expect(ids.add(style.id), isTrue, reason: style.id);
      expect(style.rooms.keys, containsAll([RoomRole.master, RoomRole.reception, RoomRole.kitchen]));
      for (final want in style.rooms.values.expand((w) => w)) {
        expect(want.picks, isNotEmpty);
        for (final p in want.picks) {
          final type = catalog.find(p.id);
          expect(type, isNotNull, reason: '${style.id}: ${p.id}');
          if (p.design != null) {
            expect(type!.designs.map((d) => d.id), contains(p.design), reason: '${style.id}: ${p.id}');
          }
        }
      }
    }
  });

  test('the biggest bedroom is the master, the others kids and guests', () {
    final roles = roomRoles(plans['as drawn']!);
    String? idOf(RoomRole role) =>
        roles.entries.where((e) => e.value == role).map((e) => e.key.id).firstOrNull;
    expect(idOf(RoomRole.master), 'bedroom_master');
    expect(idOf(RoomRole.kids), 'bedroom_middle');
    expect(idOf(RoomRole.guest), 'bedroom_front');
    expect(roles.keys.map((r) => r.id), isNot(contains('shaft')));
    expect(roomRoles(plans['two bedrooms']!).values, isNot(contains(RoomRole.guest)));
  });

  for (final plan in all.entries) {
    for (final style in furnishStyles) {
      test('${style.nameAr} on the plan ${plan.key}', () {
        final p = plan.value;
        final rules = PlacementRules(p);
        final design = furnish(p, catalog, Design(planId: p.id), style);
        final items = design.items;
        expect(items.map((i) => i.id).toSet().length, items.length, reason: 'ids are unique');

        for (final i in items) {
          final where = '${i.type.id} at ${i.x.round()}, ${i.y.round()}';
          expect(rules.check(i, items), isNull, reason: where);
          expect(rules.rest(i, items).type.z, i.type.z, reason: '$where rests on what is under it');
          if (i.type.shape == 'curtain') continue;
          expect(rules.doorsInTheWay(i), isEmpty, reason: '$where is in a doorway');
          final room = rules.roomOf(i)!;
          final walkways = rules.walkwaysOf(room);
          if (!i.type.isRug && i.type.z < 210) {
            expect(
              i.footprint.any((r) => walkways.any(r.overlaps)),
              isFalse,
              reason: '$where is in a walkway',
            );
          }
        }

        Set<String> shapesIn(Room room) => {
          for (final i in items)
            if (rules.roomOf(i) == room) i.type.shape,
        };
        for (final room in p.rooms.where((r) => r.furnishable)) {
          final shapes = shapesIn(room);
          final has = shapes.contains;
          switch (room.type) {
            case RoomType.bedroom:
              expect(has('bed') || has('bunk_bed'), isTrue, reason: '${room.id} has a bed');
              expect(has('wardrobe') || has('sliding_wardrobe'), isTrue, reason: '${room.id} has a wardrobe');
            case RoomType.reception:
              expect(has('sofa') || has('gilded_seat'), isTrue, reason: 'seating');
              expect(has('tv_unit') || has('media_unit'), isTrue, reason: 'TV unit');
              expect(shapes, contains('dining_set'));
            case RoomType.kitchen:
              expect(shapes, containsAll(['fridge', 'stove', 'sink_cabinet']));
            case RoomType.bathroom:
              expect(shapes, containsAll(['toilet', 'basin']));
            default:
          }
        }
        expect(items.where((i) => i.type.shape == 'washer' && i.type.id != 'dryer'), hasLength(1));

        // Survives saving, and comes out the same every time.
        final again = furnish(p, catalog, Design(planId: p.id), style);
        expect(jsonEncode(again.toJson()), jsonEncode(design.toJson()));
        final loaded = Design.fromJson(
          jsonDecode(jsonEncode(design.toJson())) as Map<String, dynamic>,
          catalog,
        );
        expect(loaded.items.length, items.length);
        for (final room in p.rooms.where((r) => r.furnishable)) {
          final role = roomRoles(p)[room];
          expect(design.wallColor(room.id), style.walls[role] ?? Design.defaultWallColor);
        }
      });
    }
  }

  test('one room alone is refurnished, the rest is left as it was', () {
    final plan = plans['as drawn']!;
    final rules = PlacementRules(plan);
    final before = furnish(plan, catalog, Design(planId: plan.id), furnishStyles.first);
    final kitchen = plan.roomById('kitchen')!;
    final after = furnish(plan, catalog, before, furnishStyles[1], only: kitchen);

    List<String> outside(Design d) => [
      for (final i in d.items)
        if (rules.roomOf(i) != kitchen) jsonEncode(i.toJson()),
    ];
    expect(outside(after), outside(before));
    final inside = after.items.where((i) => rules.roomOf(i) == kitchen).toList();
    expect(inside.map((i) => i.type.id), contains('hood_60'));
    expect(inside.where((i) => i.type.shape == 'fridge'), hasLength(1));
    expect(after.items.map((i) => i.id).toSet().length, after.items.length);
    for (final i in after.items) {
      expect(rules.check(i, after.items), isNull, reason: i.type.id);
    }
    expect(after.wallColor('reception'), before.wallColor('reception'));

    final bare = emptied(plan, after, only: kitchen);
    expect(outside(bare), outside(before));
    expect(bare.items.where((i) => rules.roomOf(i) == kitchen), isEmpty);
    expect(emptied(plan, after).items, isEmpty);
  });

  group('the editor', () {
    EditorController editor() {
      final plan = plans['as drawn']!;
      return EditorController(
        plan: plan,
        catalog: catalog,
        design: Design(planId: plan.id),
      );
    }

    test('furnishes the flat in one step that undo takes back', () {
      final c = editor();
      c.furnishAll(furnishStyles.first);
      expect(c.items.length, greaterThan(30));
      expect(c.takeNotice(), contains(furnishStyles.first.nameAr));
      expect(c.selectedId, isNull);
      c.undo();
      expect(c.items, isEmpty);
      expect(c.canUndo, isFalse);
      c.redo();
      expect(c.items.length, greaterThan(30));
    });

    test('furnishes and empties one room', () {
      final c = editor()..furnishAll(furnishStyles.first);
      final all = c.items.length;
      final room = c.plan.roomById('bedroom_master')!;
      expect(c.countIn(room.id), greaterThan(4));
      expect(c.countIn(null), all);

      c.clearRoom(room.id);
      expect(c.countIn(room.id), 0);
      expect(c.items.length, lessThan(all));
      expect(c.takeNotice(), contains(room.nameAr));
      c.clearRoom(room.id);
      expect(c.takeNotice(), contains('فاضية'));

      c.furnishRoom(room.id, furnishStyles.last);
      expect(c.presentIn(room), contains('bed_160'));
      expect(c.takeNotice(), contains(room.nameAr));
      c.undo();
      expect(c.countIn(room.id), 0);

      c.clearAll();
      expect(c.items, isEmpty);
      c.undo();
      expect(c.items, isNotEmpty);
    });
  });
}
