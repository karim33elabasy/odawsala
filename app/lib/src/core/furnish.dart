import 'dart:math' as math;
import 'dart:typed_data';

import 'catalog.dart';
import 'design.dart';
import 'furnish_styles.dart';
import 'geometry.dart';
import 'placement.dart';
import 'plan.dart';

export 'furnish_styles.dart';

// Furnishing a flat in one go. A style (furnish_styles.dart) lists what each
// kind of room wants; this file knows how each kind of piece is placed. Rooms
// are only known by their type, outline, doors and windows, so any plan works,
// mirrored or not.
//
// Every piece is tried in many places, mostly along the walls, and takes the
// cheapest one that: passes PlacementRules.check, stays out of door swings and
// walkways, leaves the floor other pieces need in front of them, and keeps
// every door and every piece reachable on foot (a flood fill over the floor,
// for someone 45 cm wide). What does not fit is left out.

/// What each room of [plan] is used for. Rooms that take no furniture are left out.
Map<Room, RoomRole> roomRoles(ApartmentPlan plan) {
  final bedrooms = [
    for (final r in plan.rooms)
      if (r.furnishable && r.type == RoomType.bedroom) r,
  ];
  final bySize = [...bedrooms]
    ..sort((a, b) {
      final d = b.outline.area.compareTo(a.outline.area);
      return d != 0 ? d : bedrooms.indexOf(a).compareTo(bedrooms.indexOf(b));
    });
  return {
    for (final r in plan.rooms)
      if (r.furnishable)
        r: ?switch (r.type) {
          RoomType.bedroom => switch (bySize.indexOf(r)) {
            0 => RoomRole.master,
            final n => n.isOdd ? RoomRole.kids : RoomRole.guest,
          },
          RoomType.reception => RoomRole.reception,
          RoomType.kitchen => RoomRole.kitchen,
          RoomType.bathroom => RoomRole.bathroom,
          RoomType.utility => RoomRole.utility,
          RoomType.balcony => RoomRole.balcony,
          RoomType.corridor => RoomRole.corridor,
          RoomType.shaft || RoomType.other => null,
        },
  };
}

/// [design] without the pieces in [only], or without any piece at all.
Design emptied(ApartmentPlan plan, Design design, {Room? only}) {
  if (only == null) return design.copyWith(items: const []);
  final rules = PlacementRules(plan);
  return design.copyWith(
    items: [
      for (final i in design.items)
        if (rules.roomOf(i) != only) i,
    ],
  );
}

/// Furnishes the whole flat in [style], or just the room [only]. What stood
/// there before is replaced; other rooms are left alone. Every piece passes
/// [PlacementRules.check], and the same input always gives the same result.
Design furnish(ApartmentPlan plan, Catalog catalog, Design design, FurnishStyle style, {Room? only}) {
  final roles = roomRoles(plan);
  final base = emptied(plan, design, only: only);
  final job = _Job(plan, catalog, [...base.items]);
  final done = <Room, RoomRole>{};
  for (final role in _order) {
    for (final room in plan.rooms) {
      if (roles[room] != role || (only != null && room != only)) continue;
      _Layout(job, room).furnish(style.rooms[role] ?? const []);
      done[room] = role;
    }
  }
  return base.copyWith(
    items: job.items,
    wallColors: {
      ...base.wallColors,
      for (final e in done.entries)
        if (style.walls[e.value] != null) e.key.id: style.walls[e.value]!,
    },
    floors: {
      ...base.floors,
      for (final e in done.entries)
        if (style.floors[e.value] != null) e.key.id: style.floors[e.value]!,
    },
  );
}

// The laundry balcony goes before the kitchen and the bathroom, which only
// take the washing machine if it found no place there.
const _order = [
  RoomRole.master,
  RoomRole.kids,
  RoomRole.guest,
  RoomRole.reception,
  RoomRole.utility,
  RoomRole.kitchen,
  RoomRole.bathroom,
  RoomRole.balcony,
  RoomRole.corridor,
];

const _fronts = [(0, -1), (1, 0), (0, 1), (-1, 0)];
const _rights = [(1, 0), (0, 1), (-1, 0), (0, -1)];

/// Below this a piece is in the way of someone walking.
const double _headroom = 150;

RectCm _beside(RectCm b, (int, int) dir, double depth) => switch (dir) {
  (1, _) => RectCm(b.x1, b.y0, b.x1 + depth, b.y1),
  (-1, _) => RectCm(b.x0 - depth, b.y0, b.x0, b.y1),
  (_, 1) => RectCm(b.x0, b.y1, b.x1, b.y1 + depth),
  _ => RectCm(b.x0, b.y0 - depth, b.x1, b.y0),
};

RectCm _frontOf(PlacedItem i, double depth) => _beside(i.bounds, _fronts[i.quarterTurns % 4], depth);

RectCm _sideOf(PlacedItem i, int sign, double depth) {
  final (x, y) = _rights[i.quarterTurns % 4];
  return _beside(i.bounds, (x * sign, y * sign), depth);
}

bool _low(PlacedItem i) => !i.type.isRug && i.type.z < _headroom;

double _dist(double ax, double ay, double bx, double by) =>
    math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

/// The whole flat while it is being furnished.
class _Job {
  _Job(this.plan, this.catalog, this.items) : rules = PlacementRules(plan);

  final ApartmentPlan plan;
  final Catalog catalog;
  final PlacementRules rules;
  final List<PlacedItem> items;
  var _serial = 0;

  String newId() {
    final taken = {for (final i in items) i.id};
    do {
      _serial++;
    } while (taken.contains('item$_serial'));
    return 'item$_serial';
  }

  FurnitureType? type(Pick p) {
    final t = catalog.find(p.id);
    if (t == null) return null;
    final design = t.designs.where((d) => d.id == p.design).firstOrNull;
    final made = design == null ? t : t.designed(design);
    return p.w == null ? made : made.resized(Measure.w, p.w!);
  }
}

/// A place a piece could take: against [edge], centred at [along] on it.
class _Cand {
  const _Cand(this.item, [this.edge, this.along = 0]);
  final PlacedItem item;
  final Edge? edge;
  final double along;
}

/// Floor that stays free in front of or beside a piece.
class _Zone {
  const _Zone(this.owner, this.rect);
  final PlacedItem owner;
  final RectCm rect;
}

/// One room being furnished.
class _Layout {
  _Layout(this.job, this.room) {
    _grid = _Grid(room, job.plan);
    // Only what an empty room already allows can be asked of a furnished one.
    final empty = _grid.reached(const [], clear);
    gates = [
      for (final r in clear)
        if (_grid.touches(empty, r)) r,
    ];
  }

  final _Job job;
  final Room room;
  late final _Grid _grid;

  ApartmentPlan get plan => job.plan;
  PlacementRules get rules => job.rules;
  List<PlacedItem> get items => job.items;

