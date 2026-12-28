import 'geometry.dart';

enum PartKind { box, cylinder, ellipsoid }

/// Surface of a part. [main] takes the colour the user picks for the item.
enum Finish {
  main(0xFF9A8F80),
  soft(0xFFF3EEE4),
  wood(0xFF8A5A36),
  darkWood(0xFF5A3A25),
  gold(0xFFC59A3D),
  metal(0xFFB9BEC2),
  dark(0xFF26282B),
  white(0xFFF6F6F3),
  glass(0xFFB9D7E0),
  leaf(0xFF4F7F45),
  lamp(0xFFFFE7B0);

  const Finish(this.argb);
  final int argb;
}

/// One primitive of a furniture piece, in cm, relative to the item's centre.
/// The item's back is towards +y and its front towards -y.
class ShapePart {
  const ShapePart(this.kind, this.cx, this.cy, this.z, this.w, this.d, this.h, this.finish, [this.bevel = 0]);

  final PartKind kind;
  final double cx, cy, z, w, d, h;
  final Finish finish;
  final double bevel;

  RectCm get rect => RectCm.centered(cx, cy, w, d);
}

typedef ShapeBuilder = List<ShapePart> Function(double w, double d, double h);

ShapePart _box(double cx, double cy, double z, double w, double d, double h, Finish f, [double bevel = 1]) =>
    ShapePart(PartKind.box, cx, cy, z, w, d, h, f, bevel);

ShapePart _cyl(double cx, double cy, double z, double dia, double h, Finish f) =>
    ShapePart(PartKind.cylinder, cx, cy, z, dia, dia, h, f);

ShapePart _ell(double cx, double cy, double z, double w, double d, double h, Finish f) =>
    ShapePart(PartKind.ellipsoid, cx, cy, z, w, d, h, f);

List<ShapePart> _legs(double w, double d, double h, Finish f, {double t = 5, double inset = 3}) => [
  for (final sx in const [-1, 1])
    for (final sy in const [-1, 1])
      _box(sx * (w / 2 - inset - t / 2), sy * (d / 2 - inset - t / 2), 0, t, t, h, f, 0.5),
];

/// [n] equal fronts side by side on the -y face, each with a handle.
List<ShapePart> _fronts(double w, double d, double z, double h, int n, Finish f, {bool drawers = false}) {
  final each = w / n;
  return [
    for (var i = 0; i < n; i++) ...[
      _box(-w / 2 + each * (i + 0.5), -d / 2 + 1, z, each - 1, 2, h - 1, f, 0.6),
      if (drawers)
        _box(-w / 2 + each * (i + 0.5), -d / 2 + 0.2, z + h * 0.6, each * 0.35, 1, 1.4, Finish.metal, 0)
      else
        _box(
          -w / 2 + each * (i + (i.isEven ? 0.86 : 0.14)),
          -d / 2 + 0.2,
          z + h * 0.42,
          1.4,
          1,
          h * 0.16,
          Finish.metal,
          0,
        ),
    ],
  ];
}

List<ShapePart> _seating(double w, double d, double h, {required Finish frame, double arm = 18}) {
  final seats = ((w - 2 * arm) / 62).round().clamp(1, 4);
  final each = (w - 2 * arm) / seats;
  return [
    ..._legs(w, d, 10, frame, t: 5, inset: 5),
    _box(0, 0, 8, w, d, 18, Finish.main, 4),
    _box(0, d / 2 - 11, 20, w - 4, 22, h - 20, Finish.main, 7),
    for (final s in const [-1, 1]) _box(s * (w / 2 - arm / 2), -3, 18, arm, d - 6, 42, Finish.main, 6),
    for (var i = 0; i < seats; i++) ...[
      _box(-w / 2 + arm + each * (i + 0.5), -9, 25, each - 1, d - 26, 18, Finish.main, 5),
      _box(-w / 2 + arm + each * (i + 0.5), d / 2 - 28, 42, each - 5, 15, 36, Finish.main, 6),
    ],
    _box(-w / 2 + arm + 16, d / 2 - 38, 43, 32, 12, 30, Finish.soft, 5),
  ];
}

