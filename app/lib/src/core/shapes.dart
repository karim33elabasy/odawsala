import 'geometry.dart';

part 'designs.dart';

/// [cushion] is a puffed-up box, [shade] a cylinder narrower at the top and
/// [leg] one narrower at the bottom.
enum PartKind { box, cylinder, ellipsoid, cushion, shade, leg }

/// Surface of a part. The [tinted] ones take the item's main colour.
enum Finish {
  main(0xFF9A8F80),
  fabric(0xFF9A8F80),
  grain(0xFF8A5A36),
  velvet(0xFF9A8F80),
  leather(0xFF9A8F80),
  marble(0xFFE4DFD6),
  steel(0xFFC9CCCE),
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
  screen(0xFF15222E),
  leaf(0xFF4F7F45),
  lamp(0xFFFFE7B0);

  const Finish(this.argb);
  final int argb;

  bool get tinted => index <= steel.index;
  String get nameAr => switch (this) {
    main => 'لاكيه',
    fabric => 'قماش',
    velvet => 'قطيفة',
    leather => 'جلد',
    grain => 'خشب',
    marble => 'رخام',
    steel => 'ستانلس',
    soft => 'التفاصيل',
    wood => 'الخشب',
    darkWood => 'الخشب الغامق',
    gold => 'الدهبي',
    metal => 'المعدن',
    stone => 'الرخام',
    dark => 'الأسود',
    _ => name,
  };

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