  late final List<RectCm> clear = rules.walkwaysOf(room);

  /// The ways in and out that must stay connected.
  late final List<RectCm> gates;
  late final List<Opening> openings = rules.openingsOf(room);
  late final List<Opening> doors = [
    for (final o in openings)
      if (o.walkThrough) o,
  ];
  late final List<Opening> glazed = [
    for (final o in openings)
      if (o.kind == OpeningKind.window || o.kind == OpeningKind.balconyDoor) o,
  ];
  late final Opening? entrance = doors
      .where((o) => o.kind == OpeningKind.door && plan.roomsBeside(o).length == 1)
      .firstOrNull;
  late final RectCm middle = room.outline.rects.reduce((a, b) => a.area >= b.area ? a : b);

  final List<_Zone> zones = [];

  /// Floor that someone must still be able to walk up to.
  final List<RectCm> needs = [];
  final Map<Spot, List<_Cand>> put = {};
  var _trial = 0;

  /// Free depth between the sofa and the TV.
  double _seatGap = 0;

  void furnish(List<Want> wants) {
    final used = <Want>{};
    for (final (n, w) in wants.indexed) {
      if (used.contains(w)) continue;
      Want? next(Spot spot) =>
          wants.skip(n + 1).where((x) => x.spot == spot && !used.contains(x)).firstOrNull;
      switch (w.spot) {
        case Spot.curtain:
          _curtains(w);
        case Spot.bed || Spot.single:
          final storage = next(Spot.wardrobe);
          if (storage != null) used.add(storage);
          _beds(w, storage, next(Spot.desk));
        case Spot.wardrobe || Spot.storage:
          _storage(w);
        case Spot.nearDining:
          // Listed before the table, it takes its wall first: near the kitchen.
          final table = put[Spot.dining]?.firstOrNull?.item;
          final near = table == null ? _kitchenDoor : (table.x, table.y);
          if (near != null) _storage(w, near: near);
        case Spot.bedside:
          _bedside(w);
        case Spot.desk:
          _desk(w);
        case Spot.chair:
          _chairs(w);
        case Spot.sofa:
          final tv = next(Spot.tv);
          if (tv != null) used.add(tv);
          _seating(w, tv);
        case Spot.tv:
          _storage(w);
        case Spot.coffee:
          _coffee(w);
        case Spot.seat:
          _seats(w);
        case Spot.dining:
          _dining(w);
        case Spot.entrance:
          _entrance(w);
        case Spot.corner || Spot.loose:
          _loose(w);
        case Spot.above:
          _above(w);
        case Spot.onTop:
          _onTop(w);
        case Spot.ceiling:
          _ceiling(w);
        case Spot.rug:
          _rug(w);
        case Spot.sink ||
            Spot.cooker ||
            Spot.fridge ||
            Spot.counter ||
            Spot.washer ||
            Spot.shower ||
            Spot.toilet ||
            Spot.basin:
          final group = [w, ...wants.skip(n + 1).where((x) => _fitted.contains(x.spot))];
          used.addAll(group);
          _fittings(group);
        case Spot.upper:
          _uppers(w);
      }
    }
  }

  static const _fitted = {
    Spot.sink,
    Spot.cooker,
    Spot.fridge,
    Spot.counter,
    Spot.washer,
    Spot.shower,
    Spot.toilet,
    Spot.basin,
  };

  /// What a kitchen or a bathroom is no use without. The washing machine
  /// counts while the flat has none.
  static const _vital = {Spot.sink, Spot.cooker, Spot.fridge, Spot.toilet, Spot.basin, Spot.washer};

  /// Set while a tight room is tried again: the smallest pick goes first.
  bool _compact = false;

  bool get _washed => items.any((i) => i.type.shape == 'washer');

  /// The fitted pieces of a kitchen or bathroom, in the order listed. In a
  /// room too small for that, the vital ones go first and as small as the
  /// style allows, in whichever order gets the most of them in, and the rest
  /// take what is left.
  void _fittings(List<Want> group) {
    void place(Iterable<Want> order, {bool compact = false}) {
      for (final w in order) {
        _compact = compact && _vital.contains(w.spot);
        switch (w.spot) {
          case Spot.shower || Spot.toilet || Spot.basin:
            _fixture(w);
          case Spot.washer:
            if (!_washed) room.type == RoomType.kitchen ? _kitchen(w) : _loose(w);
          default:
            _kitchen(w);
        }
      }
      _compact = false;
    }

    final vital = [
      for (final w in group)
        if (_vital.contains(w.spot)) w,
    ];
    int missing() =>
        vital.where((w) => w.spot == Spot.washer ? !_washed : put[w.spot]?.isEmpty ?? true).length;
    final mark = _mark(), serial = job._serial;
    place(group);
    var least = missing();
    if (least == 0) return;
    final rest = [
      for (final w in group)
        if (!_vital.contains(w.spot)) w,
    ];
    List<Want>? best;
    for (final order in _orders(vital)) {
      _rewind(mark);
      job._serial = serial;
      place([...order, ...rest], compact: true);
      final m = missing();
      if (m == 0) return;
      if (m < least) (least, best) = (m, order);
    }
    _rewind(mark);
    job._serial = serial;
    best == null ? place(group) : place([...best, ...rest], compact: true);
  }

  static Iterable<List<Want>> _orders(List<Want> of) sync* {
    if (of.length < 2) {
      yield of;
      return;
    }
    for (final first in of) {
      for (final tail in _orders([
        for (final w in of)
          if (!identical(w, first)) w,
      ])) {
        yield [first, ...tail];
      }
    }
  }

  // Building blocks -------------------------------------------------------

  PlacedItem _make(Pick p, FurnitureType t, double x, double y, int turns) =>
      PlacedItem(id: '~${_trial++}', type: t, x: x, y: y, quarterTurns: turns % 4, color: p.color);

  /// A point [forward] and [right] of the middle of [a], as it stands.
  (double, double) _from(PlacedItem a, double forward, [double right = 0]) {
    final (fx, fy) = _fronts[a.quarterTurns % 4];
    final (rx, ry) = _rights[a.quarterTurns % 4];
    return (a.x + fx * forward + rx * right, a.y + fy * forward + ry * right);
  }

  /// Nothing stands on [r] and it is all floor of this room.
  bool _open(RectCm r, {PlacedItem? except}) =>
      room.outline.containsRect(r) &&
      !plan.columns.any((c) => c.rect.overlaps(r)) &&
      !items.any((o) => !identical(o, except) && _low(o) && o.footprint.any(r.overlaps));