List<ShapePart> _gilded(double w, double d, double h) => [
  ..._legs(w, d, 24, Finish.gold, t: 6, inset: 2),
  _box(0, 0, 22, w, d, 8, Finish.gold, 3),
  _box(0, -3, 29, w - 14, d - 14, 14, Finish.main, 5),
  _box(0, d / 2 - 5, 30, w - 6, 8, h - 36, Finish.gold, 3),
  _box(0, d / 2 - 9, 44, w - 18, 8, h - 58, Finish.main, 3),
  _ell(0, d / 2 - 5, h - 14, w * 0.4, 8, 14, Finish.gold),
  for (final s in const [-1, 1]) ...[
    _box(s * (w / 2 - 4), -4, 56, 7, d - 14, 6, Finish.gold, 2.5),
    _box(s * (w / 2 - 4), -d / 2 + 10, 28, 6, 6, 30, Finish.gold, 2),
  ],
];

List<ShapePart> _cornerSofa(double w, double d, double h, int side) {
  const depth = cornerSofaDepth;
  final x = side * (w / 2 - depth / 2);
  final backY = d / 2 - depth / 2;
  final seat = (w - depth - 16) / 2;
  final retSeat = (d - depth - 14) / 2;
  return [
    _box(0, backY, 6, w, depth, 20, Finish.main, 4),
    _box(x, -depth / 2, 6, depth, d - depth, 20, Finish.main, 4),
    _box(0, d / 2 - 11, 20, w - 2, 22, h - 20, Finish.main, 7),
    _box(side * (w / 2 - 11), 0, 20, 22, d - 2, h - 20, Finish.main, 7),
    _box(-side * (w / 2 - 8), backY, 20, 16, depth - 2, 38, Finish.main, 6),
    _box(x, -d / 2 + 7, 20, depth - 2, 14, 38, Finish.main, 6),
    _box(side * (w / 2 - 22 - 33), d / 2 - 22 - 33, 25, 66, 66, 18, Finish.main, 5),
    for (var i = 0; i < 2; i++) ...[
      _box(-side * (w / 2 - 16 - seat * (i + 0.5)), backY - 9, 25, seat - 1, depth - 24, 18, Finish.main, 5),
      _box(x - side * 9, -d / 2 + 14 + retSeat * (i + 0.5), 25, depth - 24, retSeat - 1, 18, Finish.main, 5),
    ],
    _box(-side * (w / 2 - 40), d / 2 - 32, 43, 40, 13, 34, Finish.soft, 5),
    _box(side * (w / 2 - 32), -d / 2 + 38, 43, 13, 40, 34, Finish.soft, 5),
  ];
}

const double cornerSofaDepth = 88;

List<ShapePart> _bed(double w, double d, double h) {
  final pillows = w >= 140 ? 2 : 1;
  final each = w / pillows;
  return [
    _box(0, d / 2 - 4, 0, w, 8, h, Finish.wood, 2),
    _box(0, -4, 6, w, d - 8, 24, Finish.wood, 2),
    _box(0, -4, 28, w - 5, d - 12, 20, Finish.white, 6),
    _box(0, -d * 0.14, 33, w - 1, d * 0.66, 18, Finish.main, 7),
    for (var i = 0; i < pillows; i++)
      _box(-w / 2 + each * (i + 0.5), d / 2 - 30, 45, each * 0.78, 38, 14, Finish.soft, 6),
  ];
}

List<ShapePart> _bunk(double w, double d, double h) => [
  for (final sx in const [-1, 1])
    for (final sy in const [-1, 1]) _box(sx * (w / 2 - 3), sy * (d / 2 - 3), 0, 6, 6, h, Finish.wood, 1),
  for (final z in [25.0, h - 50]) ...[
    _box(0, 0, z, w, d, 10, Finish.wood, 1),
    _box(0, 0, z + 9, w - 8, d - 8, 14, Finish.white, 4),
    _box(0, -d * 0.12, z + 12, w - 6, d * 0.62, 14, Finish.main, 5),
    _box(0, d / 2 - 26, z + 21, w * 0.7, 32, 10, Finish.soft, 4),
  ],
  _box(-w / 2 + 2, 10, h - 20, 3, d * 0.7, 5, Finish.wood, 0.5),
  _box(w / 2 - 2, 10, h - 20, 3, d * 0.7, 5, Finish.wood, 0.5),
  for (var i = 0; i < 4; i++) _box(w / 2 - 2, -d / 2 + 24, 38.0 + i * 24, 4, 34, 3, Finish.wood, 0.5),
];

