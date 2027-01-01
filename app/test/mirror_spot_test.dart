import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/placement.dart';
import 'package:oda_w_sala/src/core/plan.dart';

import 'furnish_support.dart';
import 'support.dart';

void main() {
  test('a mirrored flat offers a spot as good as the plain one', () {
    final catalog = loadCatalog();
    // Handed pieces are another piece once mirrored.
    final types = catalog.all.where((t) => !t.shape.startsWith('corner')).toList();
    for (final e in indexedPlans(flips: const [PlanFlip.none]).entries) {
      final plan = e.value;
      final plain = PlacementRules(plan);
      for (final f in PlanFlip.values.where((f) => !f.isNone)) {
        final other = plan.flipped(f);
        final turned = PlacementRules(other);
        for (final room in plan.rooms.where((r) => r.furnishable)) {
          final twin = other.rooms.firstWhere((r) => r.id == room.id);
          for (final t in types) {
            final a = plain.findSpot('a', t, const [], preferred: room);
            final b = turned.findSpot('a', t, const [], preferred: twin);
            final reason = '${e.key} $f ${room.id} ${t.id}';
            expect(a == null, b == null, reason: reason);
            if (a == null || b == null) continue;
            expect(plain.doorsInTheWay(a).isEmpty, turned.doorsInTheWay(b).isEmpty, reason: reason);
          }
        }
      }
    }
  });
}