  /// Whether [i] may stand where it is: the placement rules hold, it keeps
  /// out of doorways and of the floor other pieces need, and [front] cm
  /// before it are free. [loose] pieces may stand in the zones of [beside].
  bool _fits(
    PlacedItem i, {
    double front = 0,
    bool loose = false,
    PlacedItem? beside,
    bool anywhere = false,
  }) {
    if (rules.roomOf(i) != room || rules.check(i, items) != null) return false;
    if (i.type.isRug) return true;
    if (!anywhere && i.type.z < 210) {
      final curtain = i.type.shape == 'curtain';
      if (!curtain && i.footprint.any((r) => clear.any(r.overlaps))) return false;
    }
    if (_low(i) && !(loose && beside == null)) {
      for (final z in zones) {
        if (identical(z.owner, beside) || identical(z.owner, i)) continue;
        if (i.footprint.any(z.rect.overlaps)) return false;
      }
    }
    return front <= 0 || _open(_frontOf(i, front), except: i);
  }

  /// How far the floor beside [i] is free, on its left (-1) or right (1).
  double _sideGap(PlacedItem i, int sign, {double max = 100}) {
    for (var g = 5.0; g <= max; g += 5) {
      if (!_open(_sideOf(i, sign, g), except: i)) return g - 5;
    }
    return max;
  }

  /// Zero for a piece pushed into a corner or up against its neighbour.
  double _corner(PlacedItem i) => math.min(_sideGap(i, -1), _sideGap(i, 1));

  RectCm _zoneAt(Opening o, double reach) => plan.runsAlongY(o)
      ? RectCm(o.rect.x0 - reach, o.rect.y0, o.rect.x1 + reach, o.rect.y1)
      : RectCm(o.rect.x0, o.rect.y0 - reach, o.rect.x1, o.rect.y1 + reach);

  /// High when [i] stands in front of a window it would cover; [low] when it
  /// is under one.
  double _windowCost(PlacedItem i, {double low = 0}) {
    var cost = 0.0;
    for (final o in glazed) {
      if (!_zoneAt(o, 30).overlaps(i.bounds)) continue;
      cost += i.type.top > o.sill + kEps && i.type.z < o.head ? 1000 : low;
    }
    return cost;
  }

  bool _onEdge(Opening o, Edge e) =>
      plan.runsAlongY(o) == e.vertical &&
      (e.vertical
          ? o.rect.inflate(1).contains(e.at, o.rect.cy) && o.rect.cy > e.from && o.rect.cy < e.to
          : o.rect.inflate(1).contains(o.rect.cx, e.at) && o.rect.cx > e.from && o.rect.cx < e.to);

  double _toDoor(PlacedItem i) =>
      doors.isEmpty ? 0 : doors.map((o) => _dist(i.x, i.y, o.rect.cx, o.rect.cy)).reduce(math.min);

  /// Every place along the walls where [t] stands with its back to one.
  List<_Cand> _wallSpots(Pick p, FurnitureType t, {double step = 5}) {
    final out = <_Cand>[];
    final blocks = [
      for (final c in plan.columns) c.rect,
      for (final o in items)
        if (_low(o) && o.bounds.overlaps(room.outline.bounds)) o.bounds,
      ...clear,
      for (final z in zones) z.rect,
    ];
    for (final e in room.outline.edges) {
      if (e.to - e.from < t.w - kEps) continue;
      final lo = e.from + t.w / 2, hi = math.max(lo, e.to - t.w / 2);
      final at = e.at + e.inward * t.d / 2;
      final stops = <double>{lo, hi};
      for (var s = lo; s < hi; s += step) {
        stops.add(s);
      }
      // Centred on a window.
      for (final o in glazed) {
        final v = e.vertical ? o.rect.cy : o.rect.cx;
        if (_onEdge(o, e) && v > lo && v < hi) stops.add(v);
      }
      // Flush against whatever is already on this wall.
      for (final r in blocks) {
        final near = e.vertical
            ? r.x0 < e.at + t.d + 1 && r.x1 > e.at - t.d - 1
            : r.y0 < e.at + t.d + 1 && r.y1 > e.at - t.d - 1;
        if (!near) continue;
        for (final v in e.vertical ? [r.y0 - t.w / 2, r.y1 + t.w / 2] : [r.x0 - t.w / 2, r.x1 + t.w / 2]) {
          if (v > lo && v < hi) stops.add(v);
        }
      }
      for (final s in stops.toList()..sort()) {
        var item = _make(p, t, e.vertical ? at : s, e.vertical ? s : at, PlacementRules.backTo(e));
        // A column that only just sticks out of the wall: stand in front of it.
        var out0 = 0.0;
        for (final c in plan.columns) {
          if (!c.rect.overlaps(item.bounds)) continue;
          final far = e.vertical
              ? (e.inward > 0 ? c.rect.x1 : c.rect.x0)
              : (e.inward > 0 ? c.rect.y1 : c.rect.y0);
          out0 = math.max(out0, (far - e.at).abs());
        }
        if (out0 > 0 && out0 <= 20) {
          item = item.copyWith(
            x: e.vertical ? item.x + e.inward * out0 : null,
            y: e.vertical ? null : item.y + e.inward * out0,
          );
        }
        out.add(_Cand(item, e, s));
      }
    }
    return out;
  }

  /// Whether every way in and every [needs] can still be walked to with
  /// [more] in the room.
  bool _walkable([List<PlacedItem> more = const [], List<RectCm> wanted = const []]) {
    final blocks = [
      for (final o in [...items, ...more])
        if (_low(o) && o.bounds.overlaps(room.outline.bounds)) ...o.footprint,
    ];
    if (gates.isEmpty) return true;
    final reached = _grid.reached(blocks, gates);
    return [...gates, ...needs, ...wanted].every((r) => _grid.touches(reached, r));
  }

  /// The cheapest of [cands] that leaves the room walkable. With [must], the
  /// cheapest at all if none does.
  (_Cand, double)? _best(
    Iterable<_Cand> cands,
    double Function(_Cand) cost, {
    double limit = 800,
    double need = 0,
    bool must = false,
  }) {
    final scored = <(double, int, _Cand)>[];
    for (final (n, c) in cands.indexed) {
      final v = cost(c);
      if (v < limit) scored.add((v, n, c));
    }
    scored.sort((a, b) {
      final d = a.$1.compareTo(b.$1);
      return d != 0 ? d : a.$2.compareTo(b.$2);
    });
    for (final (v, _, c) in scored.take(40)) {
      if (_walkable([c.item], [if (need > 0) _frontOf(c.item, need)])) return (c, v);
    }
    return must && scored.isNotEmpty ? (scored.first.$3, scored.first.$1) : null;
  }

  /// Puts a piece in the room for the time being. [front] cm before it stay
  /// free, and the first [need] cm must stay reachable.
  void _push(
    Spot spot,
    _Cand c, {
    double front = 0,
    double need = 0,
    List<RectCm> keep = const [],
    RectCm? reach,
  }) {
    items.add(c.item);
    if (front > 0) zones.add(_Zone(c.item, _frontOf(c.item, front)));
    for (final r in keep) {
      zones.add(_Zone(c.item, r));
    }
    if (need > 0) needs.add(_frontOf(c.item, need));
    if (reach != null) needs.add(reach);
    (put[spot] ??= []).add(c);
  }

