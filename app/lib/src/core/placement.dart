import 'dart:math' as math;

import 'catalog.dart';
import 'design.dart';
import 'geometry.dart';
import 'plan.dart';

enum PlacementIssue {
  outsideRoom('لازم تبقى جوه أوضة واحدة'),
  hitsColumn('فيه عمود في المكان ده'),
  blocksCorridor('كده هتسد الطرقة'),
  overlapsItem('فيه حاجة تانية في المكان ده');

  const PlacementIssue(this.messageAr);
  final String messageAr;
}

/// Where someone walking through the flat stands and what they look at, cm.
class Viewpoint {
  const Viewpoint(this.x, this.y, this.lookX, this.lookY);
  final double x, y, lookX, lookY;

  /// How far a piece is from what they look at. Standing where the piece would
  /// go counts as far away.
  double distanceTo(PlacedItem i) {
    final b = i.bounds;
    final dx = math.max(0.0, math.max(b.x0 - lookX, lookX - b.x1));
    final dy = math.max(0.0, math.max(b.y0 - lookY, lookY - b.y1));
    final off = math.sqrt(dx * dx + dy * dy) + 0.2 * ((i.x - lookX).abs() + (i.y - lookY).abs());
    final underfoot = !i.type.isRug && i.type.z < 180 && i.footprint.any((r) => r.inflate(30).contains(x, y));
    return off + (underfoot ? 1e5 : 0);
  }
}

/// The single place that decides where furniture may stand. The 2D editor and
/// the Unity view both go through it.
class PlacementRules {
  const PlacementRules(this.plan);

  final ApartmentPlan plan;

  static const double snapCm = 10;

  Room? roomOf(PlacedItem item) {
    for (final room in plan.rooms) {
      if (room.furnishable && item.footprint.every(room.outline.containsRect)) return room;
    }
    return null;
  }

  PlacementIssue? check(PlacedItem item, Iterable<PlacedItem> others) {
    final room = roomOf(item);
    if (room == null) return PlacementIssue.outsideRoom;
    if (item.type.isRug) return null; // Rugs lie under furniture, doors and all.

    bool hits(RectCm r) => item.footprint.any(r.overlaps);

    if (plan.columns.any((c) => hits(c.rect))) return PlacementIssue.hitsColumn;
    if (room.type == RoomType.corridor && item.type.z < 200) {
      final hall = room.outline.bounds, b = item.bounds;
      final free = hall.d > hall.w
          ? _max(b.x0 - hall.x0, hall.x1 - b.x1)
          : _max(b.y0 - hall.y0, hall.y1 - b.y1);
      if (free < ApartmentPlan.walkwayCm) return PlacementIssue.blocksCorridor;
    }
    for (final o in others) {
      if (o.id == item.id || o.type.isRug) continue;
      if (item.type.z >= o.type.top - kEps || o.type.z >= item.type.top - kEps) continue;
      if (o.footprint.any(hits)) return PlacementIssue.overlapsItem;
    }
    return null;
  }

  /// The piece at the height of whatever it stands on: the highest surface
  /// that holds all of it, or the floor.
  PlacedItem rest(PlacedItem item, Iterable<PlacedItem> others) {
    if (!item.type.onTop) return item;
    final z = supportOf(item, others)?.type.top ?? 0;
    return z == item.type.z ? item : item.copyWith(type: item.type.resized(Measure.z, z));
  }

  PlacedItem? supportOf(PlacedItem item, Iterable<PlacedItem> others) {
    PlacedItem? best;
    for (final o in others) {
      if (o.id == item.id || !o.type.isSurface || o.type.top + item.type.h > plan.ceiling) continue;
      if (!o.footprint.any((r) => r.inflate(1).containsRect(item.bounds))) continue;
      if (best == null || o.type.top > best.type.top) best = o;
    }
    return best;
  }

  static double _max(double a, double b) => a > b ? a : b;

  /// Door areas the piece stands in. Allowed, but worth showing in red.
  List<DoorClearance> doorsInTheWay(PlacedItem item) => _hit(plan.doorClearances, item);

  List<DoorClearance> _hit(List<DoorClearance> areas, PlacedItem item) {
    final room = roomOf(item);
    if (room == null || item.type.isRug) return const [];
    return [
      for (final c in areas)
        if (_belongsTo(c, room) &&
            item.type.z < c.door.head &&
            !_isCurtainFor(c, item) &&
            item.footprint.any(c.rect.overlaps))
          c,
    ];
  }

