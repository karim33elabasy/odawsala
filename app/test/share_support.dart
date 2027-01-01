import 'dart:math' as math;

import 'package:oda_w_sala/src/core/catalog.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/doors.dart';
import 'package:oda_w_sala/src/core/floors.dart';
import 'package:oda_w_sala/src/core/plan.dart';

/// What a first evening with the app leaves: a dozen pieces, mostly as they come.
Design typicalDesign(ApartmentPlan plan, Catalog catalog) {
  final r = math.Random(7);
  final b = plan.bounds;
  const ids = [
    'sofa_3', 'armchair', 'armchair', 'coffee_table', 'tv_unit', 'sofa_2',
    'sofa_3', 'coffee_round', 'bookshelf', 'tv_unit', 'armchair', 'sofa_2', //
  ];
  return Design(
    planId: plan.id,
    wallColors: {plan.rooms.first.id: 0xFFE8D9C4},
    items: [
      for (final (n, id) in ids.indexed)
        PlacedItem(
          id: 'item${n + 1}',
          type: catalog.find(id)!,
          // Half of them snapped to a wall, the others wherever the finger left them.
          x: n.isEven ? b.x0 + 40 + n * 55.0 : b.x0 + r.nextDouble() * b.w,
          y: n.isEven ? b.y0 + 44.5 + n * 30 : b.y0 + r.nextDouble() * b.d,
          quarterTurns: n % 4,
          color: n % 5 == 0 ? 0xFF000000 | r.nextInt(1 << 24) : null,
        ),
    ],
  );
}

/// A flat filled to the brim, every piece recoloured and many resized.
Design bigDesign(ApartmentPlan plan, Catalog catalog, {int count = 60}) {
  final r = math.Random(42);
  final b = plan.bounds;
  final types = catalog.all.toList();
  int colour() => 0xFF000000 | r.nextInt(1 << 24);
  return Design(
    planId: plan.id,
    wallColors: {for (final room in plan.rooms.where((x) => x.furnishable)) room.id: colour()},
    floors: {
      for (final (n, room) in plan.rooms.indexed)
        room.id: Floor(FloorKind.values[n % FloorKind.values.length], colour()),
    },
    doors: {
      for (final (n, o) in plan.openings.where((o) => o.kind == OpeningKind.door).indexed)
        o.id: DoorSwing(hingeAtEnd: n.isEven, positiveSide: n % 3 == 0),
    },
    items: [
      for (var n = 0; n < count; n++)
        () {
          var type = types[(n * 7) % types.length];
          if (n % 3 == 0) type = type.resized(Measure.w, type.w + 5 * (1 + n % 4));
          if (n % 4 == 0 && type.designs.length > 1) type = type.designed(type.designs.last);
          return PlacedItem(
            id: 'item${n + 1}',
            type: type,
            x: b.x0 + r.nextDouble() * b.w,
            y: b.y0 + r.nextDouble() * b.d,
            quarterTurns: r.nextInt(4),
            color: colour(),
            material: type.materials.length > 1 && n.isOdd ? type.materials.last : null,
            accents: {for (final f in type.accents.take(n % 3)) f: colour()},
          );
        }(),
    ],
  );
}