  /// The same for good, under an id of its own.
  _Cand _keep(
    Spot spot,
    _Cand c, {
    double front = 0,
    double need = 0,
    List<RectCm> keep = const [],
    RectCm? reach,
  }) {
    final kept = _Cand(c.item.copyWith(id: job.newId()), c.edge, c.along);
    _push(spot, kept, front: front, need: need, keep: keep, reach: reach);
    return kept;
  }

  (int, int, int, Map<Spot, int>) _mark() =>
      (items.length, zones.length, needs.length, {for (final e in put.entries) e.key: e.value.length});

  void _rewind((int, int, int, Map<Spot, int>) m) {
    items.length = m.$1;
    zones.length = m.$2;
    needs.length = m.$3;
    for (final e in put.entries) {
      e.value.length = m.$4[e.key] ?? 0;
    }
  }

  List<PlacedItem> _anchors(Spot? spot) => [for (final c in put[spot] ?? const <_Cand>[]) c.item];

  // Windows ---------------------------------------------------------------

  void _curtains(Want w) {
    for (final o in glazed) {
      final alongY = plan.runsAlongY(o);
      final edge = room.outline.edges.where((e) => _onEdge(o, e)).firstOrNull;
      if (edge == null) continue;
      final width = alongY ? o.rect.d : o.rect.w, centre = alongY ? o.rect.cy : o.rect.cx;
      PlacedItem? hung;
      for (final extra in const [40.0, 20.0, 4.0]) {
        final wanted = math.min(width + extra, edge.to - edge.from);
        // The listed size nearest to the window, then cut to fit it.
        Pick? pick;
        FurnitureType? type;
        for (final p in w.picks) {
          final t = job.type(p);
          if (t != null && (type == null || (t.w - wanted).abs() < (type.w - wanted).abs())) {
            (pick, type) = (p, t);
          }
        }
        if (type == null) return;
        final (lo, hi) = type.range(Measure.w, plan.ceiling);
        final t = type.resized(Measure.w, wanted.clamp(lo, hi).toDouble());
        final s = centre
            .clamp(edge.from + t.w / 2, math.max(edge.from + t.w / 2, edge.to - t.w / 2))
            .toDouble();
        final at = edge.at + edge.inward * t.d / 2;
        final item = _make(pick!, t, alongY ? at : s, alongY ? s : at, PlacementRules.backTo(edge));
        if (_fits(item, loose: true)) {
          hung = item;
          break;
        }
      }
      if (hung != null) _keep(Spot.curtain, _Cand(hung, edge));
    }
  }

  // Bedrooms --------------------------------------------------------------

  double _bedCost(_Cand c, bool single) {
    final l = _sideGap(c.item, -1, max: 70), r = _sideGap(c.item, 1, max: 70);
    final e = c.edge!;
    final byDoor = doors.any((o) => _onEdge(o, e));
    // Only a window over the headboard matters; one beside the bed is fine.
    var window = 0.0;
    for (final o in glazed) {
      if (_onEdge(o, e) && _zoneAt(o, 30).overlaps(c.item.bounds)) {
        window += c.item.type.top > o.sill + kEps ? 1000 : 300;
      }
    }
    if (single) return math.min(l, r) * 3 + (byDoor ? 60 : 0) + window + (l < 45 && r < 45 ? 500 : 0);
    final tight = (l < 45 ? 1 : 0) + (r < 45 ? 1 : 0);
    final offCentre = (c.along - (e.from + e.to) / 2).abs();
    return tight * 250 + (l - r).abs() * 0.5 + offCentre * 0.2 + (byDoor ? 120 : 0) + window;
  }

  void _pushBed(_Cand c, bool single, {bool keep = false}) {
    final i = c.item;
    final sides = [
      for (final sign in const [-1, 1])
        if (_sideGap(i, sign, max: 50) >= 45) sign,
    ];
    (keep ? _keep : _push)(
      single ? Spot.single : Spot.bed,
      c,
      front: single ? 0 : 50,
      keep: [for (final sign in sides) _sideOf(i, sign, single ? 50 : 45)],
      reach: i.bounds.inflate(65),
    );
  }

  /// Beds and the wardrobe are tried together: the best wall for the bed is
  /// no use if it leaves none for the wardrobe.
  void _beds(Want w, Want? storage, Want? desk) {
    final single = w.spot == Spot.single;
    final foot = single ? 30.0 : 50.0;
    ({double cost, List<_Cand> beds, (_Cand, double)? store})? best;
    for (final (n, p) in w.picks.indexed) {
      final t = job.type(p);
      if (t == null) continue;
      List<_Cand> spots() => [
        for (final c in _wallSpots(p, t, step: 10))
          if (_fits(c.item, front: foot)) c,
      ];
      final firsts =
          <(double, int, _Cand)>[for (final (k, c) in spots().indexed) (_bedCost(c, single), k, c)]
              .where((s) => s.$1 < 800)
              .toList()
            ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
      for (final (_, _, first) in firsts.take(40)) {
        final m = _mark();
        _pushBed(first, single);
        final beds = [first];
        var total = n * 150.0;
        // A bunk bed sleeps two.
        final wanted = t.shape == 'bunk_bed' ? 1 : w.count;
        for (var k = 1; single && k < wanted; k++) {
          final more = _best(spots(), (c) => _bedCost(c, true) + _pairCost(first, c));
          if (more == null) {
            total += 300;
            break;
          }
          _pushBed(more.$1, true);
          beds.add(more.$1);
          total += more.$2;
        }
        final store = storage == null ? null : _findStorage(storage);
        if (storage != null) total += store == null ? 3000 : store.$1.$2;
        if (store == null && !_walkable()) total += 2000;
        // A wall left over for the desk is worth a worse place for the rest.
        if (desk != null) {
          if (store != null) _push(Spot.wardrobe, store.$1.$1, front: store.$2, need: 75);
          if (_findDesk(desk) == null) total += 200;
        }
        total += _bedCost(first, single);
        _rewind(m);
        if (best == null || total < best.cost) {
          best = (cost: total, beds: beds, store: store == null ? null : (store.$1.$1, store.$2));
        }
      }
      // The next pick is only worth trying when this one leaves out a bed
      // or the wardrobe.
      if (best != null && best.cost < n * 150 + 300) break;
    }
    if (best == null) return;
    for (final b in best.beds) {
      _pushBed(b, single, keep: true);
    }
    final store = best.store;
    if (store != null) _keep(Spot.wardrobe, store.$1, front: store.$2, need: 75);
  }

  /// Twin beds look best side by side on one wall.
  double _pairCost(_Cand a, _Cand b) =>
      (a.item.quarterTurns == b.item.quarterTurns ? 0 : 80) + (identical(a.edge, b.edge) ? 0 : 40);

