import 'catalog.dart';
import 'geometry.dart';

class PlacedItem {
  PlacedItem({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.quarterTurns = 0,
    this.color,
  });

  final String id;
  final FurnitureType type;

  /// Centre of the piece in plan space, cm.
  final double x, y;

  /// Counter-clockwise on the plan. At 0 the back faces +y.
  final int quarterTurns;
  final int? color;

  int get effectiveColor => color ?? type.color;

  late final List<RectCm> footprint = [for (final r in type.footprint) r.rotated(quarterTurns).shift(x, y)];
  late final RectCm bounds = footprint.reduce((a, b) => a.union(b));

  PlacedItem copyWith({String? id, double? x, double? y, int? quarterTurns, int? color}) => PlacedItem(
    id: id ?? this.id,
    type: type,
    x: x ?? this.x,
    y: y ?? this.y,
    quarterTurns: (quarterTurns ?? this.quarterTurns) % 4,
    color: color ?? this.color,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.id,
    'x': x,
    'y': y,
    'turns': quarterTurns,
    if (color != null) 'color': toHex(color!),
  };
}

/// What the user made of one plan. Immutable, so undo is a list of these.
class Design {
  const Design({required this.planId, this.items = const [], this.wallColors = const {}});

  static const int defaultWallColor = 0xFFF2EDE3;

  final String planId;
  final List<PlacedItem> items;
  final Map<String, int> wallColors;

  int wallColor(String roomId) => wallColors[roomId] ?? defaultWallColor;

  Design copyWith({List<PlacedItem>? items, Map<String, int>? wallColors}) =>
      Design(planId: planId, items: items ?? this.items, wallColors: wallColors ?? this.wallColors);

  Map<String, dynamic> toJson() => {
    'schema': 'oda-w-sala-design/1',
    'plan': planId,
    'walls': {for (final e in wallColors.entries) e.key: toHex(e.value)},
    'items': [for (final i in items) i.toJson()],
  };

  /// Pieces that are no longer in the catalogue are dropped.
  factory Design.fromJson(Map<String, dynamic> j, Catalog catalog) {
    if (j['schema'] != 'oda-w-sala-design/1') throw FormatException('Unknown design: ${j['schema']}');
    return Design(
      planId: j['plan'] as String,
      wallColors: {
        for (final e in (j['walls'] as Map<String, dynamic>).entries) e.key: parseHex(e.value as String),
      },
      items: [
        for (final i in j['items'] as List)
          if (catalog.find(i['type'] as String) case final type?)
            PlacedItem(
              id: i['id'] as String,
              type: type,
              x: (i['x'] as num).toDouble(),
              y: (i['y'] as num).toDouble(),
              quarterTurns: i['turns'] as int,
              color: i['color'] == null ? null : parseHex(i['color'] as String),
            ),
      ],
    );
  }
}
