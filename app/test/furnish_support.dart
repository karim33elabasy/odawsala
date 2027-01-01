import 'dart:convert';

import 'package:oda_w_sala/src/core/plan.dart';

import 'support.dart';

/// The plan's JSON seen in a mirror, as the other flats on a floor are.
Map<String, dynamic> mirrored(Map<String, dynamic> plan, {bool x = false, bool y = false}) {
  final j = jsonDecode(jsonEncode(plan)) as Map<String, dynamic>;
  void flip(Map<String, dynamic> box, String axis) {
    final lo = box['${axis}_min'] as num, hi = box['${axis}_max'] as num;
    box['${axis}_min'] = -hi;
    box['${axis}_max'] = -lo;
  }

  for (final room in j['rooms'] as List) {
    room['floor_polygon'] = [
      for (final p in room['floor_polygon'] as List) [x ? -(p[0] as num) : p[0], y ? -(p[1] as num) : p[1]],
    ];
  }
  for (final key in const ['walls', 'columns', 'openings']) {
    for (final box in j[key] as List) {
      if (x) flip(box as Map<String, dynamic>, 'x');
      if (y) flip(box as Map<String, dynamic>, 'y');
    }
  }
  return j;
}

/// The plan's JSON with one room walled up, as a smaller flat would be.
Map<String, dynamic> without(Map<String, dynamic> plan, String roomId) {
  final j = jsonDecode(jsonEncode(plan)) as Map<String, dynamic>;
  (j['rooms'] as List).removeWhere((r) => r['id'] == roomId);
  (j['openings'] as List).removeWhere((o) => (o['connects'] as List).contains(roomId));
  return j;
}

/// The bundled plan and the variants the furnisher has never seen.
Map<String, ApartmentPlan> planVariants() {
  final json = readJson(planPath);
  return {
    'as drawn': ApartmentPlan.fromJson('social_90_a', json),
    'mirrored in x': ApartmentPlan.fromJson('mx', mirrored(json, x: true)),
    'mirrored in y': ApartmentPlan.fromJson('my', mirrored(json, y: true)),
    'mirrored in both': ApartmentPlan.fromJson('mxy', mirrored(json, x: true, y: true)),
    'two bedrooms': ApartmentPlan.fromJson('two', without(json, 'bedroom_front')),
    'two bedrooms mirrored': ApartmentPlan.fromJson(
      'two_mx',
      mirrored(without(json, 'bedroom_middle'), x: true),
    ),
  };
}

/// Every plan in the index, in each of the orientations a flat of it can have.
Map<String, ApartmentPlan> indexedPlans({List<PlanFlip> flips = PlanFlip.values}) {
  final index = readJson('assets/plans/index.json');
  return {
    for (final e in index['plans'] as List)
      for (final f in flips)
        '${e['id']}${f.x ? ' flipped x' : ''}${f.y ? ' flipped y' : ''}': ApartmentPlan.fromJson(
          e['id'] as String,
          readJson(e['asset'] as String),
        ).flipped(f),
  };
}