  /// The best wall for a piece used from the front, biggest pick first, with
  /// the depth it keeps free before it.
  ((_Cand, double), double)? _findStorage(Want w, {(double, double)? near}) {
    for (final (n, p) in w.picks.indexed) {
      final t = job.type(p);
      if (t == null) continue;
      for (final front in const [60.0, 45.0]) {
        final found = _best(
          _wallSpots(p, t).where((c) => _fits(c.item, front: front)),
          (c) =>
              n * 120 +
              (60 - front) * 2 +
              _corner(c.item) +
              _windowCost(c.item) +
              (near == null ? 0 : 0.8 * _dist(c.item.x, c.item.y, near.$1, near.$2)),
          need: 75,
        );
        if (found != null) return (found, front);
      }
    }
    return null;
  }

  void _storage(Want w, {(double, double)? near}) {
    for (var k = 0; k < w.count; k++) {
      final found = _findStorage(w, near: near);
      if (found == null) return;
      _keep(w.spot, found.$1.$1, front: found.$2, need: 75);
    }
  }

  void _bedside(Want w) {
    var left = w.count;
    for (final bed in [..._anchors(Spot.bed), ..._anchors(Spot.single)]) {
      for (final sign in const [-1, 1]) {
        if (left == 0) return;
        for (final p in w.picks) {
          final t = job.type(p);
          if (t == null) continue;
          // A little forward if a column stands in the corner.
          PlacedItem? spot;
          for (final forward in const <double>[0, 10, 20]) {
            final (x, y) = _from(bed, forward - (bed.type.d - t.d) / 2, sign * (bed.type.w + t.w) / 2);
            final item = _make(p, t, x, y, bed.quarterTurns);
            if (!_fits(item, loose: true, beside: bed) || !_walkable([item])) continue;
            spot = item;
            break;
          }
          if (spot == null) continue;
          _keep(Spot.bedside, _Cand(spot));
          left--;
          break;
        }
      }
    }
  }

  void _desk(Want w) {
    final found = _findDesk(w);
    if (found != null) _keep(Spot.desk, found.$1, front: found.$2);
  }

  (_Cand, double)? _findDesk(Want w) {
    for (final (n, p) in w.picks.indexed) {
      final t = job.type(p);
      if (t == null) continue;
      for (final front in const [70.0, 55.0]) {
        // The chair needs floor that nothing else lays claim to.
        bool seat(_Cand c) => !zones.any((z) => z.rect.overlaps(_frontOf(c.item, 50)));
        final found = _best(_wallSpots(p, t).where((c) => _fits(c.item, front: front) && seat(c)), (c) {
          final light = glazed.isEmpty
              ? 0.0
              : glazed.map((o) => _dist(c.item.x, c.item.y, o.rect.cx, o.rect.cy)).reduce(math.min);
          return n * 100 + 0.5 * light + 0.3 * _corner(c.item) + _windowCost(c.item, low: -20);
        }, need: front + 40);
        if (found != null) return (found.$1, front);
      }
    }
    return null;
  }

  void _chairs(Want w) {
    for (final a in _anchors(w.anchor).take(w.count)) {
      for (final p in w.picks) {
        final t = job.type(p);
        if (t == null) continue;
        final (x, y) = _from(a, (a.type.d + t.d) / 2 + 3);
        final item = _make(p, t, x, y, a.quarterTurns + 2);
        if (!_fits(item, loose: true, beside: a)) continue;
        _keep(Spot.chair, _Cand(item));
        break;
      }
    }
  }

  // Reception -------------------------------------------------------------

  /// The sofa and the TV are one decision: a sofa on one wall, the TV on the
  /// wall it faces. Best by the window and away from the entrance.
  void _seating(Want sofa, Want? tv) {
    final light = glazed.isEmpty ? null : glazed.reduce((a, b) => a.rect.area >= b.rect.area ? a : b);
    final found = <(double, int, _Cand, _Cand?, double)>[];
    for (final (n, p) in sofa.picks.indexed) {
      final t = job.type(p);
      if (t == null) continue;
      for (final c in _wallSpots(p, t, step: 10)) {
        if (!_fits(c.item, front: 40)) continue;
        final base = n * 200 + _windowCost(c.item);
        double zone(double x, double y) =>
            (light == null ? 0 : 0.4 * _dist(x, y, light.rect.cx, light.rect.cy)) -
            (entrance == null ? 0 : 0.25 * _dist(x, y, entrance!.rect.cx, entrance!.rect.cy));
        if (tv == null) {
          found.add((base + zone(c.item.x, c.item.y) + _corner(c.item) * 0.2, found.length, c, null, 0));
          continue;
        }
        for (final (k, tp) in tv.picks.indexed) {
          final tt = job.type(tp);
          if (tt == null) continue;
          final facing = _facing(c, tp, tt);
          if (facing == null) continue;
          final (screen, gap) = facing;
          final cost =
              base +
              k * 60 +
              (gap - 200).abs() * 0.25 +
              (screen.along - c.along).abs() +
              zone((c.item.x + screen.item.x) / 2, (c.item.y + screen.item.y) / 2);
          found.add((cost, found.length, c, screen, gap));
        }
      }
      if (found.isNotEmpty) break;
    }
    found.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    for (final (_, _, c, screen, gap) in found.take(60)) {
      // People come to the seats from the sides.
      final between = (gap > 0 ? _frontOf(c.item, gap) : _frontOf(c.item, 90)).inflate(30);
      if (!_walkable([c.item, ?screen?.item], [between])) continue;
      _seatGap = gap;
      _keep(Spot.sofa, c, front: 35, reach: between);
      if (screen != null) _keep(Spot.tv, screen, front: 30);
      return;
    }
  }

  /// The TV unit on the wall [sofa] looks at, as near to straight ahead as it
  /// fits, and the free depth between the two.
  (_Cand, double)? _facing(_Cand sofa, Pick p, FurnitureType t) {
    final from = sofa.edge!, s = sofa.item;
    (_Cand, double)? best;
    for (final e in room.outline.edges) {
      final ahead = (e.at - from.at) * from.inward > 0;
      if (e.vertical != from.vertical || e.inward == from.inward || !ahead) continue;
      final gap = (e.at - from.at).abs() - s.type.d - t.d;
      if (gap < 110 || gap > 420 || e.to - e.from < t.w) continue;
      final at = e.at + e.inward * t.d / 2;
      for (final shift in const [
        0,
        10,
        -10,
        20,
        -20,
        30,
        -30,
        40,
        -40,
        50,
        -50,
        60,
        -60,
        80,
        -80,
        100,
        -100,
      ]) {
        final along = (sofa.along + shift).clamp(e.from + t.w / 2, e.to - t.w / 2).toDouble();
        final item = _make(p, t, e.vertical ? at : along, e.vertical ? along : at, PlacementRules.backTo(e));
        // Nothing but floor between the two.
        final sight = RectCm(
          math.min(s.x, item.x),
          math.min(s.y, item.y),
          math.max(s.x, item.x),
          math.max(s.y, item.y),
        ).inflate(10);
        if (!room.outline.containsRect(sight) || !_fits(item, front: 40) || _windowCost(item) > 0) continue;
        if (best == null || (along - sofa.along).abs() < (best.$1.along - sofa.along).abs()) {
          best = (_Cand(item, e, along), gap);
        }
        break;
      }
    }
    return best;
  }