List<ShapePart> _cabinet(double w, double d, double h, int doors) => [
  _box(0, 1, 0, w - 2, d - 6, 8, Finish.darkWood, 0),
  _box(0, 1, 7, w, d - 2, h - 7, Finish.main, 1),
  ..._fronts(w, d, 9, h - 12, doors, Finish.main),
];

List<ShapePart> _drawers(double w, double d, double h, int rows, Finish f) => [
  _box(0, 1, 5, w, d - 2, h - 5, f, 1.2),
  ..._legs(w, d, 6, Finish.darkWood, t: 4, inset: 2),
  for (var i = 0; i < rows; i++)
    ..._fronts(w - 3, d, 7 + (h - 10) / rows * i, (h - 10) / rows, 1, f, drawers: true),
];

List<ShapePart> _chair(double cx, double cy, int facing, {Finish seat = Finish.main}) {
  // facing: quarter turns; the back rest is on +y before rotation.
  final parts = [
    ..._legs(42, 42, 44, Finish.wood, t: 4, inset: 0),
    _box(0, 0, 43, 43, 43, 6, seat, 2),
    _box(0, 19, 48, 41, 4, 44, Finish.wood, 1.5),
  ];
  return [
    for (final p in parts)
      () {
        final r = p.rect.rotated(facing).shift(cx, cy);
        return ShapePart(p.kind, r.cx, r.cy, p.z, r.w, r.d, p.h, p.finish, p.bevel);
      }(),
  ];
}

List<ShapePart> _dining(double w, double d, double h) {
  // Chairs are partly tucked under the top, 25 cm sticking out on each side.
  const out = 25.0;
  final ends = w >= 190;
  final tw = ends ? w - 2 * out : w, td = d - 2 * out;
  final perSide = (tw / 62).floor().clamp(1, 4);
  return [
    ..._legs(tw, td, h - 4, Finish.wood, t: 7, inset: 4),
    _box(0, 0, h - 5, tw, td, 5, Finish.wood, 1.5),
    for (var i = 0; i < perSide; i++) ...[
      ..._chair(-tw / 2 + tw / perSide * (i + 0.5), d / 2 - 22, 0),
      ..._chair(-tw / 2 + tw / perSide * (i + 0.5), -d / 2 + 22, 2),
    ],
    if (ends) ...[..._chair(-w / 2 + 22, 0, 1), ..._chair(w / 2 - 22, 0, 3)],
    _cyl(0, 0, h, 22, 6, Finish.white),
    _ell(0, 0, h + 3, 18, 18, 12, Finish.leaf),
  ];
}

List<ShapePart> _counter(double w, double d, double h, int doors) => [
  _box(0, 3, 0, w, d - 10, 10, Finish.dark, 0),
  _box(0, 1.5, 9, w, d - 5, h - 13, Finish.main, 0.5),
  ..._fronts(w, d - 2, 11, h - 17, doors, Finish.main),
  _box(0, 0, h - 4, w, d, 4, Finish.soft, 0.8),
];

List<ShapePart> _washer(double w, double d, double h) => [
  _box(0, 0, 0, w, d - 3, h, Finish.main, 2),
  _box(0, -d / 2 + 1.5, h - 13, w - 4, 2, 10, Finish.soft, 0.5),
  // Round door drawn as a stack: a dark drum window in a metal ring.
  _ell(0, -d / 2 + 2.5, h * 0.24, w * 0.66, 5, w * 0.66, Finish.metal),
  _ell(0, -d / 2 + 2, h * 0.24 + w * 0.08, w * 0.5, 4.5, w * 0.5, Finish.dark),
];

