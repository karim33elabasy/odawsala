import 'geometry.dart';
import 'plan.dart';
import 'shapes.dart';

int parseHex(String hex) => 0xFF000000 | int.parse(hex.substring(1), radix: 16);

String toHex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class FurnitureCategory {
  const FurnitureCategory(this.id, this.nameAr);
  final String id, nameAr;
}

class FurnitureType {
  FurnitureType({
    required this.id,
    required this.nameAr,
    required this.categoryId,
    required this.shape,
    required this.w,
    required this.d,
    required this.h,
    required this.z,
    required this.color,
    required this.rooms,
  });

  factory FurnitureType.fromJson(Map<String, dynamic> j) {
    final shape = j['shape'] as String;
    if (!shapeBuilders.containsKey(shape)) throw FormatException('Unknown shape: $shape');
    double n(String k) => (j[k] as num? ?? 0).toDouble();
    return FurnitureType(
      id: j['id'] as String,
      nameAr: j['name_ar'] as String,
      categoryId: j['category'] as String,
      shape: shape,
      w: n('w'),
      d: n('d'),
      h: n('h'),
      z: n('z'),
      color: parseHex(j['color'] as String),
      rooms: [for (final r in j['rooms'] as List) RoomType.values.byName(r as String)],
    );
  }

  final String id, nameAr, categoryId, shape;

  /// Size in cm; [z] is the height of the underside above the floor.
  final double w, d, h, z;
  final int color;

  /// Where the piece usually goes, best first. A hint, not a restriction.
  final List<RoomType> rooms;

  double get top => z + h;
  bool get isRug => shape == 'rug';

  late final List<ShapePart> parts = shapeBuilders[shape]!(w, d, h);

  /// Floor area the piece really occupies, centred on the origin.
  late final List<RectCm> footprint = switch (shape) {
    'corner_sofa_left' || 'corner_sofa_right' => [
      RectCm(-w / 2, d / 2 - cornerSofaDepth, w / 2, d / 2),
      shape == 'corner_sofa_left'
          ? RectCm(-w / 2, -d / 2, -w / 2 + cornerSofaDepth, d / 2 - cornerSofaDepth)
          : RectCm(w / 2 - cornerSofaDepth, -d / 2, w / 2, d / 2 - cornerSofaDepth),
    ],
    _ => [RectCm.centered(0, 0, w, d)],
  };
}

class Catalog {
  Catalog(this.categories, Iterable<FurnitureType> types) : _byId = {for (final t in types) t.id: t};

  factory Catalog.fromJson(Map<String, dynamic> j) => Catalog(
    [for (final c in j['categories'] as List) FurnitureCategory(c['id'] as String, c['name_ar'] as String)],
    [for (final i in j['items'] as List) FurnitureType.fromJson(i as Map<String, dynamic>)],
  );

  final List<FurnitureCategory> categories;
  final Map<String, FurnitureType> _byId;

  Iterable<FurnitureType> get all => _byId.values;
  FurnitureType? find(String id) => _byId[id];
  List<FurnitureType> inCategory(String id) => [
    for (final t in all)
      if (t.categoryId == id) t,
  ];
}