  void _coffee(Want w) {
    final sofa = _anchors(Spot.sofa).firstOrNull;
    if (sofa == null) return;
    final gap = _seatGap > 0 ? _seatGap : 160.0;
    for (final p in w.picks) {
      final t = job.type(p);
      if (t == null) continue;
      // Within reach of the sofa, and a way past on the TV's side if the
      // room is deep enough for one.
      for (final clearance in [math.min(45.0, gap - t.d - 47), math.min(45.0, (gap - t.d) / 2)]) {
        if (clearance < 30) continue;
        final (x, y) = _from(sofa, sofa.type.d / 2 + clearance + t.d / 2);
        final item = _make(p, t, x, y, sofa.quarterTurns);
        if (!_fits(item, loose: true, beside: sofa) || !_walkable([item])) continue;
        _keep(Spot.coffee, _Cand(item));
        return;
      }
    }
  }

  /// Extra seats make an L or a U with the sofa; in line with it when the
  /// room has no depth for that.
  void _seats(Want w) {
    final sofa = _anchors(Spot.sofa).firstOrNull;
    if (sofa == null) return;
    final table = _anchors(Spot.coffee).firstOrNull;
    final half = sofa.type.w / 2;
    for (var k = 0; k < w.count; k++) {
      (_Cand, double)? found;
      for (final (n, p) in w.picks.indexed) {
        final t = job.type(p);
        if (t == null) continue;
        final cands = <(_Cand, double)>[];
        for (final sign in const [1, -1]) {
          // Turned to the table, just past the end of the sofa.
          for (final (m, out) in [half + 5, half - 15, half + 25].indexed) {
            if (table != null && out < table.type.w / 2 + 25) continue;
            for (final (j, ahead) in const [8.0, 20.0, 32.0].indexed) {
              final (x, y) = _from(sofa, sofa.type.d / 2 + ahead + t.w / 2, sign * (out + t.d / 2));
              cands.add((_Cand(_make(p, t, x, y, sofa.quarterTurns + (sign > 0 ? 3 : 1))), m * 6.0 + j * 4));
            }
          }
          // Beside the sofa, looking the same way.
          final (x, y) = _from(sofa, (t.d - sofa.type.d) / 2, sign * (half + 8 + t.w / 2));
          cands.add((_Cand(_make(p, t, x, y, sofa.quarterTurns)), 50));
        }
        final costs = {for (final (c, v) in cands) c: v};
        found = _best(
          costs.keys.where((c) => _fits(c.item, front: 30, loose: true, beside: sofa)),
          (c) => n * 40 + costs[c]! - 0.1 * _toDoor(c.item),
        );
        if (found != null) break;
      }
      if (found == null) return;
      _keep(Spot.seat, found.$1);
    }
  }

  /// The point the food comes from: the kitchen door, if the flat has one.
  (double, double)? get _kitchenDoor {
    for (final r in plan.rooms) {
      if (r.type != RoomType.kitchen) continue;
      final door = rules.openingsOf(r).where((o) => o.walkThrough).firstOrNull;
      if (door != null) return (door.rect.cx, door.rect.cy);
    }
    return null;
  }

  void _dining(Want w) {
    final kitchen = _kitchenDoor;
    final seating = _anchors(Spot.sofa).firstOrNull;
    final b = room.outline.bounds;
    for (final p in w.picks) {
      final t = job.type(p);
      if (t == null) continue;
      final cands = <_Cand>[];
      for (var turns = 0; turns < 2; turns++) {
        final hw = (turns == 0 ? t.w : t.d) / 2, hd = (turns == 0 ? t.d : t.w) / 2;
        for (var x = b.x0 + hw; x <= b.x1 - hw + kEps; x += 10) {
          for (var y = b.y0 + hd; y <= b.y1 - hd + kEps; y += 10) {
            final item = _make(p, t, x, y, turns);
            // Room to pull the chairs out.
            final around = item.bounds.inflate(25);
            final crowded = items.any((o) => _low(o) && o.footprint.any(around.overlaps));
            if (!crowded && _fits(item)) cands.add(_Cand(item));
          }
        }
      }
      final found = _best(cands, (c) {
        final i = c.item;
        return (kitchen == null ? 0 : _dist(i.x, i.y, kitchen.$1, kitchen.$2)) -
            (seating == null ? 0 : 0.3 * _dist(i.x, i.y, seating.x, seating.y)) +
            (room.outline.containsRect(i.bounds.inflate(25)) ? 0 : 300);
      }, limit: double.infinity);
      if (found == null) continue;
      _keep(
        Spot.dining,
        found.$1,
        keep: [found.$1.item.bounds.inflate(20)],
        reach: found.$1.item.bounds.inflate(65),
      );
      return;
    }
  }

  void _entrance(Want w) {
    final door = entrance;
    if (door == null) return;
    for (final p in w.picks) {
      final t = job.type(p);
      if (t == null) continue;
      final found = _best(
        _wallSpots(p, t).where((c) => _fits(c.item, front: 40)),
        (c) => _dist(c.item.x, c.item.y, door.rect.cx, door.rect.cy) + _windowCost(c.item),
        limit: 320,
      );
      if (found == null) continue;
      _keep(Spot.entrance, found.$1, front: 30);
      return;
    }
  }

  // Anywhere --------------------------------------------------------------

  /// Small things along the walls: in a corner, or next to what is there.
  void _loose(Want w) {
    final corner = w.spot == Spot.corner;
    final near = _anchors(w.anchor).firstOrNull;
    for (var k = 0; k < w.count; k++) {
      (_Cand, double)? found;
      for (final (n, p) in w.picks.indexed) {
        final t = job.type(p);
        if (t == null) continue;
        found = _best(
          _wallSpots(p, t).where((c) => _fits(c.item) && (!corner || _corner(c.item) < 1)),
          (c) =>
              n * 100 +
              _corner(c.item) +
              _windowCost(c.item) +
              (near == null ? 0 : 0.15 * _dist(c.item.x, c.item.y, near.x, near.y)),
          need: corner ? 0 : 75,
        );
        if (found != null) break;
      }
      if (found == null) return;
      _keep(w.spot, found.$1, front: corner || room.type == RoomType.balcony ? 0 : 40);
    }
  }