  /// A door's clearance only matters on the side of the wall the room is on.
  bool _belongsTo(DoorClearance c, Room room) => room.outline.rects.any(c.rect.overlaps);

  bool _isCurtainFor(DoorClearance c, PlacedItem item) =>
      item.type.shape == 'curtain' && c.door.kind == OpeningKind.balconyDoor;

  /// Pulls the piece flush against nearby walls, columns and furniture.
  PlacedItem snap(PlacedItem item, Iterable<PlacedItem> others, {double within = snapCm}) {
    final b = item.bounds;
    final room = plan.roomAt(item.x, item.y);
    if (room == null) return item;
    var bestX = double.infinity, bestY = double.infinity;

    void tryX(double line, double y0, double y1) {
      if (y0 >= b.y1 || y1 <= b.y0) return;
      for (final delta in [line - b.x0, line - b.x1]) {
        if (delta.abs() < bestX.abs()) bestX = delta;
      }
    }

    void tryY(double line, double x0, double x1) {
      if (x0 >= b.x1 || x1 <= b.x0) return;
      for (final delta in [line - b.y0, line - b.y1]) {
        if (delta.abs() < bestY.abs()) bestY = delta;
      }
    }

    for (final e in room.outline.edges) {
      e.vertical ? tryX(e.at, e.from, e.to) : tryY(e.at, e.from, e.to);
    }
    // Small things move freely over the surface they stand on.
    if (!item.type.isRug && !(item.type.onTop && supportOf(item, others) != null)) {
      for (final r in [
        for (final c in plan.columns) c.rect,
        for (final o in others)
          if (o.id != item.id && !o.type.isRug) o.bounds,
      ]) {
        tryX(r.x0, r.y0, r.y1);
        tryX(r.x1, r.y0, r.y1);
        tryY(r.y0, r.x0, r.x1);
        tryY(r.y1, r.x0, r.x1);
      }
    }
    return item.copyWith(
      x: bestX.abs() <= within ? item.x + bestX : item.x,
      y: bestY.abs() <= within ? item.y + bestY : item.y,
    );
  }

  /// Which sides of the piece touch a wall of its room.
  ({bool x0, bool x1, bool y0, bool y1}) wallsTouched(PlacedItem item) {
    final b = item.bounds;
    final edges = roomOf(item)?.outline.edges ?? const <Edge>[];
    bool at(bool vertical, double line) => edges.any(
      (e) =>
          e.vertical == vertical &&
          (e.at - line).abs() < 1 &&
          (vertical ? e.from < b.y1 && e.to > b.y0 : e.from < b.x1 && e.to > b.x0),
    );
    return (x0: at(true, b.x0), x1: at(true, b.x1), y0: at(false, b.y0), y1: at(false, b.y1));
  }

  /// Turns a piece dropped close to a wall so its back is against it.
  PlacedItem facingRoom(PlacedItem item) {
    final room = plan.roomAt(item.x, item.y);
    if (room == null || _centred.contains(item.type.shape)) return item;
    var nearest = 80.0;
    var turns = item.quarterTurns;
    for (final e in room.outline.edges) {
      final along = e.vertical ? item.y : item.x, across = e.vertical ? item.x : item.y;
      final distance = (across - e.at).abs();
      if (along < e.from || along > e.to || distance >= nearest) continue;
      nearest = distance;
      turns = _backTo(e);
    }
    return item.copyWith(quarterTurns: turns);
  }

  /// Turns that put a piece's back (+y at rest) towards the wall behind [e].
  static int _backTo(Edge e) => e.vertical ? (e.inward > 0 ? 1 : 3) : (e.inward > 0 ? 2 : 0);

  /// The same, for code that lays out whole rooms.
  static int backTo(Edge e) => _backTo(e);

  /// Doors, passages and windows that [room] has.
  List<Opening> openingsOf(Room room) => [
    for (final o in plan.openings)
      if (plan.roomsBeside(o).contains(room)) o,
  ];

  /// Where [room] is open to the next room with no wall between them.
  List<Edge> openSidesOf(Room room) => [
    for (final e in room.outline.edges)
      for (final other in plan.rooms)
        if (other != room)
          for (final f in other.outline.edges)
            if (f.vertical == e.vertical &&
                (f.at - e.at).abs() < 1 &&
                math.min(e.to, f.to) - math.max(e.from, f.from) > 1)
              Edge(
                vertical: e.vertical,
                at: e.at,
                from: math.max(e.from, f.from),
                to: math.min(e.to, f.to),
                inward: e.inward,
              ),
  ];