  ShapePart withFinish(Finish f) => ShapePart(kind, cx, cy, z, w, d, h, f, bevel);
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
    (w, d, h) => [for (final p in build(w, d, h)) p.finish == Finish.main ? p.withFinish(finish) : p];

/// The same piece with some surfaces exchanged for others.
ShapeBuilder _swap(Map<Finish, Finish> to, ShapeBuilder build) =>
    (w, d, h) => [for (final p in build(w, d, h)) p.withFinish(to[p.finish] ?? p.finish)];

/// How doors and drawers look.
enum _Front { panel, flat, slat, glass }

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

/// [n] equal fronts side by side on the -y face.
List<ShapePart> _fronts(
  double w,
  double d,
  double z,
  double h,
  int n,
  Finish f, {
  bool drawers = false,
  _Front style = _Front.flat,
}) {
  final each = w / n;
  return [
    for (var i = 0; i < n; i++) ..._front(-w / 2 + each * (i + 0.5), d, z, each, h, i, f, drawers, style),
  ];
}

List<ShapePart> _front(
  double x,
  double d,
  double z,
  double w,
  double h,
  int i,
  Finish f,
  bool drawer,
  _Front style,
) {
  final slats = ((w - 4) / 6).floor().clamp(1, 30);
  return [
    if (style == _Front.glass && !drawer) ...[
      _box(x, -d / 2 + 1.2, z + 3, w - 6, 1, h - 7, Finish.glass, 0),
      for (final s in const [-1, 1]) _box(x + s * (w / 2 - 2.5), -d / 2 + 1, z, 4, 2, h - 1, f, 0.5),
      for (final at in [z, z + h - 5]) _box(x, -d / 2 + 1, at, w - 6, 2, 4, f, 0.5),
    ] else
      _box(x, -d / 2 + 1, z, w - 1, 2, h - 1, f, 0.6),
    if (style == _Front.slat)
      for (var k = 0; k < slats; k++)
        _box(x + (k - (slats - 1) / 2) * 6, -d / 2 + 0.5, z + 1.5, 3, 1.6, h - 4, f, 0.6),
    if (style == _Front.panel && !drawer && w > 18)
      if (h > 100)
        for (final (at, share) in const [(0.04, 0.3), (0.38, 0.57)])
          _box(x, -d / 2 + 0.4, z + h * at, w - 15, 1.4, h * share, f, 0.6)
      else if (h > 20)
        _box(x, -d / 2 + 0.4, z + 6, w - 14, 1.4, h - 13, f, 0.6),
    if (style == _Front.flat && drawer)
      _box(x, -d / 2 + 0.4, z + h - 2.6, w - 2, 1.2, 1.2, Finish.dark, 0)
    else if (drawer)
      _box(x, -d / 2 + 0.2, z + h * 0.6, w * 0.35, 1, 1.4, Finish.metal, 0)
    else if (style == _Front.flat)
      _box(x + (i.isEven ? 1 : -1) * (w / 2 - 1.6), -d / 2 + 0.2, z + 1, 1, 1, h - 3, Finish.metal, 0)
    else
      _box(x + (i.isEven ? 0.36 : -0.36) * w, -d / 2 + 0.2, z + h * 0.42, 1.4, 1, h * 0.16, Finish.metal, 0),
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

List<ShapePart> _cabinet(double w, double d, double h, int doors, _Front style) => [
  _box(0, 1, 0, w - 2, d - 6, 8, Finish.darkWood, 0),
  _box(0, 1, 7, w, d - 2, h - 12, Finish.main, 1),
  ..._fronts(w, d, 9, h - 17, doors, Finish.main, style: style),
  _box(0, 0, h - 7, w, d, 7, Finish.main, 2.5),
];

List<ShapePart> _drawers(double w, double d, double h, int rows, _Front style) => [
  _box(0, 1, 5, w, d - 2, h - 5, Finish.main, 1.2),
  ..._legs(w, d, 6, Finish.darkWood, t: 4, inset: 2),
  for (var i = 0; i < rows; i++)
    ..._fronts(
      w - 3,
      d,
      7 + (h - 10) / rows * i,
      (h - 10) / rows,
      1,
      Finish.main,
      drawers: true,
      style: style,
    ),
];

enum _Chair { classic, padded, metal }

List<ShapePart> _chairParts(_Chair style) => switch (style) {
  // The back rest is on +y.
  _Chair.classic => [
    ..._turned(42, 42, 44, Finish.wood, t: 4.5, inset: 0),
    _box(0, 0, 41, 43, 43, 4, Finish.wood, 1.5),
    _cushion(0, -1, 43, 41, 40, 8, Finish.fabric),
    for (final s in const [-1, 1]) _box(s * 18.5, 19, 43, 4, 4, 48, Finish.wood, 1.5),
    for (final z in const [58.0, 68.0]) _box(0, 19, z, 35, 2, 4, Finish.wood, 0.9),
    _box(0, 19, 78, 40, 4, 14, Finish.wood, 1.9),
  ],
  _Chair.padded => [
    ..._turned(42, 42, 40, Finish.darkWood, t: 4, inset: 1),
    _box(0, 0, 37, 44, 43, 11, Finish.fabric, 4),
    _box(0, 18, 44, 43, 7, 48, Finish.fabric, 3.4),
    for (var i = -1; i <= 1; i++) _box(i * 13.0, 14.4, 52, 11, 2, 36, Finish.fabric, 0.9),
  ],
  _Chair.metal => [
    ..._legs(42, 42, 44, Finish.metal, t: 2.5, inset: 0),
    _box(0, 0, 43, 43, 43, 4, Finish.fabric, 1.8),
    for (final s in const [-1, 1]) _box(s * 19, 19.5, 44, 2.5, 2.5, 46, Finish.metal, 0.5),
    _box(0, 19, 64, 41, 3, 24, Finish.fabric, 1.4),
  ],
};

List<ShapePart> _chair(double cx, double cy, int facing, [_Chair style = _Chair.classic]) => [
  for (final p in _chairParts(style))
    () {
      final r = p.rect.rotated(facing).shift(cx, cy);
      return ShapePart(p.kind, r.cx, r.cy, p.z, r.w, r.d, p.h, p.finish, p.bevel);
    }(),
];

List<ShapePart> _dining(
  double w,
  double d,
  double h, {
  _Chair chair = _Chair.classic,
  Finish top = Finish.wood,
  bool round = false,
}) {
  // Chairs are partly tucked under the top, 25 cm sticking out on each side.
  const out = 25.0;
  final ends = w >= 185 || round && w >= 130;
  final tw = ends ? w - 2 * out : w, td = d - 2 * out;
  final perSide = round ? (tw / 80).floor().clamp(1, 3) : (tw / 62).floor().clamp(1, 5);
  return [
    if (round) ...[
      _cylOf(0, 0, 0, tw * 0.45, td * 0.45, 4, Finish.wood),
      _cylOf(0, 0, 3, tw * 0.14, td * 0.14, h - 7, Finish.wood),
      _cylOf(0, 0, h - 5, tw, td, 5, top),
    ] else ...[
      if (chair == _Chair.classic)
        ..._turned(tw, td, h - 4, Finish.wood, t: 9, inset: 5)
      else
        ..._legs(tw, td, h - 4, chair == _Chair.metal ? Finish.metal : Finish.wood, t: 6, inset: 3),
      _box(0, 0, h - 12, tw - 14, td - 14, 8, Finish.wood, 0.5),
      _box(0, 0, h - 5, tw, td, 5, top, 1.8),
      if (chair == _Chair.classic) _box(0, 0, h, tw * 0.8, 30, 0.4, Finish.soft, 0.1),
    ],
    for (var i = 0; i < perSide; i++) ...[
      ..._chair(-tw / 2 + tw / perSide * (i + 0.5), d / 2 - 22, 0, chair),
      ..._chair(-tw / 2 + tw / perSide * (i + 0.5), -d / 2 + 22, 2, chair),
    ],
    if (ends) ...[..._chair(-w / 2 + 22, 0, 1, chair), ..._chair(w / 2 - 22, 0, 3, chair)],
    _cyl(0, 0, h, 22, 6, Finish.white),
    _ell(0, 0, h + 3, 18, 18, 12, Finish.leaf),
  ];
}

List<ShapePart> _counter(double w, double d, double h, int doors, _Front style) => [
  _box(0, 3, 0, w, d - 10, 10, Finish.dark, 0),
  _box(0, 1.5, 9, w, d - 5, h - 13, Finish.main, 0.5),
  ..._fronts(w, d - 2, 11, h - 17, doors, Finish.main, style: style),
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

ShapePart _cylOf(double cx, double cy, double z, double w, double d, double h, Finish f) =>
    ShapePart(PartKind.cylinder, cx, cy, z, w, d, h, f);

ShapePart _cylOval(double cx, double cy, double w, double d, double h) =>
    ShapePart(PartKind.cylinder, cx, cy, 1, w, d, h, Finish.main);
