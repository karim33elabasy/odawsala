import 'dart:math' as math;

import 'geometry.dart';

double _num(Object? v) => (v as num).toDouble();

RectCm _rect(Map<String, dynamic> j) =>
    RectCm(_num(j['x_min']), _num(j['y_min']), _num(j['x_max']), _num(j['y_max']));

enum RoomType {
  reception,
  corridor,
  kitchen,
  utility,
  shaft,
  bathroom,
  bedroom,
  balcony,
  other;

  /// Plans may state a "type"; otherwise the room id's prefix decides.
  static RoomType parse(String? type, String id) {
    final key = type ?? id;
    return values.firstWhere((t) => key.startsWith(t.name), orElse: () => other);
  }
}

class Room {
  Room.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      type = RoomType.parse(j['type'] as String?, j['id'] as String),
      nameAr = j['name_ar'] as String,
      furnishable = j['furnishable'] as bool? ?? true,
      confidence = j['confidence'] as String? ?? 'assumed',
      outline = RectilinearPolygon([
        for (final p in j['floor_polygon'] as List) math.Point(_num(p[0]), _num(p[1])),
      ]);

  final String id;
  final RoomType type;
  final String nameAr;
  final bool furnishable;
  final String confidence;
  final RectilinearPolygon outline;
}

/// A wall or column: a full-height solid. Openings are cut out of walls.
class Solid {
  Solid.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      rect = _rect(j),
      height = _num(j['height']);

  final String id;
  final RectCm rect;
  final double height;
}

enum OpeningKind { door, passage, balconyDoor, window, louver }

class Opening {
  Opening.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      kind = switch (j['type']) {
        'door' || 'entrance_door' => OpeningKind.door,
        'opening' => OpeningKind.passage,
        'balcony_door' => OpeningKind.balconyDoor,
        'window' => OpeningKind.window,
        'utility_opening' => OpeningKind.louver,
        final other => throw FormatException('Unknown opening type: $other'),
      },
      wallId = j['wall'] as String,
      rect = _rect(j),
      sill = _num(j['sill']),
      height = _num(j['height']),
      sliding = j['swing'] == 'sliding',
      confidence = j['confidence'] as String? ?? 'assumed';

  final String id;
  final OpeningKind kind;
  final String wallId;
  final RectCm rect;
  final double sill, height;

  /// A sliding door needs no floor area to open.
  final bool sliding;
  final String confidence;

  double get head => sill + height;

  bool get walkThrough =>
      kind == OpeningKind.door || kind == OpeningKind.passage || kind == OpeningKind.balconyDoor;
}

class ApartmentPlan {
  ApartmentPlan({
    required this.id,
    required this.ceiling,
    required this.rooms,
    required this.walls,
    required this.columns,
    required this.openings,
  }) {
    final wallIds = {for (final w in walls) w.id};
    for (final o in openings) {
      if (!wallIds.contains(o.wallId)) {
        throw FormatException('Opening ${o.id} refers to missing wall ${o.wallId}');
      }
    }
  }

  factory ApartmentPlan.fromJson(String id, Map<String, dynamic> j) {
    if (j['schema'] != 'apartment-plan/1.0' || j['units'] != 'cm') {
      throw FormatException('Unsupported plan: ${j['schema']} in ${j['units']}');
    }
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) => [
      for (final e in j[key] as List? ?? const []) f(e as Map<String, dynamic>),
    ];
    return ApartmentPlan(
      id: id,
      ceiling: _num(j['heights']['ceiling']['value']),
      rooms: list('rooms', Room.fromJson),
      walls: list('walls', Solid.fromJson),
      columns: list('columns', Solid.fromJson),
      openings: list('openings', Opening.fromJson),
    );
  }

  final String id;
  final double ceiling;
  final List<Room> rooms;
  final List<Solid> walls;
  final List<Solid> columns;
  final List<Opening> openings;

  late final RectCm bounds = walls.map((w) => w.rect).reduce((a, b) => a.union(b));

  /// Whether the wall holding [o] runs along y (so its width is along x).
  bool runsAlongY(Opening o) {
    final r = walls.firstWhere((w) => w.id == o.wallId).rect;
    return r.d > r.w;
  }

  Room? roomAt(double x, double y) {
    for (final r in rooms) {
      if (r.outline.containsPoint(x, y)) return r;
    }
    return null;
  }

  /// The rooms on either side of an opening.
  List<Room> roomsBeside(Opening o) {
    final r = o.rect;
    final sides = runsAlongY(o)
        ? [(r.x0 - 10, r.cy), (r.x1 + 10, r.cy)]
        : [(r.cx, r.y0 - 10), (r.cx, r.y1 + 10)];
    return [for (final (x, y) in sides) ?roomAt(x, y)];
  }

  Room? roomById(String id) {
    for (final r in rooms) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Floor areas a door needs to open. Furniture may stand there, but the
  /// editor warns about it.
  ///
  /// The source data has no swing directions, so a door takes its full width on
  /// both sides. Passages take a walkway and sliding doors take nothing.
  late final List<DoorClearance> doorClearances = [
    for (final o in openings)
      if (o.walkThrough && !o.sliding) ..._clearances(o),
  ];

  /// The way through sliding doors. Never shown as a warning; new pieces just
  /// avoid it when they are first put down.
  late final List<DoorClearance> slidingWalkways = [
    for (final o in openings)
      if (o.walkThrough && o.sliding) ..._clearances(o),
  ];

  static const double walkwayCm = 60;

  Iterable<DoorClearance> _clearances(Opening o) {
    final alongY = runsAlongY(o);
    final depth = o.kind == OpeningKind.door ? (alongY ? o.rect.d : o.rect.w) : walkwayCm;
    final r = o.rect;
    return [
      DoorClearance(
        o,
        alongY ? RectCm(r.x0 - depth, r.y0, r.x0, r.y1) : RectCm(r.x0, r.y0 - depth, r.x1, r.y0),
      ),
      DoorClearance(
        o,
        alongY ? RectCm(r.x1, r.y0, r.x1 + depth, r.y1) : RectCm(r.x0, r.y1, r.x1, r.y1 + depth),
      ),
    ];
  }
}

class DoorClearance {
  const DoorClearance(this.door, this.rect);
  final Opening door;
  final RectCm rect;
}

class PlanSummary {
  PlanSummary.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      categoryId = j['category'] as String,
      nameAr = j['name_ar'] as String,
      summaryAr = j['summary_ar'] as String,
      areaM2 = (j['area_m2'] as num).toInt(),
      asset = j['asset'] as String;

  final String id, categoryId, nameAr, summaryAr, asset;
  final int areaM2;
}

class PlanCategory {
  PlanCategory(this.nameAr, this.plans);
  final String nameAr;
  final List<PlanSummary> plans;
}

List<PlanCategory> parsePlanIndex(Map<String, dynamic> j) {
  final plans = [for (final p in j['plans'] as List) PlanSummary.fromJson(p as Map<String, dynamic>)];
  return [
    for (final c in j['categories'] as List)
      PlanCategory(c['name_ar'] as String, [
        for (final p in plans)
          if (p.categoryId == c['id']) p,
      ]),
  ];
}
