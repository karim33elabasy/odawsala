import 'catalog.dart';
import 'doors.dart';
import 'floors.dart';
import 'geometry.dart';
import 'plan.dart';
import 'shapes.dart';

class PlacedItem {
  PlacedItem({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.quarterTurns = 0,
    this.color,
    this.material,
    this.accents = const {},
  });

  final String id;

  /// Carries the size and design the user chose.
  final FurnitureType type;

  /// Centre of the piece in plan space, cm.
  final double x, y;

  /// Counter-clockwise on the plan. At 0 the back faces +y.
  final int quarterTurns;
  final int? color;

  /// Replaces the material of the main surface.
  final Finish? material;

  /// Colours of the other surfaces.
  final Map<Finish, int> accents;

  int get effectiveColor => color ?? type.design.color ?? type.color;

  Finish finishOf(ShapePart p) => p.finish.tinted && type.materials.contains(material) ? material! : p.finish;

  int colorOf(ShapePart p) => p.finish.tinted ? effectiveColor : accents[p.finish] ?? p.finish.argb;

  /// Whether [other] looks the same wherever it stands.
  bool looksLike(PlacedItem other) =>
      type.id == other.type.id &&
      type.design == other.type.design &&
      type.w == other.type.w &&
      type.d == other.type.d &&
      type.h == other.type.h &&
      type.options.entries.every((e) => other.type.options[e.key] == e.value) &&
      effectiveColor == other.effectiveColor &&
      material == other.material &&
      accents.length == other.accents.length &&
      accents.entries.every((e) => other.accents[e.key] == e.value);

  late final List<RectCm> footprint = [for (final r in type.footprint) r.rotated(quarterTurns).shift(x, y)];
  late final RectCm bounds = footprint.reduce((a, b) => a.union(b));

  PlacedItem copyWith({
    String? id,
    FurnitureType? type,
    double? x,
    double? y,
    int? quarterTurns,
    int? color,
    Finish? material,
    Map<Finish, int>? accents,
  }) => PlacedItem(
    id: id ?? this.id,
    type: type ?? this.type,
    x: x ?? this.x,
    y: y ?? this.y,
    quarterTurns: (quarterTurns ?? this.quarterTurns) % 4,
    color: color ?? this.color,
    material: material ?? this.material,
    accents: accents ?? this.accents,
  );

  /// The same piece as it comes in the catalogue.
  PlacedItem reset() => PlacedItem(id: id, type: type.base, x: x, y: y, quarterTurns: quarterTurns);

  /// The mirror image of this piece in a flat mirrored by [by] within
  /// [within]. A piece with a side, like the L-shaped sofa, gets the other one.
  PlacedItem flipped(PlanFlip by, RectCm within) {
    if (by.isNone) return this;
    final at = by.point(x, y, within);
    final side = by.x == by.y
        ? null
        : type.optionList.where((o) => o.id == 'side' && !o.isLength).firstOrNull;
    return PlacedItem(
      id: id,
      type: side == null
          ? type
          : type.withOption(side, side.first + (type.options[side.id] == side.first ? 1 : 0)),
      x: at.x,
      y: at.y,
      // Mirroring one axis reverses the turn; mirroring y also turns the back round.
      quarterTurns: ((by.x == by.y ? quarterTurns : -quarterTurns) + (by.y ? 2 : 0)) % 4,
      color: color,
      material: material,
      accents: accents,
    );
  }

  bool get customised => type.customised || color != null || material != null || accents.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.id,
    'x': x,
    'y': y,
    'turns': quarterTurns,
    if (color != null) 'color': toHex(color!),
    if (type.customised) 'custom': type.toJson(),
    if (material != null) 'material': material!.name,
    if (accents.isNotEmpty) 'accents': {for (final e in accents.entries) e.key.name: toHex(e.value)},
  };

  static PlacedItem? fromJson(Map<String, dynamic> j, Catalog catalog) {
    final type = catalog.find(j['type'] as String);
    if (type == null) return null;
    final finishes = Finish.values.asNameMap();
    return PlacedItem(
      id: j['id'] as String,
      type: type.customisedBy(j['custom'] as Map<String, dynamic>? ?? const {}),
      x: (j['x'] as num).toDouble(),
      y: (j['y'] as num).toDouble(),
      quarterTurns: j['turns'] as int,
      color: j['color'] == null ? null : parseHex(j['color'] as String),
      material: finishes[j['material']],
      accents: {
        for (final e in (j['accents'] as Map<String, dynamic>? ?? const {}).entries)
          ?finishes[e.key]: parseHex(e.value as String),
      },
    );
  }
}

