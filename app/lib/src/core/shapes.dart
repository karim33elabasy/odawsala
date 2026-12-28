import 'geometry.dart';

/// [cushion] is a puffed-up box, [shade] a cylinder narrower at the top and
/// [leg] one narrower at the bottom.
enum PartKind { box, cylinder, ellipsoid, cushion, shade, leg }

/// Surface of a part. [main], [fabric] and [grain] (wood) take the colour the
/// user picks for the item.
enum Finish {
  main(0xFF9A8F80),
  fabric(0xFF9A8F80),
  grain(0xFF8A5A36),
  soft(0xFFF3EEE4),
  wood(0xFF8A5A36),
  darkWood(0xFF5A3A25),
  gold(0xFFC59A3D),
  metal(0xFFB9BEC2),
  dark(0xFF26282B),
  white(0xFFF6F6F3),
  stone(0xFFE4DFD6),
  glass(0xFFB9D7E0),
  sheer(0xFFFBF8F1),
  mirror(0xFFDCE6E8),
  leaf(0xFF4F7F45),
  lamp(0xFFFFE7B0);

  const Finish(this.argb);
  final int argb;

  bool get tinted => this == main || this == fabric || this == grain;
  bool get clear => this == glass || this == sheer;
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

  int argb(int itemColor) => finish.tinted ? itemColor : finish.argb;
}

typedef ShapeBuilder = List<ShapePart> Function(double w, double d, double h);

ShapePart _box(double cx, double cy, double z, double w, double d, double h, Finish f, [double bevel = 1]) =>
    ShapePart(PartKind.box, cx, cy, z, w, d, h, f, bevel);

ShapePart _cyl(double cx, double cy, double z, double dia, double h, Finish f) =>
    ShapePart(PartKind.cylinder, cx, cy, z, dia, dia, h, f);

ShapePart _ell(double cx, double cy, double z, double w, double d, double h, Finish f) =>
    ShapePart(PartKind.ellipsoid, cx, cy, z, w, d, h, f);

ShapePart _cushion(double cx, double cy, double z, double w, double d, double h, Finish f) =>
    ShapePart(PartKind.cushion, cx, cy, z, w, d, h, f);

ShapePart _shade(double cx, double cy, double z, double dia, double h) =>
    ShapePart(PartKind.shade, cx, cy, z, dia, dia, h, Finish.lamp);

/// The same piece with its [Finish.main] parts in another material.
ShapeBuilder _in(Finish finish, ShapeBuilder build) =>
    (w, d, h) => [
      for (final p in build(w, d, h))
        p.finish == Finish.main ? ShapePart(p.kind, p.cx, p.cy, p.z, p.w, p.d, p.h, finish, p.bevel) : p,
    ];

/// Four turned legs, narrower at the floor.
List<ShapePart> _turned(double w, double d, double h, Finish f, {double t = 5, double inset = 3}) => [
  for (final sx in const [-1, 1])
    for (final sy in const [-1, 1])
      ShapePart(PartKind.leg, sx * (w / 2 - inset - t / 2), sy * (d / 2 - inset - t / 2), 0, t, t, h, f),
];

List<ShapePart> _legs(double w, double d, double h, Finish f, {double t = 5, double inset = 3}) => [
  for (final sx in const [-1, 1])
    for (final sy in const [-1, 1])
      _box(sx * (w / 2 - inset - t / 2), sy * (d / 2 - inset - t / 2), 0, t, t, h, f, 0.5),
];