  /// Floor of [room] that people walk through to get in and out: door swings,
  /// the way through passages and sliding doors, and its open sides. A sliding
  /// door only opens half, so its way is [slack] narrower at both ends.
  List<RectCm> walkwaysOf(Room room, {double slack = 10}) => [
    for (final c in plan.doorClearances)
      if (_belongsTo(c, room)) c.rect,
    for (final c in plan.slidingWalkways)
      if (_belongsTo(c, room))
        plan.runsAlongY(c.door)
            ? RectCm(c.rect.x0, c.rect.y0 + slack, c.rect.x1, c.rect.y1 - slack)
            : RectCm(c.rect.x0 + slack, c.rect.y0, c.rect.x1 - slack, c.rect.y1),
    for (final e in openSidesOf(room))
      e.vertical
          ? RectCm(
              math.min(e.at, e.at + e.inward * ApartmentPlan.walkwayCm),
              e.from,
              math.max(e.at, e.at + e.inward * ApartmentPlan.walkwayCm),
              e.to,
            )
          : RectCm(
              e.from,
              math.min(e.at, e.at + e.inward * ApartmentPlan.walkwayCm),
              e.to,
              math.max(e.at, e.at + e.inward * ApartmentPlan.walkwayCm),
            ),
  ];

  /// The nearest place where the piece may stand, up to [reach] cm away.
  PlacedItem? settle(PlacedItem item, List<PlacedItem> others, {int reach = 80}) {
    const step = 10;
    final here = rest(item, others);
    if (check(here, others) == null) return here;
    PlacedItem? best;
    var bestDistance = double.infinity;
    for (var dx = -reach; dx <= reach; dx += step) {
      for (var dy = -reach; dy <= reach; dy += step) {
        final distance = (dx * dx + dy * dy).toDouble();
        if (distance >= bestDistance) continue;
        final candidate = rest(snap(item.copyWith(x: item.x + dx, y: item.y + dy), others), others);
        if (check(candidate, others) == null) {
          best = candidate;
          bestDistance = distance;
        }
      }
    }
    return best;
  }

  /// First sensible free spot for a new piece: in [preferred] if given, then in
  /// the rooms the piece is meant for. Null when nothing fits.
  PlacedItem? findSpot(String id, FurnitureType type, List<PlacedItem> others, {Room? preferred}) {
    final rooms = <Room>[
      ?preferred,
      for (final t in type.rooms) ...plan.rooms.where((r) => r.type == t),
    ].where((r) => r.furnishable);
    for (final room in rooms.toSet()) {
      final spot = _spotIn(room, id, type, others);
      if (spot != null) return spot;
    }
    return null;
  }

  /// The free spot in [room] nearest to what a person standing in it looks at,
  /// but not on top of them.
  PlacedItem? findSpotNear(
    Viewpoint view,
    Room room,
    String id,
    FurnitureType type,
    List<PlacedItem> others,
  ) => _spotIn(room, id, type, others, view: view);

  static const _centred = {'rug', 'chandelier', 'ceiling_fan', 'dining_set', 'table', 'nest_tables'};