/// Builders by shape name. The names are what catalog.json refers to.
final Map<String, ShapeBuilder> shapeBuilders = {
  'sofa': (w, d, h) => _seating(w, d, h, frame: Finish.darkWood),
  'gilded_seat': _gilded,
  'corner_sofa_left': (w, d, h) => _cornerSofa(w, d, h, -1),
  'corner_sofa_right': (w, d, h) => _cornerSofa(w, d, h, 1),
  'table': (w, d, h) => [..._legs(w, d, h - 3, Finish.wood), _box(0, 0, h - 4, w, d, 4, Finish.main, 1.5)],
  'round_table': (w, d, h) => [
    _cyl(0, 0, 0, w * 0.5, 3, Finish.metal),
    _cyl(0, 0, 2, 6, h - 4, Finish.metal),
    _cyl(0, 0, h - 3, w, 3, Finish.main),
  ],
  'dining_set': _dining,
  'chair': (w, d, h) => _chair(0, 0, 0),
  'tv_unit': (w, d, h) => [
    _box(0, 0, 6, w, d, 40, Finish.main, 1.5),
    ..._legs(w, d, 8, Finish.dark),
    ..._fronts(w - 4, d, 9, 34, 3, Finish.main, drawers: true),
    _box(0, 6, 46, 30, 16, 2, Finish.dark, 0),
    _box(0, 6, 47, 5, 4, 8, Finish.dark, 0),
    _box(0, 6, 53, w * 0.72, 4, h - 53, Finish.dark, 1),
  ],
  'bookshelf': (w, d, h) => [
    for (final s in const [-1, 1]) _box(s * (w / 2 - 1.5), 0, 0, 3, d, h, Finish.main, 0.5),
    _box(0, d / 2 - 1, 0, w, 2, h, Finish.main, 0),
    for (var i = 0; i <= 5; i++) _box(0, 0, i * (h - 3) / 5, w - 4, d - 1, 3, Finish.main, 0.3),
    for (var i = 0; i < 5; i++)
      for (var k = 0; k < 4; k++)
        _box(
          -w / 2 + 10 + k * 6 + (i.isOdd ? w * 0.35 : 0),
          2,
          i * (h - 3) / 5 + 3,
          4.5,
          d * 0.6,
          (h / 5 - 6) * (0.72 + 0.07 * k),
          const [Finish.leaf, Finish.gold, Finish.soft, Finish.darkWood][(k + i) % 4],
          0.3,
        ),
  ],
  'china_cabinet': (w, d, h) => [
    _box(0, 0, 0, w, d, 80, Finish.main, 1.5),
    ..._fronts(w - 3, d, 6, 70, 2, Finish.main),
    _box(0, d / 2 - 1.5, 80, w - 6, 3, h - 88, Finish.soft, 0),
    for (final s in const [-1, 1]) _box(s * (w / 2 - 5), 2, 80, 4, d - 8, h - 88, Finish.main, 0.5),
    for (final z in [80 + (h - 88) / 3, 80 + (h - 88) * 2 / 3])
      _box(0, 2, z, w - 12, d - 12, 1.2, Finish.glass, 0),
    for (var i = 0; i < 5; i++) _cyl(-w / 2 + 18 + i * (w - 36) / 4, 2, 80.5, 9, 13, Finish.white),
    _box(0, -d / 2 + 3, 80, w - 10, 1, h - 88, Finish.glass, 0),
    _box(0, 0, h - 9, w, d, 9, Finish.main, 2.5),
  ],
  'sideboard': (w, d, h) => [
    ..._legs(w, d, 12, Finish.gold),
    _box(0, 0, 10, w, d, h - 10, Finish.main, 1.5),
    ..._fronts(w - 4, d, 13, h - 18, 4, Finish.main),
  ],
  'bed': _bed,
  'bunk_bed': _bunk,
  'wardrobe': (w, d, h) => _cabinet(w, d, h, (w / 48).round().clamp(1, 8)),
  'sliding_wardrobe': (w, d, h) => [
    _box(0, 1.5, 0, w, d - 3, h, Finish.main, 1),
    _box(-w / 4, -d / 2 + 1.6, 5, w / 2, 3, h - 10, Finish.main, 0.5),
    _box(w / 4, -d / 2 + 2.6, 5, w / 2 - 1, 3, h - 10, Finish.glass, 0.5),
    _box(0, -d / 2 + 1, 5, 2, 2, h - 10, Finish.metal, 0),
  ],
  'nightstand': (w, d, h) => [
    ..._drawers(w, d, h, 2, Finish.main),
    _cyl(0, 3, h, 12, 2, Finish.gold),
    _cyl(0, 3, h + 1, 3, 16, Finish.gold),
    _cyl(0, 3, h + 15, 22, 17, Finish.lamp),
  ],
  'dresser': (w, d, h) => [
    ..._drawers(w, d, 76, 3, Finish.main),
    _box(0, d / 2 - 3, 82, w * 0.72, 4, h - 82, Finish.main, 1.5),
    _box(0, d / 2 - 5.2, 86, w * 0.72 - 8, 1, h - 90, Finish.glass, 0),
  ],
  'chest': (w, d, h) => _drawers(w, d, h, 5, Finish.main),
  'desk': (w, d, h) => [
    _box(0, 0, h - 3, w, d, 3, Finish.main, 0.8),
    _box(-w / 2 + 2, 0, 0, 3, d - 4, h - 3, Finish.main, 0.5),
    _box(w / 2 - 20, 1, 0, 38, d - 4, h - 3, Finish.main, 0.8),
    for (var i = 0; i < 3; i++) _box(w / 2 - 20, -d / 2 + 2.5, 5.0 + i * 22, 35, 2, 20, Finish.soft, 0.5),
    _box(-w * 0.12, d / 2 - 14, h, 44, 3, 32, Finish.dark, 0.8),
  ],
  'base_cabinet': (w, d, h) => _counter(w, d, h, (w / 42).round().clamp(1, 5)),
  'sink_cabinet': (w, d, h) => [
    ..._counter(w, d, h, 2),
    _box(-w * 0.12, -2, h - 0.6, w * 0.55, d * 0.64, 1.2, Finish.metal, 0.4),
    _box(-w * 0.12, -2, h + 0.3, w * 0.48, d * 0.54, 0.6, Finish.dark, 0),
    _cyl(-w * 0.12, d / 2 - 8, h, 4, 26, Finish.metal),
    _box(-w * 0.12, d / 2 - 17, h + 24, 3, 20, 3, Finish.metal, 1),
  ],
  'wall_cabinet': (w, d, h) => [
    _box(0, 1, 0, w, d - 2, h, Finish.main, 0.6),
    ..._fronts(w, d, 0.5, h - 1, (w / 42).round().clamp(1, 5), Finish.main),
  ],
  'stove': (w, d, h) => [
    _box(0, 0, 0, w, d - 2, h - 3, Finish.main, 1),
    _box(0, -d / 2 + 1, 18, w - 8, 2, h - 40, Finish.dark, 0.8),
    _box(0, -d / 2 + 0.6, h - 20, w - 12, 1.2, 2, Finish.metal, 0),
    _box(0, 0, h - 4, w, d, 3, Finish.metal, 0.6),
    for (final x in w >= 80 ? const [-0.32, 0.0, 0.32] : const [-0.24, 0.24])
      for (final y in const [-0.22, 0.2]) ...[
        _cyl(x * w, y * d, h - 1.4, 17, 1.6, Finish.dark),
        _cyl(x * w, y * d, h - 1, 8, 2, Finish.gold),
      ],
    for (var i = 0; i < 5; i++) _box(-w * 0.32 + i * w * 0.16, -d / 2 + 0.5, h - 12, 4, 1, 4, Finish.dark, 0),
  ],
  'hood': (w, d, h) => [
    _box(0, 0, 0, w, d, 8, Finish.main, 1),
    _box(0, d / 2 - 14, 7, 28, 26, h - 7, Finish.main, 0.8),
  ],
  'fridge': (w, d, h) => [
    _box(0, 1.5, 2, w, d - 5, h - 2, Finish.main, 2),
    _box(0, -d / 2 + 2, 4, w - 1, 4, h * 0.62, Finish.main, 1.5),
    _box(0, -d / 2 + 2, h * 0.62 + 6, w - 1, 4, h * 0.38 - 8, Finish.main, 1.5),
    _box(-w / 2 + 6, -d / 2 + 0.5, h * 0.36, 2, 1, h * 0.22, Finish.dark, 0),
    _box(-w / 2 + 6, -d / 2 + 0.5, h * 0.68, 2, 1, h * 0.14, Finish.dark, 0),
  ],
  'freezer': (w, d, h) => [
    _box(0, 0, 3, w, d, h - 12, Finish.main, 2),
    _box(0, 0, h - 10, w, d, 10, Finish.main, 3),
    _box(0, -d / 2 + 0.5, h - 9, 18, 1, 3, Finish.dark, 0),
  ],
  'washer': _washer,
  'dishwasher': (w, d, h) => [
    _box(0, 1, 0, w, d - 2, h, Finish.main, 1),
    _box(0, -d / 2 + 1, 10, w - 2, 2, h - 24, Finish.main, 0.8),
    _box(0, -d / 2 + 0.8, h - 12, w - 2, 1.4, 10, Finish.dark, 0.3),
  ],
  'toilet': (w, d, h) => [
    _box(0, d / 2 - 9, 36, w, 18, h - 36, Finish.main, 3),
    _box(0, d / 2 - 20, 0, w * 0.55, 34, 38, Finish.main, 6),
    _ell(0, -d * 0.12, 12, w, d * 0.72, 52, Finish.main),
    _ell(0, -d * 0.12, 33, w * 0.98, d * 0.7, 12, Finish.soft),
  ],
  'basin': (w, d, h) => [
    _box(0, 1, 18, w, d - 2, h - 24, Finish.main, 1),
    ..._fronts(w, d, 20, h - 28, 2, Finish.main),
    _box(0, 0, h - 7, w, d, 7, Finish.white, 2),
    _ell(0, -3, h - 3, w * 0.62, d * 0.6, 5, Finish.soft),
    _cyl(0, d / 2 - 7, h, 4, 14, Finish.metal),
    _box(0, d / 2 - 1.5, h + 30, w, 2, 70, Finish.glass, 0.5),
  ],
  'bathtub': (w, d, h) => [
    _box(0, 0, 0, w, d, h - 3, Finish.main, 3),
    for (final s in const [-1, 1]) ...[
      _box(s * (w / 2 - 4), 0, h - 6, 8, d, 6, Finish.main, 2.5),
      _box(0, s * (d / 2 - 4), h - 6, w, 8, 6, Finish.main, 2.5),
    ],
    _box(0, 0, h - 3.2, w - 15, d - 15, 0.8, Finish.glass, 0),
    _cyl(-w / 2 + 6, 0, h - 1, 4, 16, Finish.metal),
  ],
  'shower': (w, d, h) => [
    _box(0, 0, 0, w, d, 12, Finish.main, 2),
    _box(0, -d / 2 + 1, 12, w - 2, 1, h - 14, Finish.glass, 0),
    _box(w / 2 - 1, 0, 12, 1, d - 2, h - 14, Finish.glass, 0),
    for (final p in [(-1, -1), (1, -1), (1, 1)])
      _box(p.$1 * (w / 2 - 1.5), p.$2 * (d / 2 - 1.5), 12, 3, 3, h - 12, Finish.metal, 0),
    _box(0, -d / 2 + 1.5, h - 3, w, 3, 3, Finish.metal, 0),
    _box(w / 2 - 1.5, 0, h - 3, 3, d, 3, Finish.metal, 0),
    _cyl(-w / 2 + 14, d / 2 - 8, h - 14, 18, 2, Finish.metal),
    _box(-w / 2 + 14, d / 2 - 4, 90, 2, 2, h - 92, Finish.metal, 0),
  ],
  'water_heater': (w, d, h) => [
    _box(0, 0, 0, w, d, h, Finish.main, 6),
    _box(0, -d / 2 + 0.4, h * 0.2, w * 0.4, 1, h * 0.12, Finish.dark, 0),
  ],
  'air_conditioner': (w, d, h) => [
    _box(0, 0, 0, w, d, h, Finish.main, 5),
    _box(0, -d / 2 + 2, 3, w - 10, 4, 3, Finish.dark, 0.5),
    _box(w / 2 - 14, -d / 2 + 0.3, h * 0.6, 8, 0.8, 3, Finish.leaf, 0),
  ],
  'fan': (w, d, h) => [
    _cyl(0, 0, 0, w, 4, Finish.dark),
    _cyl(0, 0, 3, 4, h - 40, Finish.metal),
    _ell(0, 0, h - 44, w, 14, 44, Finish.main),
  ],
  'rug': (w, d, h) => [
    _box(0, 0, 0, w, d, h, Finish.main, 0.3),
    _box(0, 0, h * 0.5, w - 24, d - 24, h * 0.7, Finish.soft, 0.1),
    _box(0, 0, h * 0.7, w - 32, d - 32, h * 0.7, Finish.main, 0.1),
    _box(0, 0, h, w * 0.32, d * 0.32, h * 0.6, Finish.gold, 0.1),
  ],
  'chandelier': (w, d, h) => [
    _cyl(0, 0, h - 3, 14, 3, Finish.main),
    _cyl(0, 0, h * 0.4, 2, h * 0.6, Finish.main),
    _ell(0, 0, h * 0.28, w * 0.36, d * 0.36, h * 0.24, Finish.main),
    for (final p in const [
      (1.0, 0.0),
      (-1.0, 0.0),
      (0.0, 1.0),
      (0.0, -1.0),
      (0.7, 0.7),
      (-0.7, 0.7),
      (0.7, -0.7),
      (-0.7, -0.7),
    ])
      _ell(p.$1 * (w / 2 - 7), p.$2 * (d / 2 - 7), h * 0.3, 13, 13, 16, Finish.lamp),
    _box(0, 0, h * 0.36, w - 16, 1.6, 1.6, Finish.main, 0),
    _box(0, 0, h * 0.36, 1.6, d - 16, 1.6, Finish.main, 0),
  ],
  'curtain': (w, d, h) => [
    _box(0, d / 2 - 3, h - 4, w, 4, 4, Finish.gold, 1.5),
    for (final s in const [-1, 1])
      for (var i = 0; i < 5; i++) _cylOval(s * (w * 0.46 - i * w * 0.055), 0, w * 0.075, d * 0.75, h - 4),
    _box(0, d / 2 - 2, 2, w - 6, 0.6, h - 6, Finish.soft, 0),
  ],
  'plant': (w, d, h) => [
    _cyl(0, 0, 0, w * 0.55, h * 0.28, Finish.main),
    _cyl(0, 0, h * 0.25, 4, h * 0.35, Finish.wood),
    _ell(0, 0, h * 0.42, w, d, h * 0.42, Finish.leaf),
    _ell(w * 0.08, -d * 0.05, h * 0.66, w * 0.66, d * 0.66, h * 0.34, Finish.leaf),
  ],
  'mirror': (w, d, h) => [
    _box(0, 0, 0, w, d, h, Finish.main, 1.5),
    _box(0, -d / 2, 4, w - 8, 0.8, h - 8, Finish.glass, 0),
  ],
  'floor_lamp': (w, d, h) => [
    _cyl(0, 0, 0, w * 0.7, 3, Finish.main),
    _cyl(0, 0, 2, 3, h - 30, Finish.main),
    _cyl(0, 0, h - 32, w, 32, Finish.lamp),
  ],
  'drying_rack': (w, d, h) => [
    ..._legs(w, d, h, Finish.metal, t: 2, inset: 1),
    for (var i = 0; i < 7; i++) _box(0, -d / 2 + 4 + i * (d - 8) / 6, h - 2, w, 1, 1, Finish.metal, 0),
    _box(-w * 0.2, -4, h - 32, w * 0.3, 2, 32, Finish.main, 0.6),
  ],
};

ShapePart _cylOval(double cx, double cy, double w, double d, double h) =>
    ShapePart(PartKind.cylinder, cx, cy, 1, w, d, h, Finish.main);
