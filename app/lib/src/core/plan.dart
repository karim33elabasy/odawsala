import 'dart:math' as math;

import 'geometry.dart';

double _num(Object? v) => (v as num).toDouble();

RectCm _rect(Map<String, dynamic> j) =>
    RectCm(_num(j['x_min']), _num(j['y_min']), _num(j['x_max']), _num(j['y_max']));

/// How a flat differs from the plan file: mirrored left-right ([x], the x
/// coordinates run the other way), front-back ([y]) or both. The four flats of
/// a floor are such mirror images of one another.
class PlanFlip {
  const PlanFlip({this.x = false, this.y = false});

  /// Absent in files written before flats could be mirrored.
  factory PlanFlip.fromJson(Map<String, dynamic>? j) =>
      j == null ? none : PlanFlip(x: j['x'] as bool? ?? false, y: j['y'] as bool? ?? false);

  static const PlanFlip none = PlanFlip();
  static const List<PlanFlip> values = [
    none,
    PlanFlip(x: true),
    PlanFlip(y: true),
    PlanFlip(x: true, y: true),
  ];

  final bool x, y;

  bool get isNone => !x && !y;

  /// What turns this orientation into [other], and back.
  PlanFlip to(PlanFlip other) => PlanFlip(x: x != other.x, y: y != other.y);

  /// Where [r] lies once mirrored within [within].
  RectCm rect(RectCm r, RectCm within) {
    final sx = within.x0 + within.x1, sy = within.y0 + within.y1;
    return RectCm(x ? sx - r.x1 : r.x0, y ? sy - r.y1 : r.y0, x ? sx - r.x0 : r.x1, y ? sy - r.y0 : r.y1);
  }

  math.Point<double> point(double px, double py, RectCm within) =>
      math.Point(x ? within.x0 + within.x1 - px : px, y ? within.y0 + within.y1 - py : py);

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  @override
  bool operator ==(Object other) => other is PlanFlip && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'PlanFlip(x: $x, y: $y)';
}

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

  Room._(this.id, this.type, this.nameAr, this.furnishable, this.confidence, this.outline);

  final String id;
  final RoomType type;
  final String nameAr;
  final bool furnishable;
  final String confidence;
  final RectilinearPolygon outline;

  /// The corners are listed backwards when one axis is mirrored, so the
  /// outline keeps going round the same way.
  Room _flipped(PlanFlip f, RectCm within) {
    final points = [for (final p in outline.points) f.point(p.x, p.y, within)];
    return Room._(
      id,
      type,
      nameAr,
      furnishable,
      confidence,
      RectilinearPolygon(f.x != f.y ? points.reversed.toList() : points),
    );
  }
}

/// A wall or column: a full-height solid. Openings are cut out of walls.
class Solid {
  Solid.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      rect = _rect(j),
      height = _num(j['height']);

  const Solid._(this.id, this.rect, this.height);

  final String id;
  final RectCm rect;
  final double height;

  Solid _flipped(PlanFlip f, RectCm within) => Solid._(id, f.rect(rect, within), height);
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

  const Opening._(
    this.id,
    this.kind,
    this.wallId,
    this.rect,
    this.sill,
    this.height,
    this.sliding,
    this.confidence,
  );

  Opening _flipped(PlanFlip f, RectCm within) =>
      Opening._(id, kind, wallId, f.rect(rect, within), sill, height, sliding, confidence);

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
    this.flip = PlanFlip.none,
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

  /// How this plan differs from the one in the file.
  final PlanFlip flip;

  /// This flat in the orientation [to], counted from the plan file and not
  /// from this plan: `flipped(PlanFlip.none)` always gives the file's plan back.
  /// Everything is mirrored within [bounds], which therefore stay the same, and
  /// keeps its id.
  ApartmentPlan flipped(PlanFlip to) {
    final by = flip.to(to);
    if (by.isNone) return this;
    return ApartmentPlan(
      id: id,
      ceiling: ceiling,
      rooms: [for (final r in rooms) r._flipped(by, bounds)],
      walls: [for (final w in walls) w._flipped(by, bounds)],
      columns: [for (final c in columns) c._flipped(by, bounds)],
      openings: [for (final o in openings) o._flipped(by, bounds)],
      flip: to,
    );
  }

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
      asset = j['asset'] as String,
      generation = j['generation'] as String? ?? 'new',
      bedrooms = j['bedrooms'] as int? ?? 0,
      approx = j['approx'] as bool? ?? false,
      unitsPerFloor = j['units_per_floor'] as int? ?? 4,
      unitFlips = [
        for (final f in j['unit_flips'] as List? ?? const []) PlanFlip(x: f[0] as bool, y: f[1] as bool),
      ] {
    if (unitsPerFloor < 1) throw FormatException('Plan $id has no flats on a floor');
    if (unitFlips.isEmpty) {
      unitFlips.addAll([for (var i = 0; i < unitsPerFloor; i++) PlanFlip.values[i % 4]]);
    } else if (unitFlips.length != unitsPerFloor) {
      throw FormatException('Plan $id lists ${unitFlips.length} flips for $unitsPerFloor flats on a floor');
    }
  }

  final String id, categoryId, nameAr, summaryAr, asset;
  final int areaM2;

  /// `new` or `old`: which of the ministry's models the building follows.
  final String generation;

  /// 0 when the index does not say.
  final int bedrooms;

  /// Rebuilt from published room sizes rather than a drawing: the rooms are the
  /// right size, but where they lie is a best guess.
  final bool approx;
  final int unitsPerFloor;

  /// The orientation of each flat on a floor, in the order they are numbered.
  final List<PlanFlip> unitFlips;

  bool get isOld => generation == 'old';

  /// Flats are numbered from 1, floor after floor.
  PlanFlip flipForUnit(int unitNumber) => unitFlips[(unitNumber - 1) % unitsPerFloor];

  /// 0 is the ground floor.
  int floorOfUnit(int unitNumber) => (unitNumber - 1) ~/ unitsPerFloor;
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
