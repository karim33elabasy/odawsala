import 'catalog.dart';
import 'plan.dart';

/// What a floor is made of. The names are shared with Unity's Materials.
enum FloorKind {
  tile('سيراميك ٦٠×٦٠', 0xFFDDD2BF),
  smallTile('سيراميك ٣٠×٣٠', 0xFFCBD3D2),
  marbleTile('رخام', 0xFFEDE9E2),
  planks('باركيه ألواح', 0xFFC79F72),
  herringbone('باركيه سبعات', 0xFFB98A5C),
  terrazzo('موزايكو', 0xFFD9D3C8),
  checker('شطرنج', 0xFFEDEAE3),
  cement('بلاط بلدي منقوش', 0xFFCFC3AE),
  concrete('أسمنتي', 0xFFA9A9A5),
  carpet('موكيت', 0xFF9C8F80);

  const FloorKind(this.nameAr, this.color);
  final String nameAr;

  /// The shade it starts with.
  final int color;
}

class Floor {
  const Floor(this.kind, this.color);

  factory Floor.fromJson(Map<String, dynamic> j) =>
      Floor(FloorKind.values.byName(j['kind'] as String), parseHex(j['color'] as String));

  /// How a room looks until the user picks a floor.
  factory Floor.defaultFor(RoomType type) => switch (type) {
    RoomType.bedroom => const Floor(FloorKind.planks, 0xFFC79F72),
    RoomType.kitchen || RoomType.bathroom || RoomType.utility => const Floor(FloorKind.smallTile, 0xFFCBD3D2),
    RoomType.shaft => const Floor(FloorKind.concrete, 0xFF7C8381),
    _ => const Floor(FloorKind.tile, 0xFFDDD2BF),
  };

  final FloorKind kind;
  final int color;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'color': toHex(color)};

  @override
  bool operator ==(Object other) => other is Floor && other.kind == kind && other.color == color;

  @override
  int get hashCode => Object.hash(kind, color);
}