  PlacedItem? _spotIn(Room room, String id, FurnitureType type, List<PlacedItem> others, {Viewpoint? view}) {
    if (type.onTop) {
      final spot = _spotOnTop(room, id, type, others, view);
      if (spot != null) return spot;
    }
    PlacedItem? best;
    var bestCost = double.infinity;
    void consider(PlacedItem candidate, double usual) {
      // Windows still matter to someone standing in the room; the middle of
      // the wall does not.
      final cost = view == null ? usual : view.distanceTo(candidate) + (usual >= 1000 ? 1000 : 0);
      if (cost >= bestCost || check(candidate, others) != null) return;
      // A spot in a door's way is the last resort.
      final clear = doorsInTheWay(candidate).isEmpty && _hit(plan.slidingWalkways, candidate).isEmpty;
      final total = clear ? cost : cost + 1e6;
      if (total < bestCost) {
        best = candidate;
        bestCost = total;
      }
    }

    if (_centred.contains(type.shape)) {
      final reach = view == null ? 120.0 : 250.0;
      final middle = room.outline.rects.reduce((a, b) => a.area >= b.area ? a : b);
      final (cx, cy) = view == null ? (middle.cx, middle.cy) : (view.lookX, view.lookY);
      for (var turns = 0; turns < 2; turns++) {
        for (var dx = -reach; dx <= reach; dx += 10) {
          for (var dy = -reach; dy <= reach; dy += 10) {
            consider(
              PlacedItem(id: id, type: type, x: cx + dx, y: cy + dy, quarterTurns: turns),
              dx.abs() + dy.abs() + turns,
            );
          }
        }
      }
      return best;
    }

    for (final e in room.outline.edges) {
      final turns = _backTo(e);
      final at = e.at + e.inward * type.d / 2;
      final length = e.to - e.from;
      if (length < type.w - kEps) continue;
      final slack = length - type.w;
      // Stepped from both ends, so a mirrored flat is searched at mirrored places.
      for (var s = 0.0; ; s += 5) {
        final last = s >= slack;
        for (final off in last ? [slack] : {s, slack - s}) {
          final along = e.from + type.w / 2 + off;
          final item = PlacedItem(
            id: id,
            type: type,
            x: e.vertical ? at : along,
            y: e.vertical ? along : at,
            quarterTurns: turns,
          );
          consider(item, _wallCost(item, e, room));
        }
        if (last) break;
      }
    }
    return best;
  }

  /// A free place on a counter or table in the room, facing the same way.
  PlacedItem? _spotOnTop(Room room, String id, FurnitureType type, List<PlacedItem> others, Viewpoint? view) {
    final surfaces = [
      for (final o in others)
        if (o.type.isSurface && o.type.top <= 130 && roomOf(o) == room) o,
    ];
    view == null
        ? surfaces.sort((a, b) => b.type.w.compareTo(a.type.w))
        : surfaces.sort((a, b) => view.distanceTo(a).compareTo(view.distanceTo(b)));
    for (final s in surfaces) {
      for (final at in const [0.0, -0.25, 0.25, -0.5, 0.5]) {
        final room = s.type.w - type.w, back = (s.type.d - type.d) / 2;
        if (room < 0 || back < 0) break;
        final offset = RectCm.centered(room * at, back * 0.6, 0, 0).rotated(s.quarterTurns);
        final item = rest(
          PlacedItem(
            id: id,
            type: type,
            x: s.x + offset.cx,
            y: s.y + offset.cy,
            quarterTurns: s.quarterTurns,
          ),
          others,
        );
        if (item.type.z > 0 && check(item, others) == null) return item;
      }
    }
    return null;
  }

  /// Lower is better: windows stay clear of tall pieces, curtains go to them,
  /// beds and seating sit mid-wall, storage goes to the corners.
  double _wallCost(PlacedItem item, Edge e, Room room) {
    final b = item.bounds;
    final from = e.vertical ? b.y0 : b.x0, to = e.vertical ? b.y1 : b.x1;
    final offCentre = ((from + to) / 2 - (e.from + e.to) / 2).abs();
    final toCorner = [from - e.from, e.to - to].reduce((a, b) => a < b ? a : b);
    final curtain = item.type.shape == 'curtain';
    var cost =
        const {
          'bed',
          'sofa',
          'tv_unit',
          'media_unit',
          'tv',
          'gilded_seat',
          'air_conditioner',
        }.contains(item.type.shape)
        ? offCentre
        : toCorner;
    var atWindow = false;
    for (final o in plan.openings) {
      final glazed = o.kind == OpeningKind.window || o.kind == OpeningKind.balconyDoor;
      if (!glazed || plan.runsAlongY(o) != e.vertical) continue;
      final near = e.vertical
          ? o.rect.inflate(1).contains(e.at, o.rect.cy)
          : o.rect.inflate(1).contains(o.rect.cx, e.at);
      if (!near) continue;
      final o0 = e.vertical ? o.rect.y0 : o.rect.x0, o1 = e.vertical ? o.rect.y1 : o.rect.x1;
      if (curtain) {
        atWindow = true;
        cost = ((o0 + o1) / 2 - (from + to) / 2).abs();
      } else if (from < o1 && to > o0 && item.type.top > o.sill) {
        cost += 1000;
      }
    }
    return curtain && !atWindow ? cost + 1000 : cost;
  }
}