  /// Wall-hung things: over the piece they belong to, or in the middle of
  /// the longest free wall.
  void _above(Want w) {
    final anchors = _anchors(w.anchor);
    if (w.anchor != null && anchors.isEmpty) return;
    for (final p in w.picks) {
      var t = job.type(p);
      if (t == null) continue;
      if (anchors.isEmpty) {
        final found = _best(
          _wallSpots(p, t, step: 10).where((c) => _fits(c.item, loose: true)),
          (c) =>
              (c.along - (c.edge!.from + c.edge!.to) / 2).abs() -
              0.2 * (c.edge!.to - c.edge!.from) +
              _windowCost(c.item),
        );
        if (found == null) continue;
        _keep(Spot.above, found.$1);
        return;
      }
      final a = anchors.first;
      if (t.z < a.type.top + 5 && t.measures.contains(Measure.z)) t = t.resized(Measure.z, a.type.top + 15);
      for (final shift in const <double>[0, 15, -15, 30, -30, 45, -45]) {
        final (x, y) = _from(a, -(a.type.d - t.d) / 2, shift);
        final item = _make(p, t, x, y, a.quarterTurns);
        if (!_fits(item, loose: true, anywhere: t.z >= 210)) continue;
        _keep(Spot.above, _Cand(item));
        return;
      }
    }
  }

  void _onTop(Want w) {
    var left = w.count;
    for (final a in _anchors(w.anchor)) {
      if (left == 0) return;
      // One thing per surface is enough.
      if (items.any((i) => i.type.onTop && identical(rules.supportOf(i, items), a))) continue;
      for (final p in w.picks) {
        final t = job.type(p);
        if (t == null || t.w > a.type.w || t.d > a.type.d) continue;
        final item = rules.rest(_make(p, t, a.x, a.y, a.quarterTurns), items);
        if (item.type.z <= 0 || !_fits(item, loose: true, anywhere: true)) continue;
        _keep(Spot.onTop, _Cand(item));
        left--;
        break;
      }
    }
  }

  void _ceiling(Want w) {
    final a = _anchors(w.anchor).firstOrNull;
    for (final p in w.picks) {
      final t = job.type(p);
      if (t == null) continue;
      final item = _make(p, t, a?.x ?? middle.cx, a?.y ?? middle.cy, 0);
      if (!_fits(item, loose: true, anywhere: true)) continue;
      _keep(Spot.ceiling, _Cand(item));
      return;
    }
  }

  void _rug(Want w) {
    final a = _anchors(w.anchor).firstOrNull;
    for (final p in w.picks) {
      final t = job.type(p);
      if (t == null) continue;
      PlacedItem? spot;
      if (a != null) {
        // Out from under the foot of a bed, between the sofa and the TV, or
        // just in front of anything else.
        final forward = switch (w.anchor) {
          Spot.bed => a.type.d / 2 + 45 - t.d / 2,
          Spot.coffee => 0.0,
          _ => a.type.d / 2 + 4 + t.d / 2,
        };
        for (final back in const <double>[0, 10, 20, 30, 40, 60, 80]) {
          for (final side in const <double>[0, 10, -10, 20, -20, 40, -40]) {
            final (x, y) = _from(a, forward - back, side);
            final item = _make(p, t, x, y, a.quarterTurns);
            if (_fits(item)) {
              spot = item;
              break;
            }
          }
          if (spot != null) break;
        }
      } else {
        spot = _openFloor(p, t);
      }
      if (spot == null) continue;
      _keep(Spot.rug, _Cand(spot));
      return;
    }
  }

  /// Where a rug shows most: the emptiest floor, near the middle of the room.
  PlacedItem? _openFloor(Pick p, FurnitureType t) {
    final b = room.outline.bounds;
    final standing = [
      for (final o in items)
        if (_low(o) && o.bounds.overlaps(b)) ...o.footprint,
    ];
    PlacedItem? best;
    var bestCost = double.infinity;
    for (var turns = 0; turns < (t.w == t.d ? 1 : 2); turns++) {
      final hw = (turns == 0 ? t.w : t.d) / 2, hd = (turns == 0 ? t.d : t.w) / 2;
      for (var x = b.x0 + hw; x <= b.x1 - hw + kEps; x += 10) {
        for (var y = b.y0 + hd; y <= b.y1 - hd + kEps; y += 10) {
          final item = _make(p, t, x, y, turns);
          if (rules.roomOf(item) != room) continue;
          var hidden = 0.0;
          for (final r in standing) {
            hidden += r.intersect(item.bounds)?.area ?? 0;
          }
          if (hidden > 0.35 * item.bounds.area) continue;
          final cost = hidden / 50 + 0.3 * _dist(x, y, middle.cx, middle.cy);
          if (cost < bestCost) (best, bestCost) = (item, cost);
        }
      }
    }
    return best;
  }

  // Kitchen and bathroom --------------------------------------------------

  List<_Cand> get _run => [
    for (final s in const [Spot.sink, Spot.counter, Spot.cooker, Spot.fridge, Spot.washer]) ...?put[s],
  ];

  bool _joins(_Cand c, _Cand other) {
    if (!identical(c.edge, other.edge)) return false;
    final a = c.item.bounds, b = other.item.bounds;
    return c.edge!.vertical
        ? (a.y0 - b.y1).abs() < 1 || (a.y1 - b.y0).abs() < 1
        : (a.x0 - b.x1).abs() < 1 || (a.x1 - b.x0).abs() < 1;
  }

  /// Low for a unit that continues a run or starts one in a corner of a
  /// long wall.
  double _runCost(_Cand c) {
    final run = _run;
    if (run.any((o) => _joins(c, o))) return 0;
    final e = c.edge!;
    return (run.isEmpty ? 0 : 120) + _corner(c.item) - 0.1 * (e.to - e.from);
  }

  void _kitchen(Want w) {
    final window = glazed.where((o) => o.kind == OpeningKind.window).firstOrNull;
    for (var k = 0; k < w.count; k++) {
      (_Cand, double)? found;
      var depth = 60.0;
      for (final (n, p) in _picks(w)) {
        final t = job.type(p);
        if (t == null) continue;
        for (final front in const [60.0, 45.0]) {
          found = _best(
            _wallSpots(p, t).where((c) => _fits(c.item, front: front)),
            (c) {
              final i = c.item;
              final base = n * 10 + (60 - front) + _windowCost(i);
              return base +
                  switch (w.spot) {
                    // Under the window if there is one.
                    Spot.sink when window != null =>
                      _onEdge(window, c.edge!)
                          ? (c.along - (c.edge!.vertical ? window.rect.cy : window.rect.cx)).abs()
                          : 200 + _runCost(c),
                    // Not right beside the sink or the fridge, and away from the door.
                    Spot.cooker =>
                      _runCost(c) +
                          ([...?put[Spot.sink], ...?put[Spot.fridge]].any((o) => _joins(c, o)) ? 80 : 0) +
                          _windowCost(i, low: 150) -
                          0.1 * _toDoor(i),
                    // At the end of a run, handy from the door.
                    Spot.fridge =>
                      (_run.any((o) => _joins(c, o)) || _corner(i) < 1 ? 0 : 100 + _corner(i)) +
                          (_run.any((o) => identical(o.edge, c.edge)) ? 0 : 15) +
                          0.3 * _toDoor(i),
                    _ => _runCost(c),
                  };
            },
            limit: w.spot == Spot.counter && _run.isNotEmpty ? 100 : 800,
            need: 75,
          );
          if (found != null) {
            depth = front;
            break;
          }
        }
        if (found != null) break;
      }
      if (found == null) return;
      _keep(w.spot, found.$1, front: depth, need: 75);
    }
  }