/// [n] equal fronts side by side on the -y face, each with a handle.
List<ShapePart> _fronts(
  double w,
  double d,
  double z,
  double h,
  int n,
  Finish f, {
  bool drawers = false,
  bool panels = false,
}) {
  final each = w / n;
  return [
    for (var i = 0; i < n; i++) ...[
      _box(-w / 2 + each * (i + 0.5), -d / 2 + 1, z, each - 1, 2, h - 1, f, 0.6),
      if (panels && h > 100)
        for (final (at, share) in const [(0.04, 0.3), (0.38, 0.57)])
          _box(-w / 2 + each * (i + 0.5), -d / 2 + 0.4, z + h * at, each - 15, 1.4, h * share, f, 0.6)
      else if (panels)
        _box(-w / 2 + each * (i + 0.5), -d / 2 + 0.4, z + 6, each - 14, 1.4, h - 13, f, 0.6),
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
    ..._turned(w, d, 11, frame, t: 6, inset: 4),
    _box(0, 0, 10, w - 2, d - 2, 16, Finish.fabric, 4),
    _box(0, d / 2 - 10, 20, w - 4, 20, h - 24, Finish.fabric, 8),
    for (final s in const [-1, 1]) ...[
      _box(s * (w / 2 - arm / 2), -2, 14, arm, d - 4, 42, Finish.fabric, 7),
      _cushion(s * (w / 2 - arm / 2), -2, 48, arm, d - 5, 14, Finish.fabric),
    ],
    for (var i = 0; i < seats; i++) ...[
      _box(-w / 2 + arm + each * (i + 0.5), -9, 25, each - 0.6, d - 22, 18, Finish.fabric, 6),
      _cushion(-w / 2 + arm + each * (i + 0.5), d / 2 - 26, 40, each - 2, 22, h - 40, Finish.fabric),
    ],
    _cushion(-w / 2 + arm + 18, d / 2 - 41, 42, 38, 17, 34, Finish.soft),
    if (seats > 1) _cushion(w / 2 - arm - 18, d / 2 - 41, 42, 38, 17, 34, Finish.soft),
  ];
}

List<ShapePart> _gilded(double w, double d, double h) {
  final buttons = (w / 24).floor();
  return [
    ..._turned(w, d, 24, Finish.gold, t: 8, inset: 1),
    _box(0, 0, 22, w, d, 8, Finish.gold, 3),
    // Carved apron: a row of beads with a larger one in the middle.
    for (var i = 0; i < 9; i++)
      _ell((i - 4) * (w - 20) / 9, -d / 2 + 2, 19, i == 4 ? 18 : 8, 5, i == 4 ? 11 : 7, Finish.gold),
    _cushion(0, -4, 27, w - 12, d - 12, 21, Finish.fabric),
    _box(0, d / 2 - 5, 30, w - 6, 7, h - 38, Finish.gold, 3),
    _cushion(0, d / 2 - 11, 42, w - 17, 12, h - 54, Finish.fabric),
    for (var i = 0; i < buttons; i++)
      for (final z in [0.35, 0.65])
        _ell(
          (i - (buttons - 1) / 2) * (w - 34) / buttons,
          d / 2 - 16.6,
          42 + (h - 54) * z,
          3,
          2,
          3,
          Finish.gold,
        ),
    // Crest.
    for (final (at, size) in const [(0.0, 1.0), (-0.16, 0.7), (0.16, 0.7), (-0.29, 0.5), (0.29, 0.5)])
      _ell(at * w, d / 2 - 5, h - 14 - (1 - size) * 6, w * 0.2, 8, 14 * size + 3 * (1 - size), Finish.gold),
    for (final s in const [-1, 1]) ...[
      _ell(s * (w / 2 - 6), d / 2 - 5, h - 14, 9, 9, 11, Finish.gold),
      _box(s * (w / 2 - 4), -4, 56, 7, d - 14, 5, Finish.gold, 2.4),
      _cushion(s * (w / 2 - 4), 0, 59, 7.5, d * 0.45, 5, Finish.fabric),
      ShapePart(PartKind.shade, s * (w / 2 - 4), -d / 2 + 10, 28, 7, 7, 30, Finish.gold),
      _ell(s * (w / 2 - 4), -d / 2 + 7, 53, 8, 10, 10, Finish.gold),
    ],
  ];
}

List<ShapePart> _cornerSofa(double w, double d, double h, int side) {
  const depth = cornerSofaDepth;
  final x = side * (w / 2 - depth / 2);
  final backY = d / 2 - depth / 2;
  final seat = (w - depth - 16) / 2;
  final retSeat = (d - depth - 14) / 2;
  return [
    _box(0, backY, 6, w, depth, 20, Finish.fabric, 4),
    _box(x, -depth / 2, 6, depth, d - depth, 20, Finish.fabric, 4),
    _box(0, d / 2 - 11, 20, w - 2, 22, h - 20, Finish.fabric, 7),
    _box(side * (w / 2 - 11), 0, 20, 22, d - 2, h - 20, Finish.fabric, 7),
    _box(-side * (w / 2 - 8), backY, 20, 16, depth - 2, 38, Finish.fabric, 6),
    _box(x, -d / 2 + 7, 20, depth - 2, 14, 38, Finish.fabric, 6),
    _box(side * (w / 2 - 22 - 33), d / 2 - 22 - 33, 25, 66, 66, 18, Finish.fabric, 5),
    for (var i = 0; i < 2; i++) ...[
      _box(
        -side * (w / 2 - 16 - seat * (i + 0.5)),
        backY - 9,
        25,
        seat - 1,
        depth - 24,
        18,
        Finish.fabric,
        5,
      ),
      _box(
        x - side * 9,
        -d / 2 + 14 + retSeat * (i + 0.5),
        25,
        depth - 24,
        retSeat - 1,
        18,
        Finish.fabric,
        5,
      ),
    ],
    // Loose back cushions, then the throw pillows in front of them.
    for (var i = 0; i < 2; i++) ...[
      _cushion(-side * (w / 2 - 16 - seat * (i + 0.5)), d / 2 - 28, 40, seat - 2, 20, h - 38, Finish.fabric),
      _cushion(
        side * (w / 2 - 28),
        -d / 2 + 14 + retSeat * (i + 0.5),
        40,
        20,
        retSeat - 2,
        h - 38,
        Finish.fabric,
      ),
    ],
    _cushion(side * (w / 2 - 55), d / 2 - 28, 40, 62, 20, h - 38, Finish.fabric),
    _cushion(-side * (w / 2 - 40), d / 2 - 43, 42, 40, 16, 36, Finish.soft),
    _cushion(side * (w / 2 - 43), -d / 2 + 38, 42, 16, 40, 36, Finish.soft),
  ];
}

const double cornerSofaDepth = 88;

List<ShapePart> _bed(double w, double d, double h) {
  final pillows = w >= 140 ? 2 : 1;
  final each = w / pillows;
  final panels = (w / 45).round();
  final panel = (w - 10) / panels;
  return [
    ..._turned(w, d, 8, Finish.darkWood, t: 6, inset: 4),
    _box(0, d / 2 - 4, 4, w, 8, h - 4, Finish.wood, 2),
    // Padded headboard.
    for (var i = 0; i < panels; i++)
      _box(-w / 2 + 5 + panel * (i + 0.5), d / 2 - 9, 38, panel - 0.6, 6, h - 43, Finish.fabric, 2.8),
    _box(0, -4, 7, w, d - 8, 23, Finish.wood, 2),
    _box(0, -5, 28, w - 5, d - 14, 20, Finish.white, 6),
    _box(0, -d * 0.16, 31, w - 1, d * 0.62, 20, Finish.fabric, 7),
    // Turned-down sheet and a throw across the foot.
    _box(0, d * 0.13, 47, w - 1.5, 24, 5.5, Finish.soft, 2.5),
    _box(0, -d * 0.33, 33, w - 0.4, 42, 19.4, Finish.soft, 7),
    for (var i = 0; i < pillows; i++) ...[
      _cushion(-w / 2 + each * (i + 0.5), d / 2 - 31, 44, each * 0.84, 42, 17, Finish.white),
      _cushion(-w / 2 + each * (i + 0.5), d / 2 - 42, 50, each * 0.56, 28, 15, Finish.fabric),
    ],
  ];
}

List<ShapePart> _bunk(double w, double d, double h) => [
  for (final sx in const [-1, 1])
    for (final sy in const [-1, 1]) _box(sx * (w / 2 - 3), sy * (d / 2 - 3), 0, 6, 6, h, Finish.wood, 1),
  for (final z in [25.0, h - 50]) ...[
    _box(0, 0, z, w, d, 10, Finish.wood, 1),
    _box(0, 0, z + 9, w - 8, d - 8, 14, Finish.white, 4),
    _box(0, -d * 0.12, z + 12, w - 6, d * 0.62, 14, Finish.fabric, 5),
    _cushion(0, d / 2 - 27, z + 21, w * 0.72, 36, 13, Finish.soft),
  ],
  _box(-w / 2 + 2, 10, h - 20, 3, d * 0.7, 5, Finish.wood, 0.5),
  _box(w / 2 - 2, 10, h - 20, 3, d * 0.7, 5, Finish.wood, 0.5),
  for (var i = 0; i < 4; i++) _box(w / 2 - 2, -d / 2 + 24, 38.0 + i * 24, 4, 34, 3, Finish.wood, 0.5),
];

List<ShapePart> _cabinet(double w, double d, double h, int doors) => [
  _box(0, 1, 0, w - 2, d - 6, 8, Finish.darkWood, 0),
  _box(0, 1, 7, w, d - 2, h - 12, Finish.main, 1),
  ..._fronts(w, d, 9, h - 17, doors, Finish.main, panels: true),
  _box(0, 0, h - 7, w, d, 7, Finish.main, 2.5),
];

List<ShapePart> _drawers(double w, double d, double h, int rows, Finish f) => [
  _box(0, 1, 5, w, d - 2, h - 5, f, 1.2),
  ..._legs(w, d, 6, Finish.darkWood, t: 4, inset: 2),
  for (var i = 0; i < rows; i++)
    ..._fronts(w - 3, d, 7 + (h - 10) / rows * i, (h - 10) / rows, 1, f, drawers: true),
];

List<ShapePart> _chair(double cx, double cy, int facing) {
  // facing: quarter turns; the back rest is on +y before rotation.
  final parts = [
    ..._turned(42, 42, 44, Finish.wood, t: 4.5, inset: 0),
    _box(0, 0, 41, 43, 43, 4, Finish.wood, 1.5),
    _cushion(0, -1, 43, 41, 40, 8, Finish.fabric),
    for (final s in const [-1, 1]) _box(s * 18.5, 19, 43, 4, 4, 48, Finish.wood, 1.5),
    for (final z in const [58.0, 68.0]) _box(0, 19, z, 35, 2, 4, Finish.wood, 0.9),
    _box(0, 19, 78, 40, 4, 14, Finish.wood, 1.9),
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
    ..._turned(tw, td, h - 4, Finish.wood, t: 9, inset: 5),
    _box(0, 0, h - 12, tw - 14, td - 14, 8, Finish.wood, 0.5),
    _box(0, 0, h - 5, tw, td, 5, Finish.wood, 1.8),
    _box(0, 0, h, tw * 0.8, 30, 0.4, Finish.soft, 0.1),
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
  ..._fronts(w, d - 2, 11, h - 17, doors, Finish.main, panels: true),
  _box(0, 0, h - 4, w, d, 4, Finish.stone, 0.8),
  _box(0, d / 2 - 1, h, w, 2, 8, Finish.stone, 0.5),
];

List<ShapePart> _washer(double w, double d, double h) => [
  _box(0, 0, 0, w, d - 3, h, Finish.main, 2),
  _box(0, -d / 2 + 1.5, h - 13, w - 4, 2, 10, Finish.white, 0.5),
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
  'table': _in(
    Finish.grain,
    (w, d, h) => [..._legs(w, d, h - 3, Finish.wood), _box(0, 0, h - 4, w, d, 4, Finish.main, 1.5)],
  ),
  'round_table': _in(
    Finish.grain,
    (w, d, h) => [
      _cyl(0, 0, 0, w * 0.5, 3, Finish.metal),
      _cyl(0, 0, 2, 6, h - 4, Finish.metal),
      _cyl(0, 0, h - 3, w, 3, Finish.main),
    ],
  ),
  'dining_set': _dining,
  'chair': (w, d, h) => _chair(0, 0, 0),
  'tv_unit': _in(
    Finish.grain,
    (w, d, h) => [
      _box(0, 0, 6, w, d, 40, Finish.main, 1.5),
      ..._legs(w, d, 8, Finish.dark),
      ..._fronts(w - 4, d, 9, 34, 3, Finish.main, drawers: true),
      _box(0, 6, 46, 30, 16, 2, Finish.dark, 0),
      _box(0, 6, 47, 5, 4, 8, Finish.dark, 0),
      _box(0, 6, 53, w * 0.72, 4, h - 53, Finish.dark, 1),
    ],
  ),
  'bookshelf': _in(
    Finish.grain,
    (w, d, h) => [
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
  ),
  'china_cabinet': _in(
    Finish.grain,
    (w, d, h) => [
      _box(0, 0, 0, w, d, 80, Finish.main, 1.5),
      ..._fronts(w - 3, d, 6, 70, 2, Finish.main, panels: true),
      _box(0, d / 2 - 1.5, 80, w - 6, 3, h - 88, Finish.white, 0),
      for (final s in const [-1, 1]) _box(s * (w / 2 - 5), 2, 80, 4, d - 8, h - 88, Finish.main, 0.5),
      for (final z in [80 + (h - 88) / 3, 80 + (h - 88) * 2 / 3])
        _box(0, 2, z, w - 12, d - 12, 1.2, Finish.glass, 0),
      for (var i = 0; i < 5; i++) _cyl(-w / 2 + 18 + i * (w - 36) / 4, 2, 80.5, 9, 13, Finish.white),
      _box(0, -d / 2 + 3, 80, w - 10, 1, h - 88, Finish.glass, 0),
      _box(0, 0, h - 9, w, d, 9, Finish.main, 2.5),
    ],
  ),
  'sideboard': _in(
    Finish.grain,
    (w, d, h) => [
      ..._turned(w, d, 12, Finish.gold),
      _box(0, 0, 10, w, d, h - 10, Finish.main, 1.5),
      ..._fronts(w - 4, d, 13, h - 18, 4, Finish.main, panels: true),
    ],
  ),
  'bed': _bed,
  'bunk_bed': _bunk,
  'wardrobe': _in(Finish.grain, (w, d, h) => _cabinet(w, d, h, (w / 48).round().clamp(1, 8))),
  'sliding_wardrobe': _in(
    Finish.grain,
    (w, d, h) => [
      _box(0, 1.5, 0, w, d - 3, h, Finish.main, 1),
      _box(-w / 4, -d / 2 + 1.6, 5, w / 2, 3, h - 10, Finish.main, 0.5),
      _box(w / 4, -d / 2 + 2.6, 5, w / 2 - 1, 3, h - 10, Finish.mirror, 0.5),
      _box(0, -d / 2 + 1, 5, 2, 2, h - 10, Finish.metal, 0),
    ],
  ),
  'nightstand': _in(
    Finish.grain,
    (w, d, h) => [
      ..._drawers(w, d, h, 2, Finish.main),
      _cyl(0, 3, h, 12, 2, Finish.gold),
      _cyl(0, 3, h + 1, 3, 16, Finish.gold),
      _shade(0, 3, h + 15, 24, 17),
    ],
  ),
  'dresser': _in(
    Finish.grain,
    (w, d, h) => [
      ..._drawers(w, d, 76, 3, Finish.main),
      _box(0, d / 2 - 3, 82, w * 0.72, 4, h - 82, Finish.main, 1.5),
      _box(0, d / 2 - 5.2, 86, w * 0.72 - 8, 1, h - 90, Finish.mirror, 0),
    ],
  ),
  'chest': _in(Finish.grain, (w, d, h) => _drawers(w, d, h, 5, Finish.main)),
  'desk': _in(
    Finish.grain,
    (w, d, h) => [
      _box(0, 0, h - 3, w, d, 3, Finish.main, 0.8),
      _box(-w / 2 + 2, 0, 0, 3, d - 4, h - 3, Finish.main, 0.5),
      _box(w / 2 - 20, 1, 0, 38, d - 4, h - 3, Finish.main, 0.8),
      for (var i = 0; i < 3; i++) _box(w / 2 - 20, -d / 2 + 2.5, 5.0 + i * 22, 35, 2, 20, Finish.white, 0.5),
      _box(-w * 0.12, d / 2 - 14, h, 44, 3, 32, Finish.dark, 0.8),
    ],
  ),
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
    _ell(0, -d * 0.12, 33, w * 0.98, d * 0.7, 12, Finish.white),
  ],
  'basin': (w, d, h) => [
    _box(0, 1, 18, w, d - 2, h - 24, Finish.main, 1),
    ..._fronts(w, d, 20, h - 28, 2, Finish.main),
    _box(0, 0, h - 7, w, d, 7, Finish.white, 2),
    _ell(0, -3, h - 3, w * 0.62, d * 0.6, 5, Finish.white),
    _cyl(0, d / 2 - 7, h, 4, 14, Finish.metal),
    _box(0, d / 2 - 1.5, h + 30, w, 2, 70, Finish.mirror, 0.5),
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
  'rug': _in(
    Finish.fabric,
    (w, d, h) => [
      _box(0, 0, 0, w, d - 6, h, Finish.main, 0.3),
      for (final s in const [-1, 1]) _box(0, s * (d / 2 - 1.5), 0, w - 4, 3, h * 0.4, Finish.soft, 0),
      for (final (inset, finish, z) in const [
        (16, Finish.gold, 0.2),
        (19, Finish.main, 0.4),
        (30, Finish.soft, 0.6),
        (34, Finish.main, 0.8),
      ])
        _box(0, 0, h * z, w - inset, d - inset - 6, h, finish, 0.1),
      // Medallion with corner flowers.
      _ell(0, 0, h * 0.8, w * 0.42, d * 0.46, h * 2.4, Finish.gold),
      _ell(0, 0, h * 0.8, w * 0.37, d * 0.4, h * 2.8, Finish.dark),
      _ell(0, 0, h * 0.8, w * 0.22, d * 0.24, h * 3.2, Finish.main),
      _ell(0, 0, h * 0.8, w * 0.09, d * 0.1, h * 3.6, Finish.soft),
      for (final sx in const [-1, 1])
        for (final sy in const [-1, 1])
          _ell(sx * (w / 2 - 32), sy * (d / 2 - 32), h * 0.8, 20, 16, h * 2.4, Finish.gold),
    ],
  ),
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
  'curtain': _in(
    Finish.fabric,
    (w, d, h) => [
      _box(0, d / 2 - 3, h - 4, w, 4, 4, Finish.gold, 1.5),
      for (final s in const [-1, 1])
        for (var i = 0; i < 8; i++)
          _cylOval(s * (w * 0.475 - i * w * 0.034), i.isEven ? 1 : -1, w * 0.05, d * 0.7, h - 4),
      for (final s in const [-1, 1]) _ell(s * (w / 2 - 3), d / 2 - 3, h - 6, 6, 6, 6, Finish.gold),
      _box(0, d / 2 - 2, 2, w - 6, 0.6, h - 6, Finish.sheer, 0),
    ],
  ),
  'plant': (w, d, h) => [
    ShapePart(PartKind.leg, 0, 0, 0, w * 0.62, w * 0.62, h * 0.28, Finish.main),
    _cyl(0, 0, h * 0.24, w * 0.52, h * 0.045, Finish.darkWood),
    _cyl(0, 0, h * 0.25, 3, h * 0.4, Finish.wood),
    for (final (x, y, z, size) in const [
      (0.0, 0.0, 0.42, 0.62),
      (0.27, 0.05, 0.4, 0.44),
      (-0.26, 0.1, 0.44, 0.46),
      (0.04, 0.27, 0.48, 0.44),
      (-0.05, -0.27, 0.46, 0.44),
      (0.16, -0.14, 0.62, 0.46),
      (-0.15, 0.1, 0.66, 0.44),
      (0.02, 0.02, 0.78, 0.4),
    ])
      _ell(x * w, y * d, h * z, w * size, d * size, h * 0.21, Finish.leaf),
  ],
  'mirror': (w, d, h) => [
    _box(0, 0, 0, w, d, h, Finish.main, 1.5),
    _box(0, -d / 2, 4, w - 8, 0.8, h - 8, Finish.mirror, 0),
  ],
  'floor_lamp': (w, d, h) => [
    _cyl(0, 0, 0, w * 0.7, 3, Finish.main),
    _cyl(0, 0, 2, 3, h - 30, Finish.main),
    _shade(0, 0, h - 32, w, 32),
  ],
  'drying_rack': (w, d, h) => [
    ..._legs(w, d, h, Finish.metal, t: 2, inset: 1),
    for (var i = 0; i < 7; i++) _box(0, -d / 2 + 4 + i * (d - 8) / 6, h - 2, w, 1, 1, Finish.metal, 0),
    _box(-w * 0.2, -4, h - 32, w * 0.3, 2, 32, Finish.main, 0.6),
  ],
};

ShapePart _cylOval(double cx, double cy, double w, double d, double h) =>
    ShapePart(PartKind.cylinder, cx, cy, 1, w, d, h, Finish.main);