/// What the user made of one plan. Immutable, so undo is a list of these.
class Design {
  const Design({
    required this.planId,
    this.items = const [],
    this.wallColors = const {},
    this.floors = const {},
    this.doors = const {},
    this.flip = PlanFlip.none,
  });

  static const int defaultWallColor = 0xFFF2EDE3;

  final String planId;
  final List<PlacedItem> items;
  final Map<String, int> wallColors;
  final Map<String, Floor> floors;

  /// Doors whose swing the user set, by opening id.
  final Map<String, DoorSwing> doors;

  /// The orientation of the flat the pieces stand in: their coordinates are
  /// those of `plan.flipped(flip)`.
  final PlanFlip flip;

  /// This design in a flat of orientation [to]: pieces, and the doors the user
  /// set, become mirror images. Colours and floors go by room and stay.
  /// [plan] is the design's plan in any orientation.
  Design flippedTo(PlanFlip to, ApartmentPlan plan) {
    final by = flip.to(to);
    if (by.isNone) return this;
    final walls = {for (final o in plan.openings) o.id: plan.runsAlongY(o)};
    return Design(
      planId: planId,
      items: [for (final i in items) i.flipped(by, plan.bounds)],
      wallColors: wallColors,
      floors: floors,
      doors: {for (final e in doors.entries) e.key: e.value.flipped(by, walls[e.key] ?? false)},
      flip: to,
    );
  }

  int wallColor(String roomId) => wallColors[roomId] ?? defaultWallColor;
  Floor floorOf(Room room) => floors[room.id] ?? Floor.defaultFor(room.type);
  DoorSwing swingOf(ApartmentPlan plan, Opening door) => doors[door.id] ?? DoorSwing.assumed(plan, door);

  Design copyWith({
    List<PlacedItem>? items,
    Map<String, int>? wallColors,
    Map<String, Floor>? floors,
    Map<String, DoorSwing>? doors,
  }) => Design(
    planId: planId,
    items: items ?? this.items,
    wallColors: wallColors ?? this.wallColors,
    floors: floors ?? this.floors,
    doors: doors ?? this.doors,
    flip: flip,
  );

  Map<String, dynamic> toJson() => {
    'schema': 'oda-w-sala-design/1',
    'plan': planId,
    if (!flip.isNone) 'flip': flip.toJson(),
    'walls': {for (final e in wallColors.entries) e.key: toHex(e.value)},
    'floors': {for (final e in floors.entries) e.key: e.value.toJson()},
    'doors': {for (final e in doors.entries) e.key: e.value.toJson()},
    'items': [for (final i in items) i.toJson()],
  };

  /// Pieces that are no longer in the catalogue are dropped.
  factory Design.fromJson(Map<String, dynamic> j, Catalog catalog) {
    if (j['schema'] != 'oda-w-sala-design/1') throw FormatException('Unknown design: ${j['schema']}');
    return Design(
      planId: j['plan'] as String,
      flip: PlanFlip.fromJson(j['flip'] as Map<String, dynamic>?),
      wallColors: {
        for (final e in (j['walls'] as Map<String, dynamic>).entries) e.key: parseHex(e.value as String),
      },
      floors: {
        for (final e in (j['floors'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: Floor.fromJson(e.value as Map<String, dynamic>),
      },
      doors: {
        for (final e in (j['doors'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: DoorSwing.fromJson(e.value as Map<String, dynamic>),
      },
      items: [for (final i in j['items'] as List) ?PlacedItem.fromJson(i as Map<String, dynamic>, catalog)],
    );
  }
}