  /// Wall units sit exactly over the counters, not across the window.
  void _uppers(Want w) {
    var left = w.count;
    for (final under in [...?put[Spot.counter], ...?put[Spot.sink], ...?put[Spot.washer]]) {
      if (left == 0) return;
      final a = under.item;
      for (final p in w.picks) {
        final listed = job.type(p);
        if (listed == null) continue;
        final (lo, hi) = listed.range(Measure.w, plan.ceiling);
        final t = a.type.w >= lo && a.type.w <= hi ? listed.resized(Measure.w, a.type.w) : listed;
        if (t.w > a.type.w + kEps) continue;
        final (x, y) = _from(a, -(a.type.d - t.d) / 2);
        final item = _make(p, t, x, y, a.quarterTurns);
        if (_windowCost(item) > 0 || !_fits(item, loose: true)) continue;
        _keep(Spot.upper, _Cand(item, under.edge, under.along));
        left--;
        break;
      }
    }
  }

  /// The picks of [w] with their rank, in the order to try them.
  Iterable<(int, Pick)> _picks(Want w) => _compact ? w.picks.reversed.indexed : w.picks.indexed;

  void _fixture(Want w) {
    for (final (n, p) in _picks(w)) {
      final t = job.type(p);
      if (t == null) continue;
      for (final front in const [55.0, 45.0]) {
        final shower = _anchors(Spot.shower).firstOrNull;
        final found = _best(_wallSpots(p, t).where((c) => _fits(c.item, front: front)), (c) {
          final i = c.item;
          final base = n * 100 + (55 - front) + _windowCost(i);
          return base +
              switch (w.spot) {
                // In the far corner.
                Spot.shower => _corner(i) * 5 - 0.2 * _toDoor(i),
                // Nearest the door.
                Spot.basin => _toDoor(i),
                // With elbow room, towards the shower.
                _ =>
                  (_corner(i) < 15 ? 150 : 0) +
                      (shower == null ? 0 : 0.3 * _dist(i.x, i.y, shower.x, shower.y)),
              };
        }, need: 75);
        if (found == null) continue;
        final i = found.$1.item;
        _keep(
          w.spot,
          found.$1,
          front: front,
          need: 75,
          keep: [
            if (w.spot == Spot.toilet) ...[_sideOf(i, -1, 15), _sideOf(i, 1, 15)],
          ],
        );
        return;
      }
    }
  }
}

/// The floor of a room in 5 cm cells, to tell where someone can still walk.
class _Grid {
  _Grid(Room room, ApartmentPlan plan)
    : x0 = room.outline.bounds.x0,
      y0 = room.outline.bounds.y0,
      nx = (room.outline.bounds.w / cell).ceil(),
      ny = (room.outline.bounds.d / cell).ceil() {
    _walls = Uint8List(nx * ny);
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        final x = x0 + (i + 0.5) * cell, y = y0 + (j + 0.5) * cell;
        if (!room.outline.rects.any((r) => r.contains(x, y))) _walls[j * nx + i] = 1;
      }
    }
    for (final c in plan.columns) {
      _fill(_walls, c.rect);
    }
  }

  static const double cell = 5;

  /// A person needs a square of this many cells each way from their middle.
  static const int reach = 4;

  final double x0, y0;
  final int nx, ny;
  late final Uint8List _walls;

  (int, int, int, int) _cells(RectCm r) => (
    math.max(0, ((r.x0 - x0) / cell - 0.5).ceil()),
    math.max(0, ((r.y0 - y0) / cell - 0.5).ceil()),
    math.min(nx - 1, ((r.x1 - x0) / cell - 0.5).floor()),
    math.min(ny - 1, ((r.y1 - y0) / cell - 0.5).floor()),
  );

  void _fill(Uint8List cells, RectCm r) {
    // Touching is not standing on it.
    final (i0, j0, i1, j1) = _cells(r.inflate(-kEps));
    for (var j = j0; j <= j1; j++) {
      for (var i = i0; i <= i1; i++) {
        cells[j * nx + i] = 1;
      }
    }
  }

  /// The cells someone can stand on having come in through one of [gates],
  /// with [blocks] on the floor.
  Uint8List reached(List<RectCm> blocks, List<RectCm> gates) {
    final taken = Uint8List.fromList(_walls);
    for (final r in blocks) {
      _fill(taken, r);
    }
    final sum = Int32List((nx + 1) * (ny + 1));
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        sum[(j + 1) * (nx + 1) + i + 1] =
            taken[j * nx + i] +
            sum[j * (nx + 1) + i + 1] +
            sum[(j + 1) * (nx + 1) + i] -
            sum[j * (nx + 1) + i];
      }
    }
    bool free(int i, int j) {
      final a = i - reach, b = j - reach, c = i + reach + 1, d = j + reach + 1;
      if (a < 0 || b < 0 || c > nx || d > ny) return false;
      return sum[d * (nx + 1) + c] - sum[b * (nx + 1) + c] - sum[d * (nx + 1) + a] + sum[b * (nx + 1) + a] ==
          0;
    }

    final out = Uint8List(nx * ny);
    final queue = <int>[];
    for (final g in gates) {
      final (i0, j0, i1, j1) = _cells(g);
      for (var j = j0; j <= j1 && queue.isEmpty; j++) {
        for (var i = i0; i <= i1; i++) {
          if (free(i, j)) {
            out[j * nx + i] = 1;
            queue.add(j * nx + i);
            break;
          }
        }
      }
      if (queue.isNotEmpty) break;
    }
    for (var n = 0; n < queue.length; n++) {
      final i = queue[n] % nx, j = queue[n] ~/ nx;
      for (final (di, dj) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final a = i + di, b = j + dj;
        if (a < 0 || b < 0 || a >= nx || b >= ny || out[b * nx + a] == 1 || !free(a, b)) continue;
        out[b * nx + a] = 1;
        queue.add(b * nx + a);
      }
    }
    return out;
  }

  bool touches(Uint8List reached, RectCm r) {
    final (i0, j0, i1, j1) = _cells(r.inflate(cell / 2));
    for (var j = j0; j <= j1; j++) {
      for (var i = i0; i <= i1; i++) {
        if (reached[j * nx + i] == 1) return true;
      }
    }
    return false;
  }
}
