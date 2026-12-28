part of 'shapes.dart';

/// One look a piece can have. The size is free in all of them.
class ShapeDesign {
  ShapeDesign(this.id, this.nameAr, ShapeBuilder build, {this.color})
    : build = ((w, d, h, _) => build(w, d, h));
  ShapeDesign.withOptions(this.id, this.nameAr, this.build) : color = null;
  final String id, nameAr;

  /// Colour it starts with, where the catalogue's would not suit it.
  final int? color;
  final List<ShapePart> Function(double w, double d, double h, Map<String, double> options) build;
}

/// Something about a shape, besides its design and overall size, that the user
/// can set: one of a few [choices], whose value is its index, or a length.
class ShapeOption {
  const ShapeOption.choice(this.id, this.nameAr, this.choices, {this.initial = 0}) : lo = 0, hi = 0;
  const ShapeOption.length(this.id, this.nameAr, this.lo, this.hi, {required this.initial})
    : choices = const [];

  final String id, nameAr;
  final List<String> choices;
  final double lo, hi, initial;

  bool get isLength => choices.isEmpty;

  double clamp(double v) =>
      isLength ? v.clamp(lo, hi) : v.roundToDouble().clamp(first, first + choices.length - 1);

  /// The value of the first choice. Counts start at one.
  double get first => id == 'seats' ? 1 : 0;
}

const Map<String, List<ShapeOption>> shapeOptions = {
  'corner_sofa': [
    ShapeOption.choice('side', 'مكان الضلع', ['شمال', 'يمين']),
    ShapeOption.choice('back', 'شكل الضلع', ['بمسند ضهر', 'شيزلونج']),
    ShapeOption.choice('arms', 'المساند الجانبية', ['الناحيتين', 'ناحية واحدة', 'من غير']),
    ShapeOption.choice('seats', 'مقاعد الجنب الطويل', ['١', '٢', '٣', '٤'], initial: 2),
    ShapeOption.choice('pillows', 'الخداديات', ['من غير', 'اتنين', 'كتير'], initial: 1),
    ShapeOption.length('seat', 'عمق القعدة', 75, 120, initial: 88),
    ShapeOption.length('leg', 'عرض الضلع', 65, 150, initial: 88),
  ],
};

const _classic = 'كلاسيك', _modern = 'مودرن', _slats = 'شرايح خشب';

List<ShapeDesign> _fronted(
  List<ShapePart> Function(double w, double d, double h, _Front style) f, {
  Finish finish = Finish.grain,
  bool glass = false,
}) => [
  ShapeDesign('classic', _classic, _in(finish, (w, d, h) => f(w, d, h, _Front.panel))),
  ShapeDesign('modern', _modern, _in(finish, (w, d, h) => f(w, d, h, _Front.flat))),
  ShapeDesign('slats', _slats, _in(finish, (w, d, h) => f(w, d, h, _Front.slat))),
  if (glass) ShapeDesign('glass', 'ضلف زجاج', _in(finish, (w, d, h) => f(w, d, h, _Front.glass))),
];

// Seating -----------------------------------------------------------------

List<ShapePart> _modernSofa(double w, double d, double h) {
  final arm = w * 0.06 + 4;
  final seats = ((w - 2 * arm) / 75).round().clamp(1, 4);
  final each = (w - 2 * arm) / seats;
  return [
    ..._legs(w, d, 14, Finish.metal, t: 2.5, inset: 5),
    _box(0, 0, 13, w, d, 12, Finish.fabric, 2),
    _box(0, d / 2 - 7, 24, w, 14, h - 34, Finish.fabric, 3),
    for (final s in const [-1, 1]) _box(s * (w / 2 - arm / 2), 0, 24, arm, d, 32, Finish.fabric, 3),
    for (var i = 0; i < seats; i++) ...[
      _box(-w / 2 + arm + each * (i + 0.5), -6, 25, each - 0.6, d - 14, 17, Finish.fabric, 3),
      _box(-w / 2 + arm + each * (i + 0.5), d / 2 - 22, 41, each - 1, 17, h - 41, Finish.fabric, 6),
    ],
    if (seats > 1) _cushion(w / 2 - arm - 22, d / 2 - 38, 42, 42, 15, 32, Finish.soft),
  ];
}

List<ShapePart> _chester(double w, double d, double h) {
  const arm = 20.0;
  final seats = ((w - 2 * arm) / 62).round().clamp(1, 4);
  final each = (w - 2 * arm) / seats;
  final buttons = ((w - 2 * arm) / 17).floor();
  return [
    ..._turned(w, d, 11, Finish.darkWood, t: 7, inset: 4),
    _box(0, 0, 10, w - 2, d - 2, 18, Finish.fabric, 3),
    _box(0, d / 2 - 9, 26, w - 6, 16, h - 34, Finish.fabric, 4),
    _cushion(0, d / 2 - 10, h - 20, w - 2, 20, 20, Finish.fabric),
    for (final s in const [-1, 1]) ...[
      _box(s * (w / 2 - arm / 2 - 1), -1, 20, arm - 4, d - 6, h - 32, Finish.fabric, 4),
      _cushion(s * (w / 2 - arm / 2), 0, h - 21, arm, d - 2, 19, Finish.fabric),
      _ell(s * (w / 2 - arm / 2), -d / 2 + 2, h - 17, 11, 3, 11, Finish.gold),
    ],
    for (var i = 0; i < seats; i++)
      _box(-w / 2 + arm + each * (i + 0.5), -8, 27, each - 0.6, d - 20, 17, Finish.fabric, 6),
    for (var i = 0; i < buttons; i++)
      for (final z in [0.42, 0.72])
        _ell(-w / 2 + arm + 8.5 + i * 17, d / 2 - 17.6, 28 + (h - 38) * z, 3, 2, 3, Finish.dark),
  ];
}

List<ShapePart> _woodSofa(double w, double d, double h) {
  final seats = ((w - 16) / 65).round().clamp(1, 4);
  final each = (w - 16) / seats;
  final slats = (w / 12).floor();
  return [
    for (final s in const [-1, 1]) ...[
      for (final y in const [-1, 1]) _box(s * (w / 2 - 3), y * (d / 2 - 4), 0, 6, 6, 58, Finish.wood, 1.5),
      _box(s * (w / 2 - 3.5), 0, 57, 7, d, 4, Finish.wood, 1.5),
      _box(s * (w / 2 - 3), 0, 22, 3, d - 10, 6, Finish.wood, 1),
    ],
    _box(0, 0, 20, w - 10, d - 8, 7, Finish.wood, 1),
    _box(0, d / 2 - 4, h - 8, w - 6, 5, 7, Finish.wood, 1.5),
    for (var i = 0; i < slats; i++)
      _box((i - (slats - 1) / 2) * (w - 12) / slats, d / 2 - 4, 26, 3, 2.5, h - 32, Finish.wood, 0.5),
    for (var i = 0; i < seats; i++) ...[
      _box(-w / 2 + 8 + each * (i + 0.5), -4, 27, each - 1, d - 16, 15, Finish.fabric, 5),
      _cushion(-w / 2 + 8 + each * (i + 0.5), d / 2 - 16, 38, each - 2, 20, h - 40, Finish.fabric),
    ],
  ];
}

List<ShapePart> _floorSofa(double w, double d, double h) {
  final seats = (w / 75).round().clamp(1, 5);
  final each = w / seats;
  return [
    _box(0, 0, 0, w, d, 14, Finish.fabric, 3),
    for (var i = 0; i < seats; i++) ...[
      _box(-w / 2 + each * (i + 0.5), -4, 13, each - 0.8, d - 8, 18, Finish.fabric, 5),
      _box(-w / 2 + each * (i + 0.5), -d / 2 + 7, 30.6, each - 4, 5, 0.8, Finish.soft, 0),
      _cushion(-w / 2 + each * (i + 0.5), d / 2 - 13, 28, each - 2, 24, h - 28, Finish.fabric),
      _cushion(-w / 2 + each * (i + 0.5), d / 2 - 28, 30, each * 0.5, 13, h * 0.4, Finish.soft),
    ],
    for (final s in const [-1, 1]) _cylOf(s * (w / 2 - 11), -4, 30, 20, d * 0.6, 16, Finish.soft),
  ];
}

/// How deep the seat of an L-shaped sofa and how wide its side part really
/// are, once they leave room for each other.
({double seat, double leg}) cornerSizes(double w, double d, Map<String, double> o) =>
    (seat: _min(o['seat']!, d - 40), leg: _min(o['leg']!, w - 70));

/// An L-shaped sofa: a long part along the back and a side part coming
/// forward, which is a chaise longue when it has no backrest.
ShapeDesign _corner(
  String id,
  String name, {
  required Finish base,
  double lift = 0,
  bool loose = true,
}) => ShapeDesign.withOptions(id, name, (w, d, h, o) {
  const back = 22.0, arm = 16.0;
  final side = o['side'] == 0 ? -1 : 1;
  final chaise = o['back'] == 1;
  final farArm = o['arms']! < 2, legArm = o['arms'] == 0 && !chaise;
  final (:seat, :leg) = cornerSizes(w, d, o);
  final n = o['seats']!.round();
  final low = lift + 6, top = lift + 25;
  final armHeight = _min(58, h - 12) - lift - 18;
  final cushion = loose ? 18.0 : 16.0;

  // Along the long part, from the free end to where the side part starts.
  final from = farArm ? arm : 0.0, each = (w - leg - from) / n;
  double along(double fromFreeEnd) => -side * (w / 2 - fromFreeEnd);
  final seatY = d / 2 - (seat + back) / 2, seatD = seat - back;

  final legEnd = legArm ? arm : 0.0;
  final legLength = d - seat - legEnd;
  final legSeats = (legLength / 75).round().clamp(1, 3);
  final legX = side * (w / 2 - leg / 2);
  final softX = side * (w / 2 - (chaise ? 0 : back) - (leg - (chaise ? 0 : back)) / 2);
  final softW = leg - (chaise ? 0 : back);

  return [
    _box(0, d / 2 - seat / 2, low - 2, w, seat, 12, base, 1.5),
    _box(legX, -seat / 2, low - 2, leg, d - seat, 12, base, 1.5),
    _box(0, d / 2 - seat / 2, low + 9, w, seat, 11, Finish.fabric, 3),
    _box(legX, -seat / 2, low + 9, leg, d - seat, 11, Finish.fabric, 3),
    if (lift > 0)
      for (final (x, y) in [
        (along(6), d / 2 - 6),
        (along(6), d / 2 - seat + 6),
        (-along(6), d / 2 - 6),
        (-along(6), -d / 2 + 6),
        (-along(leg - 6), -d / 2 + 6),
      ])
        ShapePart(PartKind.leg, x, y, 0, 4, 4, low, Finish.darkWood),
    // Backrests and arms.
    _box(0, d / 2 - back / 2, low + 14, w, back, h - low - 14, Finish.fabric, 7),
    if (!chaise)
      _box(side * (w / 2 - back / 2), -back / 2, low + 14, back, d - back, h - low - 14, Finish.fabric, 7),
    if (farArm) _box(along(arm / 2), d / 2 - seat / 2, low + 12, arm, seat - 2, armHeight, Finish.fabric, 6),
    if (legArm) _box(legX, -d / 2 + arm / 2, low + 12, leg - 2, arm, armHeight, Finish.fabric, 6),
    // Seats.
    for (var i = 0; i < n; i++)
      _box(along(from + each * (i + 0.5)), seatY, top - 6, each - 1, seatD, cushion, Finish.fabric, 5),
    if (chaise)
      _box(softX, -back / 2, top - 6, softW - 1, d - back - 1, cushion, Finish.fabric, 5)
    else ...[
      _box(softX, seatY, top - 6, softW - 1, seatD, cushion, Finish.fabric, 5),
      for (var i = 0; i < legSeats; i++)
        _box(
          softX,
          -d / 2 + legEnd + legLength / legSeats * (i + 0.5),
          top - 6,
          softW - 1,
          legLength / legSeats - 1,
          cushion,
          Finish.fabric,
          5,
        ),
    ],
    // Loose back cushions.
    if (loose) ...[
      for (var i = 0; i < n; i++)
        _cushion(
          along(from + each * (i + 0.5)),
          d / 2 - back - 6,
          top + 9,
          each - 2,
          20,
          h - top - 7,
          Finish.fabric,
        ),
      _cushion(softX, d / 2 - back - 6, top + 9, softW - 4, 20, h - top - 7, Finish.fabric),
      if (!chaise)
        for (var i = 0; i < legSeats; i++)
          _cushion(
            side * (w / 2 - back - 6),
            -d / 2 + legEnd + legLength / legSeats * (i + 0.5),
            top + 9,
            20,
            legLength / legSeats - 2,
            h - top - 7,
            Finish.fabric,
          ),
    ],
    // Throw pillows.
    if (o['pillows']! > 0) ...[
      _cushion(along(from + 21), d / 2 - back - 21, top + 11, 40, 15, 34, Finish.soft),
      _cushion(-along((chaise ? 0 : back) + 22), d / 2 - back - 21, top + 11, 38, 15, 34, Finish.soft),
    ],
    if (o['pillows']! > 1) ...[
      _cushion(along(from + 48), d / 2 - back - 25, top + 11, 32, 13, 27, Finish.wood),
      if (!chaise)
        _cushion(side * (w / 2 - back - 21), -d / 2 + legEnd + 22, top + 11, 15, 38, 34, Finish.soft),
    ],
  ];
});

// Tables ------------------------------------------------------------------

ShapeBuilder _tableTop({required Finish top, required Finish legs, bool round = false, bool shelf = false}) =>
    (w, d, h) => [
      if (round)
        for (final sx in const [-1, 1])
          for (final sy in const [-1, 1])
            ShapePart(PartKind.leg, sx * w * 0.28, sy * d * 0.28, 0, 4, 4, h - 3, legs)
      else
        ..._legs(w, d, h - 3, legs, t: 4, inset: 1),
      round ? _cylOf(0, 0, h - 4, w, d, 4, top) : _box(0, 0, h - 4, w, d, 4, top, 1.2),
      if (shelf)
        round
            ? _cylOf(0, 0, h * 0.28, w * 0.62, d * 0.62, 2, legs)
            : _box(0, 0, h * 0.28, w - 6, d - 6, 2.5, legs, 0.5),
    ];

// Storage -----------------------------------------------------------------

List<ShapePart> _tvBench(double w, double d, _Front style) => [
  _box(0, 1, 6, w, d - 2, 40, Finish.main, 1.5),
  ..._legs(w, d, 8, Finish.dark),
  ..._fronts(w - 4, d, 9, 34, (w / 55).round().clamp(2, 5), Finish.main, drawers: true, style: style),
];

List<ShapePart> _screen(double cy, double z, double w, double h) => [
  _box(0, cy, z, w, 4, h, Finish.dark, 0.8),
  _box(0, cy - 2, z + 1.5, w - 2.5, 0.4, h - 3, Finish.screen, 0),
];

List<ShapePart> _tvUnit(double w, double d, double h, _Front style) => [
  ..._tvBench(w, d, style),
  _box(0, 6, 46, 30, 16, 2, Finish.dark, 0),
  _box(0, 6, 47, 5, 4, 8, Finish.dark, 0),
  ..._screen(6, 53, w * 0.72, h - 53),
];

List<ShapePart> _tvWall(double w, double d, double h) {
  final slats = (w / 7).floor();
  return [
    _box(0, d / 2 - 1, 0, w, 2, h, Finish.dark, 0),
    for (var i = 0; i < slats; i++)
      _box((i - (slats - 1) / 2) * w / slats, d / 2 - 2.8, 0, 4, 2.4, h, Finish.main, 0.5),
    _box(0, 0, 16, w - 10, d - 4, 26, Finish.main, 1.2),
    ..._fronts(w - 14, d - 4, 17, 24, 3, Finish.main, drawers: true),
    ..._screen(d / 2 - 7, 56, w * 0.68, h - 62),
  ];
}

ShapeBuilder _shelves({required Finish frame, required int columns, bool doors = false, bool back = true}) =>
    (w, d, h) {
      const rows = 5;
      final from = doors ? h * 0.36 : 0.0;
      final step = (h - 3 - from) / rows;
      final col = w / columns;
      return [
        for (var i = 0; i <= columns; i++)
          _box(-w / 2 + 1.5 + i * (w - 3) / columns, 0, 0, 3, d, h, frame, 0.4),
        if (back) _box(0, d / 2 - 1, 0, w, 2, h, Finish.main, 0),
        for (var i = 0; i <= rows; i++) _box(0, 0, from + i * step, w - 4, d - 1, 3, Finish.main, 0.3),
        if (doors) ..._fronts(w, d, 2, from - 2, (w / 42).round().clamp(1, 5), Finish.main),
        for (var c = 0; c < columns; c++)
          for (var i = 0; i < rows; i++)
            if ((c * 2 + i) % 4 == 3)
              _ell(
                -w / 2 + col * (c + 0.5),
                0,
                from + i * step + 3,
                _min(col * 0.4, d * 0.6),
                _min(col * 0.4, d * 0.6),
                step * 0.5,
                Finish.white,
              )
            else
              for (var k = 0; k < 4; k++)
                _box(
                  -w / 2 + col * c + 7 + k * _min(5.5, (col - 10) / 4),
                  1,
                  from + i * step + 3,
                  _min(4.5, (col - 10) / 5),
                  d * 0.6,
                  (step - 5) * (0.7 + 0.08 * k),
                  const [Finish.leaf, Finish.gold, Finish.soft, Finish.darkWood][(k + i + c) % 4],
                  0.3,
                ),
      ];
    };

double _min(double a, double b) => a < b ? a : b;

List<ShapePart> _china(double w, double d, double h, _Front style) {
  final base = h * 0.39, top = h - base - 8;
  return [
    _box(0, 1, 0, w, d - 2, base, Finish.main, 1.5),
    ..._fronts(w - 3, d, 6, base - 10, (w / 60).round().clamp(1, 4), Finish.main, style: style),
    _box(0, d / 2 - 1.5, base, w - 6, 3, top, Finish.white, 0),
    for (final s in const [-1, 1]) _box(s * (w / 2 - 5), 2, base, 4, d - 8, top, Finish.main, 0.5),
    for (final at in const [1 / 3, 2 / 3]) _box(0, 2, base + top * at, w - 12, d - 12, 1.2, Finish.glass, 0),
    for (final at in const [0, 1 / 3, 2 / 3])
      for (var i = 0; i < 5; i++)
        _cyl(
          -w / 2 + 18 + i * (w - 36) / 4,
          2,
          base + top * at + 1.3,
          8,
          11,
          i.isEven ? Finish.white : Finish.gold,
        ),
    _box(0, -d / 2 + 3, base, w - 10, 1, top, Finish.glass, 0),
    _box(0, 0, h - 9, w, d, 9, Finish.main, style == _Front.panel ? 2.5 : 0.5),
  ];
}

List<ShapePart> _sideboard(double w, double d, double h, _Front style) => [
  ..._turned(w, d, 12, style == _Front.panel ? Finish.gold : Finish.dark),
  _box(0, 1, 10, w, d - 2, h - 10, Finish.main, 1.5),
  ..._fronts(w - 4, d, 13, h - 18, (w / 42).round().clamp(2, 6), Finish.main, style: style),
];

List<ShapePart> _wardrobe(double w, double d, double h, _Front style) =>
    _cabinet(w, d, h, (w / 48).round().clamp(1, 10), style);

List<ShapePart> _mirrorWardrobe(double w, double d, double h) {
  final n = (w / 48).round().clamp(1, 10), each = w / n;
  return [
    ..._wardrobe(w, d, h, _Front.flat),
    for (var i = 0; i < n; i++)
      if (n < 3 || i > 0 && i < n - 1)
        _box(-w / 2 + each * (i + 0.5), -d / 2 + 0.3, 13, each - 7, 1, h - 26, Finish.mirror, 0),
  ];
}

ShapeBuilder _sliding(List<Finish> doors) =>
    (w, d, h) => [
      _box(0, 1.5, 0, w, d - 3, h, Finish.main, 1),
      for (var i = 0; i < doors.length; i++) ...[
        _box(
          -w / 2 + w / doors.length * (i + 0.5),
          -d / 2 + 1.6 + i % 2,
          5,
          w / doors.length,
          2.4,
          h - 10,
          doors[i],
          0.3,
        ),
        _box(-w / 2 + w / doors.length * i + 1.2, -d / 2 + 0.6, 5, 2, 1.2, h - 10, Finish.metal, 0),
      ],
    ];

List<ShapePart> _nightstand(double w, double d, double h, _Front style) => [
  ..._drawers(w, d, h, 2, style),
  if (style == _Front.panel) ...[
    _cyl(0, 3, h, 12, 2, Finish.gold),
    _cyl(0, 3, h + 1, 3, 16, Finish.gold),
    _shade(0, 3, h + 15, 24, 17),
  ],
];

ShapeBuilder _dresser(int mirror) => (w, d, h) {
  final desk = h * 0.43, size = _min(w * 0.72, h - desk - 5);
  return [
    ..._drawers(w, d, desk, 3, mirror == 0 ? _Front.panel : _Front.flat),
    if (mirror == 1) ...[
      _ell(0, d / 2 - 3, desk + 3, size, 4, size, Finish.gold),
      _ell(0, d / 2 - 4.4, desk + 6, size - 6, 2.4, size - 6, Finish.mirror),
      _box(0, d / 2 - 3, desk, 8, 4, 6, Finish.gold, 1),
    ] else ...[
      _box(0, d / 2 - 3, desk, w * 0.72, 4, h - desk, Finish.main, 1.5),
      _box(0, d / 2 - 5.2, desk + 5, w * 0.72 - 9, 1, h - desk - 10, Finish.mirror, 0),
    ],
    if (mirror == 2)
      for (final s in const [-1, 1])
        for (var i = 0; i < 5; i++)
          _ell(
            s * (w * 0.36 - 2.2),
            d / 2 - 6.4,
            desk + 6 + i * (h - desk - 16) / 4,
            4.4,
            4,
            4.4,
            Finish.lamp,
          ),
  ];
};

ShapeBuilder _chest(_Front style) =>
    (w, d, h) => _drawers(w, d, h, (h / 24).round().clamp(2, 7), style);

// Beds --------------------------------------------------------------------

List<ShapePart> _bedding(double w, double d, double z) {
  final pillows = w >= 140 ? 2 : 1, each = w / pillows;
  return [
    _box(0, -5, z, w - 5, d - 14, 20, Finish.white, 6),
    _box(0, -d * 0.16, z + 3, w - 1, d * 0.62, 20, Finish.fabric, 7),
    _box(0, d * 0.13, z + 19, w - 1.5, 24, 5.5, Finish.soft, 2.5),
    for (var i = 0; i < pillows; i++) ...[
      _cushion(-w / 2 + each * (i + 0.5), d / 2 - 31, z + 16, each * 0.84, 42, 17, Finish.white),
      _cushion(-w / 2 + each * (i + 0.5), d / 2 - 42, z + 22, each * 0.56, 28, 15, Finish.fabric),
    ],
  ];
}

List<ShapePart> _woodBed(double w, double d, double h) {
  final slats = (w / 12).floor();
  return [
    ..._legs(w, d, 18, Finish.wood, t: 7, inset: 0),
    _box(0, 0, 14, w, d, 14, Finish.wood, 1.5),
    for (final s in const [-1, 1]) _box(s * (w / 2 - 3.5), d / 2 - 3, 0, 7, 6, h, Finish.wood, 1.5),
    for (final z in [h - 10, h * 0.5]) _box(0, d / 2 - 3, z, w, 5, 8, Finish.wood, 1.5),
    for (var i = 0; i < slats; i++)
      _box((i - (slats - 1) / 2) * (w - 12) / slats, d / 2 - 3, 26, 4, 2.5, h - 34, Finish.wood, 0.5),
    ..._bedding(w, d, 27),
  ];
}

List<ShapePart> _boxBed(double w, double d, double h) => [
  _box(0, 0, 0, w, d, 32, Finish.fabric, 3),
  for (final s in const [-1, 1]) _box(s * w * 0.25, -d / 2 + 0.4, 5, w * 0.46, 0.8, 22, Finish.dark, 0),
  for (final s in const [-1, 1])
    _box(s * w * 0.25, -d / 2 + 0.9, 5.6, w * 0.46 - 1.4, 1.4, 20.8, Finish.fabric, 0.5),
  _box(0, d / 2 - 6, 20, w, 12, h - 20, Finish.fabric, 5),
  for (var i = 1; i < 4; i++) _box(0, d / 2 - 12.2, 20 + (h - 24) * i / 4, w - 6, 0.6, 1, Finish.dark, 0),
  ..._bedding(w, d, 30),
];

List<ShapePart> _metalBed(double w, double d, double h) => [
  for (final sx in const [-1, 1]) ...[
    _cyl(sx * (w / 2 - 2.5), d / 2 - 2.5, 0, 4, h - 5, Finish.dark),
    _ell(sx * (w / 2 - 2.5), d / 2 - 2.5, h - 6, 5, 5, 6, Finish.gold),
    _cyl(sx * (w / 2 - 2.5), -d / 2 + 2.5, 0, 4, 62, Finish.dark),
    _ell(sx * (w / 2 - 2.5), -d / 2 + 2.5, 60, 5, 5, 6, Finish.gold),
    _box(sx * (w / 2 - 2), 0, 22, 3, d - 6, 5, Finish.dark, 0),
  ],
  for (final (y, z) in [
    (d / 2 - 2.5, h - 12),
    (d / 2 - 2.5, 30.0),
    (-d / 2 + 2.5, 54.0),
    (-d / 2 + 2.5, 24.0),
  ])
    _box(0, y, z, w - 5, 2.5, 2.5, Finish.dark, 0.5),
  for (var i = 1; i < 8; i++) ...[
    _box(-w / 2 + i * w / 8, d / 2 - 2.5, 30, 1.6, 1.6, h - 42, Finish.dark, 0),
    _box(-w / 2 + i * w / 8, -d / 2 + 2.5, 24, 1.6, 1.6, 30, Finish.dark, 0),
  ],
  ..._bedding(w - 4, d - 4, 25),
];

// Rugs --------------------------------------------------------------------

/// Thin layers, each a little above the one before.
ShapePart _layer(
  double cx,
  double cy,
  double w,
  double d,
  double h,
  int level,
  Finish f, {
  bool oval = false,
}) => ShapePart(oval ? PartKind.cylinder : PartKind.box, cx, cy, h * 0.2 * level, w, d, h, f);

List<ShapePart> _fringe(double w, double d, double h) => [
  for (final s in const [-1, 1]) _box(0, s * (d / 2 - 1.5), 0, w - 4, 3, h * 0.4, Finish.soft, 0),
];

/// A diamond in woven steps, as on a kilim.
List<ShapePart> _diamond(double cx, double cy, double w, double d, double h, int level, Finish f) => [
  for (var i = 0; i < 5; i++)
    _layer(cx, cy, w * (i + 0.6) / 5, d * (5 - i) / 5, h * (1 + 0.004 * i), level, f),
];

List<ShapePart> _kilim(double w, double d, double h) {
  final n = (w / 55).round().clamp(1, 8), each = (w - 24) / n;
  final inner = d > 90 ? d - 58 : d * 0.36;
  return [
    _layer(0, 0, w, d - 6, h, 0, Finish.main),
    ..._fringe(w, d, h),
    for (final s in const [-1, 1]) ...[
      _layer(0, s * (d / 2 - 14), w - 10, 6, h, 1, Finish.soft),
      _layer(0, s * (d / 2 - 22), w - 10, 3, h, 1, Finish.gold),
    ],
    for (var i = 0; i < n; i++) ...[
      ..._diamond((i - (n - 1) / 2) * each, 0, each * 0.95, inner, h, 1, Finish.soft),
      ..._diamond((i - (n - 1) / 2) * each, 0, each * 0.6, inner * 0.63, h, 2, Finish.dark),
      ..._diamond((i - (n - 1) / 2) * each, 0, each * 0.3, inner * 0.32, h, 3, Finish.gold),
    ],
  ];
}

List<ShapePart> _stripes(double w, double d, double h) {
  final n = (w / 14).floor() | 1;
  return [
    _layer(0, 0, w, d - 6, h, 0, Finish.main),
    ..._fringe(w, d, h),
    for (var i = 1; i < n; i += 2)
      _layer(-w / 2 + w / n * (i + 0.5), 0, w / n * (i % 4 == 1 ? 1 : 0.4), d - 6, h, 1, Finish.soft),
  ];
}

List<ShapePart> _checks(double w, double d, double h) {
  final nx = (w / 26).round().clamp(2, 14), ny = (d / 26).round().clamp(2, 14);
  final cw = (w - 8) / nx, cd = (d - 8) / ny;
  return [
    _layer(0, 0, w, d, h, 0, Finish.main),
    for (var i = 0; i < nx; i++)
      for (var j = 0; j < ny; j++)
        if ((i + j).isEven)
          _layer((i - (nx - 1) / 2) * cw, (j - (ny - 1) / 2) * cd, cw, cd, h, 1, Finish.soft),
  ];
}

List<ShapePart> _blocks(double w, double d, double h) => [
  _layer(0, 0, w, d, h, 0, Finish.main),
  _layer(-w * 0.26, d * 0.2, w * 0.44, d * 0.56, h, 1, Finish.soft),
  _layer(w * 0.2, -d * 0.24, w * 0.52, d * 0.44, h, 2, Finish.gold),
  _layer(w * 0.3, d * 0.24, w * 0.3, d * 0.4, h, 3, Finish.dark, oval: true),
  _layer(-w * 0.22, -d * 0.2, w * 0.3, d * 0.42, h, 3, Finish.soft, oval: true),
  for (var i = 0; i < 4; i++) _layer(w * 0.02, d * (0.1 + 0.08 * i), w * 0.3, 1.6, h, 4, Finish.dark),
];

List<ShapePart> _rings(double w, double d, double h) => [
  for (final (i, (k, f)) in const [
    (1.0, Finish.soft),
    (0.95, Finish.main),
    (0.74, Finish.gold),
    (0.7, Finish.main),
    (0.45, Finish.soft),
    (0.4, Finish.main),
    (0.16, Finish.gold),
  ].indexed)
    _layer(0, 0, w * k, d * k, h, i, f, oval: true),
];

List<ShapePart> _flower(double w, double d, double h) => [
  for (final (x, y) in const [
    (0.0, 0.3),
    (0.0, -0.3),
    (0.3, 0.0),
    (-0.3, 0.0),
    (0.21, 0.21),
    (-0.21, 0.21),
    (0.21, -0.21),
    (-0.21, -0.21),
  ])
    _layer(x * w, y * d, w * 0.4, d * 0.4, h, 0, Finish.main, oval: true),
  _layer(0, 0, w * 0.6, d * 0.6, h, 1, Finish.main, oval: true),
  _layer(0, 0, w * 0.34, d * 0.34, h, 2, Finish.gold, oval: true),
  _layer(0, 0, w * 0.27, d * 0.27, h, 3, Finish.soft, oval: true),
];

List<ShapePart> _shaggy(double w, double d, double h) => [_box(0, 0, 0, w, d, h * 2.5, Finish.main, h * 1.2)];

// Kitchen and appliances --------------------------------------------------

ShapeBuilder _sink(_Front style) =>
    (w, d, h) => [
      ..._counter(w, d, h, (w / 50).round().clamp(1, 4), style),
      _box(-w * 0.12, -2, h - 0.6, w * 0.55, d * 0.64, 1.2, Finish.metal, 0.4),
      _box(-w * 0.12, -2, h + 0.3, w * 0.48, d * 0.54, 0.6, Finish.dark, 0),
      _cyl(-w * 0.12, d / 2 - 8, h, 4, 26, Finish.metal),
      _box(-w * 0.12, d / 2 - 17, h + 24, 3, 20, 3, Finish.metal, 1),
    ];

List<ShapePart> _wallCabinet(double w, double d, double h, _Front style) => [
  _box(0, 1, 0, w, d - 2, h, Finish.main, 0.6),
  ..._fronts(w, d, 0.5, h - 1, (w / 42).round().clamp(1, 5), Finish.main, style: style),
];

/// A body with one or two dark handles per door. [split] is where the doors part.
ShapeBuilder _fridge({required double split, bool twin = false, bool water = false}) =>
    (w, d, h) => [
      _box(0, 1.5, 2, w, d - 5, h - 2, Finish.main, 2),
      for (final s in twin ? const [-1, 1] : const [0]) ...[
        _box(
          s * w / 4,
          -d / 2 + 2,
          h * split + 1,
          (twin ? w / 2 : w) - 1,
          4,
          h * (1 - split) - 3,
          Finish.main,
          1.2,
        ),
        _box(twin ? s * 4.0 : -w / 2 + 6, -d / 2 + 0.5, h * (split + 0.12), 2, 1, h * 0.3, Finish.dark, 0),
      ],
      if (split > 0.05) ...[
        _box(0, -d / 2 + 2, 4, w - 1, 4, h * split - 4, Finish.main, 1.2),
        _box(0, -d / 2 + 0.5, h * split - 7, w * 0.6, 1, 2, Finish.dark, 0),
      ],
      if (water) _box(-w / 4, -d / 2 + 0.4, h * 0.55, w * 0.22, 0.8, h * 0.16, Finish.dark, 0),
    ];

List<ShapePart> _topLoader(double w, double d, double h) => [
  _box(0, 0, 0, w, d, h - 6, Finish.main, 2.5),
  _box(0, -4, h - 7, w - 3, d - 16, 3, Finish.dark, 1),
  _box(0, -4, h - 5, w - 14, d - 24, 1.6, Finish.glass, 0),
  _box(0, d / 2 - 6, h - 7, w - 1, 12, 7, Finish.main, 2),
  for (final x in const [-0.28, 0.0, 0.28]) _cyl(x * w, d / 2 - 6, h - 0.6, 5, 0.6, Finish.metal),
];

List<ShapePart> _twinTub(double w, double d, double h) => [
  _box(0, 0, 0, w, d, h - 12, Finish.main, 2),
  _box(-w * 0.17, -4, h - 13, w * 0.58, d - 12, 3, Finish.glass, 1),
  _box(w * 0.31, -4, h - 13, w * 0.32, d - 12, 3, Finish.dark, 1),
  _box(0, d / 2 - 5, h - 13, w, 10, 13, Finish.main, 2),
  for (final x in const [-0.3, 0.0, 0.3]) _box(x * w, d / 2 - 10.4, h - 8, 5, 1, 5, Finish.dark, 0.4),
];

List<ShapePart> _slats2(double w, double y, double z0, double z1, double step, Finish f) => [
  for (var z = z0; z < z1; z += step) _box(0, y, z, w, 1, 1.2, f, 0),
];

ShapeBuilder _tv({required bool stand, required bool frame}) =>
    (w, d, h) => [
      if (stand) ...[
        for (final s in const [-1, 1]) _box(s * w * 0.32, 0, 0, 3, d, 2, Finish.main, 0.5),
        for (final s in const [-1, 1]) _box(s * w * 0.32, 0, 1, 3, 3, 8, Finish.main, 0.5),
        _box(0, 0, 7, w, 4, h - 7, Finish.main, 0.6),
        _box(0, -2, 8.5, w - 2, 0.5, h - 10, Finish.screen, 0),
      ] else ...[
        _box(0, 0, 0, w, d * 0.8, h, frame ? Finish.gold : Finish.main, 0.8),
        _box(0, -d * 0.4, frame ? 4 : 1.2, w - (frame ? 8 : 2), 0.6, h - (frame ? 8 : 2.6), Finish.screen, 0),
      ],
    ];

ShapeBuilder _microwave({required bool oven}) =>
    (w, d, h) => [
      for (final s in const [-1, 1]) _box(s * w * 0.4, 0, 0, 4, d * 0.7, 1.5, Finish.dark, 0),
      _box(0, 0.6, 1.2, w, d - 1.2, h - 1.2, Finish.main, 1),
      if (oven) ...[
        _box(0, -d / 2 + 0.7, 4, w - 5, 1.4, h - 13, Finish.dark, 0.5),
        _box(0, -d / 2 + 0.3, h - 9, w * 0.7, 0.6, 1.4, Finish.metal, 0),
        for (var i = 0; i < 4; i++)
          _box((i - 1.5) * w * 0.2, -d / 2 + 0.4, h - 6, 3, 0.8, 3, Finish.metal, 0),
      ] else ...[
        _box(-w * 0.12, -d / 2 + 0.7, 3, w * 0.7, 1.4, h - 5, Finish.dark, 0.5),
        _box(w * 0.37, -d / 2 + 0.7, h * 0.72, w * 0.18, 1.2, h * 0.16, Finish.screen, 0),
        for (var i = 0; i < 3; i++)
          _box(w * 0.37, -d / 2 + 0.7, h * (0.16 + 0.17 * i), w * 0.16, 1.2, h * 0.09, Finish.metal, 0),
      ],
    ];

ShapeBuilder _oven({required bool wide}) =>
    (w, d, h) => [
      _box(0, 1, 0, w, d - 2, h, Finish.main, 0.6),
      _box(0, -d / 2 + 1, wide ? 3 : h * 0.06, w - 4, 2, h * 0.7, Finish.dark, 0.6),
      _box(0, -d / 2 + 0.4, h * 0.7, w - 12, 0.8, 1.8, Finish.metal, 0),
      if (wide)
        _box(0, -d / 2 + 0.7, h * 0.84, w * 0.4, 1.2, h * 0.08, Finish.screen, 0)
      else
        for (var i = 0; i < 4; i++) _ell((i - 1.5) * w * 0.2, -d / 2 + 1, h * 0.83, 4, 2, 4, Finish.metal),
    ];

List<ShapePart> _onBase(double w, double d, List<ShapePart> parts) => [
  _box(0, 0, 0, w, d, 2, Finish.dark, 0.6),
  ...parts,
];

final _kettle = <ShapeDesign>[
  ShapeDesign(
    'electric',
    'كهرباء',
    (w, d, h) => [
      _cyl(-w * 0.12, 0, 0, w * 0.76, 2, Finish.dark),
      ShapePart(PartKind.shade, -w * 0.12, 0, 2, w * 0.74, d * 0.9, h - 5, Finish.main),
      _ell(-w * 0.12, 0, h - 5, w * 0.4, d * 0.5, 5, Finish.dark),
      _box(w * 0.42, 0, h * 0.25, 2.5, 2.5, h * 0.6, Finish.dark, 0.8),
      for (final z in [0.25, 0.8]) _box(w * 0.3, 0, h * z, w * 0.24, 2.5, 2, Finish.dark, 0.6),
    ],
  ),
  ShapeDesign(
    'glass',
    'زجاج',
    (w, d, h) => [
      _cyl(-w * 0.12, 0, 0, w * 0.76, 3, Finish.main),
      _cyl(-w * 0.12, 0, 3, w * 0.7, h - 8, Finish.glass),
      _cyl(-w * 0.12, 0, h - 5, w * 0.72, 4, Finish.main),
      _box(w * 0.4, 0, h * 0.2, 2.5, 2.5, h * 0.7, Finish.dark, 0.8),
      _box(w * 0.28, 0, h * 0.84, w * 0.26, 2.5, 2.5, Finish.dark, 0.8),
    ],
  ),
];

/// Every design by shape name; the first one is the default. The names are
/// what catalog.json refers to.
final Map<String, List<ShapeDesign>> shapeDesigns = {
  'sofa': [
    ShapeDesign('classic', _classic, (w, d, h) => _seating(w, d, h, frame: Finish.darkWood)),
    ShapeDesign('modern', _modern, _modernSofa),
    ShapeDesign('chester', 'شيسترفيلد', _chester),
    ShapeDesign('wood', 'خشب بمخدات', _woodSofa),
    ShapeDesign('floor', 'قعدة عربي', _floorSofa),
  ],
  'gilded_seat': [
    ShapeDesign('gilded', 'مدهب', _gilded),
    ShapeDesign('wood', 'خشب محفور', _swap({Finish.gold: Finish.darkWood}, _gilded)),
    ShapeDesign(
      'neo',
      'نيو كلاسيك',
      (w, d, h) => [
        for (final p in _chester(w, d, h * 0.86)) p.finish == Finish.darkWood ? p.withFinish(Finish.gold) : p,
        _box(0, d / 2 - 6, h * 0.86 - 6, w * 0.8, 8, h * 0.14 + 6, Finish.fabric, 3.5),
        _box(0, d / 2 - 6, h - 2.4, w * 0.6, 8.6, 2.4, Finish.gold, 1),
      ],
    ),
  ],
  'corner_sofa': [
    _corner('classic', _classic, base: Finish.fabric),
    _corner('modern', _modern, base: Finish.metal, loose: false),
    _corner('wood', 'قاعدة خشب', base: Finish.wood),
    _corner('raised', 'على رجول', base: Finish.fabric, lift: 9),
  ],
  'table': [
    ShapeDesign(
      'wood',
      _classic,
      _in(
        Finish.grain,
        (w, d, h) => [..._legs(w, d, h - 3, Finish.wood), _box(0, 0, h - 4, w, d, 4, Finish.main, 1.5)],
      ),
    ),
    ShapeDesign(
      'shelf',
      'برف تحت',
      _in(Finish.grain, _tableTop(top: Finish.main, legs: Finish.main, shelf: true)),
    ),
    ShapeDesign(
      'round',
      'مدورة',
      _in(Finish.grain, _tableTop(top: Finish.main, legs: Finish.main, round: true, shelf: true)),
    ),
    ShapeDesign('glass', 'زجاج ومعدن', _tableTop(top: Finish.glass, legs: Finish.main, shelf: true)),
    ShapeDesign('marble', 'رخام ودهبي', _tableTop(top: Finish.marble, legs: Finish.gold), color: 0xFFEFEBE4),
    ShapeDesign(
      'drawer',
      'بأدراج',
      _in(
        Finish.grain,
        (w, d, h) => [
          ..._legs(w, d, h * 0.45, Finish.darkWood, t: 4, inset: 3),
          _box(0, 1, h * 0.4, w - 3, d - 3, h * 0.6 - 3, Finish.main, 1),
          for (final s in const [-1, 1]) ...[
            _box(s * w * 0.24, -d / 2 + 1.2, h * 0.46, w * 0.44, 2, h * 0.4, Finish.main, 0.6),
            _box(s * w * 0.24, -d / 2 + 0.6, h * 0.65, 14, 1, 1.6, Finish.gold, 0.3),
          ],
          _box(0, 0, h - 4, w, d, 4, Finish.main, 1.2),
        ],
      ),
    ),
    ShapeDesign(
      'slab',
      'لوح خشب ومعدن',
      _in(
        Finish.grain,
        (w, d, h) => [
          for (final s in const [-1, 1]) ...[
            _box(s * w * 0.34, -d * 0.36, 0, 5, 3, h - 5, Finish.dark, 0.3),
            _box(s * w * 0.34, d * 0.36, 0, 5, 3, h - 5, Finish.dark, 0.3),
            _box(s * w * 0.34, 0, 0, 5, d * 0.74, 3, Finish.dark, 0.3),
            _box(s * w * 0.34, 0, h - 8, 5, d * 0.74, 3, Finish.dark, 0.3),
          ],
          _box(0, 0, h - 6, w, d, 6, Finish.main, 2.5),
        ],
      ),
    ),
  ],
  'nest_tables': [
    for (final (id, name, top, legs, round, color) in const [
      ('round', 'مدورة خشب', Finish.grain, Finish.dark, true, null),
      ('marble', 'رخام ودهبي', Finish.marble, Finish.gold, true, 0xFFEFEBE4),
      ('square', 'مربعة', Finish.grain, Finish.dark, false, null),
    ])
      ShapeDesign(id, name, (w, d, h) {
        List<ShapePart> one(double cx, double cy, double tw, double td, double th) => [
          for (final p in _tableTop(top: top, legs: legs, round: round)(tw, td, th))
            ShapePart(p.kind, p.cx + cx, p.cy + cy, p.z, p.w, p.d, p.h, p.finish, p.bevel),
        ];
        return [
          ...one(-w * 0.17, d * 0.12, w * 0.66, d * 0.76, h),
          ...one(w * 0.24, -d * 0.2, w * 0.52, d * 0.6, h * 0.76),
        ];
      }, color: color),
  ],
  'console': [
    ShapeDesign(
      'classic',
      _classic,
      _in(
        Finish.grain,
        (w, d, h) => [
          ..._legs(w, d, h - 3, Finish.main, t: 4.5, inset: 1),
          _box(0, 1, h - 19, w - 5, d - 4, 16, Finish.main, 0.8),
          for (final s in const [-1, 1]) ...[
            _box(s * w * 0.235, -d / 2 + 1.2, h - 17, w * 0.43, 2, 12, Finish.main, 0.6),
            _box(s * w * 0.235, -d / 2 + 0.6, h - 12, 12, 1, 1.6, Finish.gold, 0.3),
          ],
          _box(0, 0, h * 0.2, w - 5, d - 5, 2.5, Finish.main, 0.6),
          _box(0, 0, h - 3.5, w, d, 3.5, Finish.main, 1.2),
        ],
      ),
    ),
    ShapeDesign(
      'metal',
      'خشب ومعدن',
      _in(Finish.grain, _tableTop(top: Finish.main, legs: Finish.dark, shelf: true)),
    ),
    ShapeDesign('marble', 'رخام ودهبي', _tableTop(top: Finish.marble, legs: Finish.gold), color: 0xFFEFEBE4),
    ShapeDesign(
      'columns',
      'عمودين',
      (w, d, h) => [
        for (final s in const [-1, 1]) _cylOf(s * w * 0.32, 0, 0, w * 0.2, d * 0.72, h - 4, Finish.main),
        _box(0, 0, h - 5, w, d, 5, Finish.main, 2),
      ],
    ),
  ],
  'accent_table': [
    ShapeDesign(
      'mushroom',
      'مشروم',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.62, d * 0.62, 4, Finish.main),
        _cylOf(0, 0, 3, w * 0.36, d * 0.36, h - 8, Finish.main),
        _cylOf(0, 0, h - 6, w, d, 6, Finish.main),
      ],
    ),
    ShapeDesign(
      'tray',
      'صينية دهبي',
      (w, d, h) => [
        for (final (x, y) in const [(-0.26, -0.26), (0.26, -0.26), (-0.26, 0.26), (0.26, 0.26)])
          _cyl(x * w, y * d, 0, 2, h - 5, Finish.gold),
        _cylOf(0, 0, h - 6, w, d, 5, Finish.gold),
        _cylOf(0, 0, h - 1.2, w * 0.92, d * 0.92, 1.2, Finish.main),
      ],
    ),
    ShapeDesign(
      'cube',
      'مكعب مفتوح',
      _in(
        Finish.grain,
        (w, d, h) => [
          _box(0, 0, 0, w, d, 3, Finish.main, 0.5),
          for (final s in const [-1, 1]) _box(s * (w / 2 - 1.5), 0, 2, 3, d, h - 4, Finish.main, 0.5),
          _box(0, d / 2 - 1, 2, w - 4, 2, h - 4, Finish.main, 0.3),
          _box(0, 0, h - 3, w, d, 3, Finish.main, 0.5),
          for (final (i, c) in const [Finish.wood, Finish.soft, Finish.leaf].indexed)
            _box(-w * 0.28 + i * 4.2, d * 0.1, 3, 3.4, d * 0.55, h * 0.5, c, 0.3),
        ],
      ),
    ),
    ShapeDesign(
      'stump',
      'جذع شجرة',
      _in(
        Finish.grain,
        (w, d, h) => [
          _cylOf(0, 0, 0, w * 0.94, d * 0.94, h - 3, Finish.main),
          _cylOf(0, 0, h - 4, w, d, 4, Finish.main),
        ],
      ),
    ),
  ],
  'round_table': [
    ShapeDesign(
      'pedestal',
      'رجل واحدة',
      _in(
        Finish.grain,
        (w, d, h) => [
          _cyl(0, 0, 0, w * 0.5, 3, Finish.metal),
          _cyl(0, 0, 2, 6, h - 4, Finish.metal),
          _cyl(0, 0, h - 3, w, 3, Finish.main),
        ],
      ),
    ),
    ShapeDesign(
      'wood',
      'أربع رجول',
      _in(Finish.grain, _tableTop(top: Finish.main, legs: Finish.main, round: true)),
    ),
    ShapeDesign(
      'square',
      'مربعة',
      _in(Finish.grain, _tableTop(top: Finish.main, legs: Finish.main, shelf: true)),
    ),
    ShapeDesign(
      'drum',
      'رخام ودهبي',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.8, d * 0.8, 2, Finish.gold),
        ShapePart(PartKind.leg, 0, 0, 1, w * 0.62, d * 0.62, h - 4, Finish.gold),
        _cylOf(0, 0, h - 4, w, d, 4, Finish.marble),
      ],
      color: 0xFFEFEBE4,
    ),
  ],
  'dining_set': [
    ShapeDesign('classic', _classic, _dining),
    ShapeDesign('modern', _modern, (w, d, h) => _dining(w, d, h, chair: _Chair.metal)),
    ShapeDesign(
      'padded',
      'كراسي منجدة ورخام',
      (w, d, h) => _dining(w, d, h, chair: _Chair.padded, top: Finish.stone),
    ),
    ShapeDesign('oval', 'ترابيزة بيضاوي', (w, d, h) => _dining(w, d, h, chair: _Chair.padded, round: true)),
  ],
  'chair': [
    for (final (id, name, style) in const [
      ('classic', _classic, _Chair.classic),
      ('padded', 'منجد', _Chair.padded),
      ('metal', 'معدن', _Chair.metal),
    ])
      ShapeDesign(id, name, (w, d, h) => _fit(_chairParts(style), 44, 44, 92, w, d, h)),
    ShapeDesign(
      'stool',
      'من غير ضهر',
      (w, d, h) => [
        ..._turned(w * 0.9, d * 0.9, h * 0.46, Finish.wood, t: 4, inset: 0),
        _cylOf(0, 0, h * 0.44, w * 0.95, d * 0.95, 7, Finish.fabric),
      ],
    ),
    ShapeDesign(
      'office',
      'مكتب بعجل',
      (w, d, h) => [
        _cylOf(0, 0, 3, w * 0.12, d * 0.12, h * 0.42, Finish.metal),
        _box(0, 0, 3, w * 0.95, 4, 3, Finish.dark, 1),
        _box(0, 0, 3, 4, d * 0.95, 3, Finish.dark, 1),
        for (final (x, y) in const [(-1, 0), (1, 0), (0, -1), (0, 1)])
          _ell(x * (w / 2 - 3), y * (d / 2 - 3), 0, 5, 5, 5, Finish.dark),
        _box(0, -1, h * 0.46, w, d - 6, 8, Finish.fabric, 3.5),
        _box(0, d / 2 - 5, h * 0.52, 5, 4, h * 0.2, Finish.dark, 0),
        _box(0, d / 2 - 6, h * 0.62, w * 0.9, 6, h * 0.38, Finish.fabric, 2.9),
        for (final s in const [-1, 1]) _box(s * (w / 2 - 2.5), 0, h * 0.68, 5, d * 0.5, 3, Finish.dark, 1.2),
      ],
    ),
  ],
  'tv_unit': [..._fronted(_tvUnit), ShapeDesign('wall', 'تجليد حيطة', _in(Finish.grain, _tvWall))],
  'media_unit': [
    ..._fronted((w, d, h, style) => _fitH(_tvBench(w, d, style), 46, h)),
    ShapeDesign(
      'floating',
      'معلقة',
      _in(
        Finish.grain,
        (w, d, h) => [
          _box(0, 0, h * 0.4, w, d, h * 0.6, Finish.main, 1),
          ..._fronts(w - 3, d, h * 0.42, h * 0.56, (w / 60).round().clamp(2, 5), Finish.main),
        ],
      ),
    ),
  ],
  'bookshelf': [
    ShapeDesign('classic', _classic, _in(Finish.grain, _shelves(frame: Finish.main, columns: 1))),
    ShapeDesign(
      'metal',
      'معدن مفتوحة',
      _in(Finish.grain, _shelves(frame: Finish.dark, columns: 1, back: false)),
    ),
    ShapeDesign('cubes', 'مربعات', _in(Finish.grain, _shelves(frame: Finish.main, columns: 3))),
    ShapeDesign(
      'doors',
      'بضلف تحت',
      _in(Finish.grain, _shelves(frame: Finish.main, columns: 2, doors: true)),
    ),
  ],
  'china_cabinet': _fronted(_china),
  'sideboard': _fronted(_sideboard, glass: true),
  'bed': [
    ShapeDesign('padded', 'ضهر منجد', _bed),
    ShapeDesign('wood', 'خشب', _woodBed),
    ShapeDesign('storage', 'بسحارة', _boxBed),
    ShapeDesign('metal', 'معدن', _metalBed),
  ],
  'bunk_bed': [
    ShapeDesign('wood', 'خشب', _bunk),
    ShapeDesign('metal', 'معدن', _swap({Finish.wood: Finish.metal}, _bunk)),
  ],
  'wardrobe': [
    ..._fronted(_wardrobe, glass: true),
    ShapeDesign('mirror', 'بمرايات', _in(Finish.grain, _mirrorWardrobe)),
  ],
  'sliding_wardrobe': [
    ShapeDesign('half', 'ضلفة مراية', _in(Finish.grain, _sliding(const [Finish.main, Finish.mirror]))),
    ShapeDesign('plain', 'سادة', _in(Finish.grain, _sliding(const [Finish.main, Finish.main]))),
    ShapeDesign('mirror', 'مراية كاملة', _in(Finish.grain, _sliding(const [Finish.mirror, Finish.mirror]))),
    ShapeDesign(
      'three',
      '٣ ضلف',
      _in(Finish.grain, _sliding(const [Finish.main, Finish.mirror, Finish.main])),
    ),
    ShapeDesign('smoked', 'زجاج أسود', _in(Finish.grain, _sliding(const [Finish.dark, Finish.main]))),
  ],
  'nightstand': [
    ..._fronted(_nightstand),
    ShapeDesign(
      'round',
      'مدور',
      _in(
        Finish.grain,
        (w, d, h) => [
          _cylOf(0, 0, 0, w * 0.7, d * 0.7, 4, Finish.dark),
          _cylOf(0, 0, 3, w, d, h - 5, Finish.main),
          _cylOf(0, 0, h - 3, w, d, 3, Finish.stone),
          _box(0, -d / 2 + 0.6, h * 0.55, 12, 1.2, 1.6, Finish.gold, 0),
        ],
      ),
    ),
  ],
  'dresser': [
    ShapeDesign('classic', _classic, _in(Finish.grain, _dresser(0))),
    ShapeDesign('round', 'مراية مدورة', _in(Finish.grain, _dresser(1))),
    ShapeDesign('lights', 'مراية بلمبات', _in(Finish.grain, _dresser(2))),
  ],
  'chest': _fronted((w, d, h, style) => _chest(style)(w, d, h)),
  'desk': [
    ShapeDesign(
      'screen',
      'بشاشة وأدراج',
      _in(
        Finish.grain,
        (w, d, h) => [
          _box(0, 0, h - 3, w, d, 3, Finish.main, 0.8),
          _box(-w / 2 + 2, 0, 0, 3, d - 4, h - 3, Finish.main, 0.5),
          _box(w / 2 - 20, 1, 0, 38, d - 4, h - 3, Finish.main, 0.8),
          for (var i = 0; i < 3; i++)
            _box(w / 2 - 20, -d / 2 + 2.5, 5.0 + i * 22, 35, 2, 20, Finish.white, 0.5),
          _box(-w * 0.12, d / 2 - 14, h, 44, 3, 32, Finish.dark, 0.8),
        ],
      ),
    ),
    ShapeDesign(
      'simple',
      'بسيط',
      _in(
        Finish.grain,
        (w, d, h) => [
          ..._legs(w, d, h - 3, Finish.dark, t: 4, inset: 0),
          _box(0, 0, h - 3, w, d, 3, Finish.main, 0.8),
          _box(w * 0.24, 0, h - 14, w * 0.42, d - 8, 11, Finish.main, 0.5),
        ],
      ),
    ),
    ShapeDesign(
      'shelves',
      'برفوف فوق',
      _in(
        Finish.grain,
        (w, d, h) => [
          for (final s in const [-1, 1]) _box(s * (w / 2 - 1.5), 0, 0, 3, d, h - 3, Finish.main, 0.4),
          _box(0, 0, h - 3, w, d, 3, Finish.main, 0.8),
          for (final s in const [-1, 1]) _box(s * (w / 2 - 1.5), d / 2 - 11, h, 3, 22, 60, Finish.main, 0.4),
          for (final z in const [28.0, 57.0]) _box(0, d / 2 - 11, h + z, w, 22, 3, Finish.main, 0.4),
          for (var k = 0; k < 6; k++)
            _box(
              -w / 2 + 10 + k * 5,
              d / 2 - 11,
              h + 31,
              4,
              15,
              16 + k % 3 * 3,
              k.isEven ? Finish.soft : Finish.leaf,
              0.3,
            ),
        ],
      ),
    ),
  ],
  'base_cabinet': _fronted(
    (w, d, h, style) => _counter(w, d, h, (w / 42).round().clamp(1, 5), style),
    finish: Finish.main,
  ),
  'sink_cabinet': _fronted((w, d, h, style) => _sink(style)(w, d, h), finish: Finish.main),
  'wall_cabinet': _fronted(_wallCabinet, finish: Finish.main, glass: true),
  'stove': [
    ShapeDesign(
      'steel',
      'ستانلس',
      _in(
        Finish.steel,
        (w, d, h) => [
          _box(0, 0, 0, w, d - 2, h - 3, Finish.main, 1),
          _box(0, -d / 2 + 1, 18, w - 8, 2, h - 40, Finish.dark, 0.8),
          _box(0, -d / 2 + 0.6, h - 20, w - 12, 1.2, 2, Finish.metal, 0),
          _box(0, 0, h - 4, w, d, 3, Finish.metal, 0.6),
          for (final x in w >= 80 ? const [-0.32, 0.0, 0.32] : const [-0.24, 0.24])
            for (final y in const [-0.22, 0.2]) ...[
              _cyl(x * w, y * d, h - 1.4, 17, 1.6, Finish.dark),
              _cyl(x * w, y * d, h - 1, 8, 2, Finish.gold),
            ],
          for (var i = 0; i < 5; i++)
            _box(-w * 0.32 + i * w * 0.16, -d / 2 + 0.5, h - 12, 4, 1, 4, Finish.dark, 0),
        ],
      ),
    ),
    ShapeDesign(
      'enamel',
      'ملون',
      (w, d, h) => [
        _box(0, 0, 0, w, d - 2, h - 3, Finish.main, 1),
        _box(0, -d / 2 + 1, 18, w - 8, 2, h - 40, Finish.dark, 0.8),
        _box(0, -d / 2 + 0.6, h - 20, w - 12, 1.2, 2, Finish.metal, 0),
        _box(0, 0, h - 4, w, d, 3, Finish.metal, 0.6),
        for (final x in w >= 80 ? const [-0.32, 0.0, 0.32] : const [-0.24, 0.24])
          for (final y in const [-0.22, 0.2]) ...[
            _cyl(x * w, y * d, h - 1.4, 17, 1.6, Finish.dark),
            _cyl(x * w, y * d, h - 1, 8, 2, Finish.gold),
          ],
        for (var i = 0; i < 5; i++)
          _box(-w * 0.32 + i * w * 0.16, -d / 2 + 0.5, h - 12, 4, 1, 4, Finish.dark, 0),
      ],
    ),
    ShapeDesign(
      'ceramic',
      'سيراميك من غير نار',
      (w, d, h) => [
        _box(0, 0, 0, w, d - 2, h - 2, Finish.main, 1),
        _box(0, -d / 2 + 1, 12, w - 6, 2, h - 32, Finish.dark, 0.8),
        _box(0, -d / 2 + 0.6, h - 19, w - 12, 1.2, 2, Finish.metal, 0),
        _box(0, 0, h - 2, w, d, 1.6, Finish.dark, 0.3),
        for (final x in const [-0.24, 0.24])
          for (final (y, k) in const [(-0.2, 0.3), (0.22, 0.24)]) ...[
            _cyl(x * w, y * d, h - 0.7, w * k, 0.5, Finish.metal),
            _cyl(x * w, y * d, h - 0.6, w * k - 2, 0.5, Finish.dark),
          ],
        _box(0, -d / 2 + 0.6, h - 10, w * 0.3, 1, 4, Finish.screen, 0),
      ],
    ),
  ],
  'hood': [
    ShapeDesign(
      'chimney',
      'مدخنة',
      _in(
        Finish.steel,
        (w, d, h) => [
          _box(0, 0, 0, w, d, 8, Finish.main, 1),
          _box(0, d / 2 - 14, 7, 28, 26, h - 7, Finish.main, 0.8),
        ],
      ),
    ),
    ShapeDesign(
      'pyramid',
      'هرمي',
      _in(
        Finish.steel,
        (w, d, h) => [
          _box(0, 0, 0, w, d, 5, Finish.main, 0.6),
          for (var i = 0; i < 6; i++)
            _box(
              0,
              i * d * 0.035,
              5 + i * 3.4,
              w * (0.94 - i * 0.09),
              d * (0.92 - i * 0.07),
              3.6,
              Finish.main,
              0.2,
            ),
          _box(0, d / 2 - 14, 24, 28, 26, h - 24, Finish.main, 0.8),
        ],
      ),
    ),
    ShapeDesign(
      'glass',
      'زجاج',
      _in(
        Finish.steel,
        (w, d, h) => [
          _box(0, 0, 4, w, d, 1.2, Finish.glass, 0),
          _box(0, d * 0.12, 0, w * 0.6, d * 0.7, 5, Finish.main, 0.8),
          _box(0, d / 2 - 14, 5, 26, 24, h - 5, Finish.main, 0.8),
        ],
      ),
    ),
  ],
  'fridge': [
    ShapeDesign(
      'top',
      'فريزر فوق',
      _in(
        Finish.steel,
        (w, d, h) => [
          _box(0, 1.5, 2, w, d - 5, h - 2, Finish.main, 2),
          _box(0, -d / 2 + 2, 4, w - 1, 4, h * 0.62, Finish.main, 1.5),
          _box(0, -d / 2 + 2, h * 0.62 + 6, w - 1, 4, h * 0.38 - 8, Finish.main, 1.5),
          _box(-w / 2 + 6, -d / 2 + 0.5, h * 0.36, 2, 1, h * 0.22, Finish.dark, 0),
          _box(-w / 2 + 6, -d / 2 + 0.5, h * 0.68, 2, 1, h * 0.14, Finish.dark, 0),
        ],
      ),
    ),
    ShapeDesign('bottom', 'فريزر تحت', _in(Finish.steel, _fridge(split: 0.36))),
    ShapeDesign('twin', 'بابين جنب بعض', _in(Finish.steel, _fridge(split: 0, twin: true, water: true))),
    ShapeDesign('french', 'فرنساوي', _in(Finish.steel, _fridge(split: 0.36, twin: true))),
    ShapeDesign('plain', 'باب واحد', _fridge(split: 0)),
  ],
  'freezer': [
    ShapeDesign(
      'chest',
      'صندوق',
      (w, d, h) => [
        _box(0, 0, 3, w, d, h - 12, Finish.main, 2),
        _box(0, 0, h - 10, w, d, 10, Finish.main, 3),
        _box(0, -d / 2 + 0.5, h - 9, 18, 1, 3, Finish.dark, 0),
      ],
    ),
    ShapeDesign(
      'drawers',
      'أدراج',
      (w, d, h) => [
        _box(0, 1.5, 2, w, d - 5, h - 2, Finish.main, 2),
        for (var i = 0; i < 3; i++) ...[
          _box(0, -d / 2 + 2, 4 + i * (h - 6) / 3, w - 1, 4, (h - 6) / 3 - 1, Finish.main, 1.2),
          _box(0, -d / 2 + 0.5, 4 + (i + 0.78) * (h - 6) / 3, w * 0.5, 1, 1.6, Finish.dark, 0),
        ],
      ],
    ),
    ShapeDesign(
      'glass',
      'وش زجاج',
      (w, d, h) => [
        _box(0, 0, 3, w, d, h - 9, Finish.main, 2),
        _box(0, 0, h - 7, w - 2, d - 2, 4, Finish.metal, 1),
        _box(0, 0, h - 4, w - 6, d - 6, 2, Finish.glass, 0),
      ],
    ),
  ],
  'washer': [
    ShapeDesign('front', 'باب قدام', _washer),
    ShapeDesign('top', 'فتحة فوق', _topLoader),
    ShapeDesign('twin', 'حوضين', _twinTub),
  ],
  'dishwasher': [
    ShapeDesign(
      'steel',
      'ستانلس',
      _in(
        Finish.steel,
        (w, d, h) => [
          _box(0, 1, 0, w, d - 2, h, Finish.main, 1),
          _box(0, -d / 2 + 1, 10, w - 2, 2, h - 24, Finish.main, 0.8),
          _box(0, -d / 2 + 0.8, h - 12, w - 2, 1.4, 10, Finish.dark, 0.3),
        ],
      ),
    ),
    ShapeDesign(
      'built_in',
      'مدمجة',
      (w, d, h) => [
        _box(0, 3, 0, w, d - 10, 10, Finish.dark, 0),
        _box(0, 1, 9, w, d - 2, h - 9, Finish.main, 1),
        ..._fronts(w, d, 10, h - 12, 1, Finish.main, drawers: true, style: _Front.panel),
      ],
    ),
  ],
  'oven': [
    ShapeDesign('knobs', 'بمفاتيح', _in(Finish.steel, _oven(wide: false))),
    ShapeDesign('touch', 'تاتش', _in(Finish.steel, _oven(wide: true))),
  ],
  'cooktop': [
    ShapeDesign(
      'gas',
      'غاز',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h * 0.4, Finish.steel, 0.5),
        for (final x in w >= 80 ? const [-0.32, 0.0, 0.32] : const [-0.24, 0.24])
          for (final y in const [-0.18, 0.24]) ...[
            _cyl(x * w, y * d, h * 0.3, d * 0.3, h * 0.5, Finish.dark),
            _cyl(x * w, y * d, h * 0.3, d * 0.13, h * 0.7, Finish.gold),
          ],
        for (var i = 0; i < 4; i++)
          _cyl((i - 1.5) * w * 0.12, -d / 2 + 4, h * 0.3, 3.4, h * 0.5, Finish.metal),
      ],
    ),
    ShapeDesign(
      'ceramic',
      'سيراميك',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h * 0.4, Finish.dark, 0.4),
        for (final x in const [-0.24, 0.24])
          for (final (y, k) in const [(-0.18, 0.36), (0.24, 0.3)]) ...[
            _cyl(x * w, y * d, h * 0.25, d * k, h * 0.2, Finish.steel),
            _cyl(x * w, y * d, h * 0.28, d * k - 2, h * 0.2, Finish.dark),
          ],
      ],
    ),
  ],
  'microwave': [
    ShapeDesign('microwave', _classic, _microwave(oven: false)),
    ShapeDesign('mini_oven', 'فرن كهرباء', _microwave(oven: true)),
  ],
  'kettle': _kettle,
  'toaster': [
    ShapeDesign(
      'two',
      'شريحتين',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h - 1, Finish.main, 3),
        for (final s in const [-1, 1]) _box(0, s * d * 0.18, h - 1.4, w * 0.72, 3, 1, Finish.dark, 0),
        _box(w / 2 - 0.6, 0, h * 0.6, 1.2, 4, 2.4, Finish.dark, 0.3),
      ],
    ),
    ShapeDesign(
      'sandwich',
      'سندوتش ميكر',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h * 0.45, Finish.main, 2),
        _box(0, 0, h * 0.42, w - 2, d - 2, h * 0.1, Finish.metal, 0),
        _box(0, 0, h * 0.5, w, d, h * 0.5, Finish.main, 2),
        _box(0, -d / 2 + 1.5, h * 0.36, w * 0.4, 3, h * 0.3, Finish.dark, 1),
      ],
    ),
  ],
  'blender': [
    ShapeDesign(
      'blender',
      'خلاط',
      (w, d, h) => [
        ShapePart(PartKind.shade, 0, 0, 0, w, d, h * 0.38, Finish.main),
        _cyl(0, -d / 2 + 3, h * 0.12, 5, 3, Finish.metal),
        ShapePart(PartKind.leg, 0, 0, h * 0.36, w * 0.82, d * 0.82, h * 0.54, Finish.glass),
        _cylOf(0, 0, h * 0.89, w * 0.84, d * 0.84, h * 0.08, Finish.dark),
      ],
    ),
    ShapeDesign(
      'mixer',
      'عجان',
      (w, d, h) => _onBase(w, d, [
        _box(0, d * 0.32, 2, w * 0.45, d * 0.28, h * 0.6, Finish.main, 2.5),
        _box(0, 0, h * 0.66, w * 0.5, d * 0.95, h * 0.33, Finish.main, 4),
        _cylOf(0, -d * 0.18, h * 0.38, 3, 3, h * 0.3, Finish.metal),
        ShapePart(PartKind.leg, 0, -d * 0.18, 2, w * 0.85, d * 0.58, h * 0.4, Finish.metal),
      ]),
    ),
  ],
  'air_fryer': [
    ShapeDesign(
      'single',
      'درج واحد',
      (w, d, h) => [
        _box(0, 0.5, 0, w, d - 1, h, Finish.main, _min(w, h) * 0.2),
        _box(0, -d / 2 + 1.6, h * 0.08, w * 0.74, 2, h * 0.44, Finish.dark, 0.9),
        _box(0, -d / 2 + 0.8, h * 0.26, w * 0.16, 1.6, h * 0.16, Finish.metal, 0.6),
        _box(0, -d / 2 + 0.7, h * 0.62, w * 0.5, 1.2, h * 0.16, Finish.screen, 0),
      ],
    ),
    ShapeDesign(
      'double',
      'درجين',
      (w, d, h) => [
        _box(0, 0.5, 0, w, d - 1, h, Finish.main, 3),
        for (final s in const [-1, 1]) ...[
          _box(s * w * 0.23, -d / 2 + 1.4, h * 0.08, w * 0.42, 2, h * 0.55, Finish.dark, 0.9),
          _box(s * w * 0.23, -d / 2 + 0.7, h * 0.3, w * 0.2, 1.2, h * 0.08, Finish.metal, 0.4),
        ],
        _box(0, -d / 2 + 0.8, h * 0.74, w * 0.7, 1.2, h * 0.14, Finish.screen, 0),
      ],
    ),
  ],
  'coffee_machine': [
    ShapeDesign(
      'espresso',
      'إسبريسو',
      (w, d, h) => _onBase(w, d, [
        _box(0, d * 0.22, 2, w, d * 0.55, h - 2, Finish.main, 1.5),
        _box(0, -d * 0.1, h * 0.7, w, d * 0.75, h * 0.3, Finish.main, 1.5),
        _cyl(0, -d * 0.24, h * 0.56, w * 0.3, h * 0.15, Finish.metal),
        _box(0, -d * 0.36, h * 0.56, 3, d * 0.24, 2.5, Finish.dark, 0.8),
        _cyl(0, -d * 0.24, 2, w * 0.24, h * 0.18, Finish.white),
      ]),
    ),
    ShapeDesign(
      'capsule',
      'كبسولات',
      (w, d, h) => _onBase(w, d, [
        _box(0, d * 0.24, 2, w * 0.7, d * 0.5, h * 0.8, Finish.main, 3),
        _box(0, -d * 0.04, h * 0.6, w * 0.6, d * 0.85, h * 0.4, Finish.main, 3.5),
        _cyl(0, -d * 0.26, 2, w * 0.34, h * 0.2, Finish.white),
      ]),
    ),
  ],
  'water_cooler': [
    ShapeDesign(
      'bottle',
      'بقزازة فوق',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h * 0.72, Finish.main, 2.5),
        _box(0, -d / 2 + 0.6, h * 0.46, w * 0.76, 1.2, h * 0.17, Finish.dark, 0.5),
        for (final (x, f) in const [(-0.2, Finish.screen), (0.2, Finish.gold)])
          _box(x * w, -d / 2 + 1, h * 0.58, 3, 2, 3, f, 0.5),
        _cylOf(0, 0, h * 0.71, w * 0.4, d * 0.4, h * 0.05, Finish.main),
        _cylOf(0, 0, h * 0.75, w * 0.86, d * 0.86, h * 0.25, Finish.glass),
      ],
    ),
    ShapeDesign(
      'hidden',
      'قزازة مخفية',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 2.5),
        _box(0, -d / 2 + 0.6, h * 0.62, w * 0.76, 1.2, h * 0.24, Finish.dark, 0.5),
        _box(0, -d / 2 + 0.7, h * 0.9, w * 0.5, 1.2, h * 0.04, Finish.screen, 0),
        _box(0, -d / 2 + 0.6, 6, w - 5, 1.2, h * 0.48, Finish.main, 0.5),
        _box(-w * 0.34, -d / 2 + 0.3, h * 0.3, 1.6, 0.6, h * 0.12, Finish.metal, 0),
      ],
    ),
  ],
  'water_filter': [
    ShapeDesign(
      'stages',
      '٧ مراحل',
      (w, d, h) => [
        _box(0, d / 2 - 2, h * 0.62, w, 4, h * 0.38, Finish.main, 0.6),
        for (final x in const [-0.33, 0.0, 0.33]) ...[
          _cyl(x * w, -d * 0.1, 0, w * 0.27, h * 0.62, Finish.main),
          _cyl(x * w, -d * 0.1, h * 0.6, w * 0.3, h * 0.12, Finish.screen),
        ],
        for (final z in const [0.76, 0.9]) _box(0, 0, h * z, w * 0.9, d * 0.34, h * 0.09, Finish.white, 1.5),
      ],
    ),
    ShapeDesign(
      'box',
      'مقفول',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 3),
        _box(0, -d / 2 + 0.4, h * 0.68, w * 0.5, 0.8, h * 0.14, Finish.screen, 0),
        _cyl(0, -d / 2 + 3, h * 0.3, 3, h * 0.12, Finish.metal),
      ],
    ),
  ],
  'vacuum': [
    ShapeDesign(
      'drum',
      'برميل',
      (w, d, h) => [
        _cylOf(0, d * 0.08, 2, w * 0.8, d * 0.75, h * 0.3, Finish.main),
        _ell(0, d * 0.08, h * 0.24, w * 0.8, d * 0.75, h * 0.16, Finish.dark),
        _box(0, -d * 0.36, 0, w, d * 0.24, 4, Finish.dark, 1.2),
        _cyl(0, -d * 0.36, 3, 3.5, h - 6, Finish.metal),
        _box(0, -d * 0.32, h - 9, 4, d * 0.3, 5, Finish.dark, 1.5),
      ],
    ),
    ShapeDesign(
      'stick',
      'عصاية',
      (w, d, h) => [
        _box(0, 0, 0, w, d * 0.5, 5, Finish.dark, 1.5),
        _cyl(0, 0, 4, 4, h * 0.66, Finish.metal),
        _cyl(0, 0, h * 0.62, 11, h * 0.24, Finish.main),
        _box(0, d * 0.12, h * 0.84, 5, d * 0.45, h * 0.12, Finish.dark, 1.8),
      ],
    ),
    ShapeDesign(
      'robot',
      'روبوت',
      (w, d, h) => [
        _cylOf(0, 0, 0, w, d, 9, Finish.main),
        _cylOf(0, 0, 8, w * 0.36, d * 0.36, 2.5, Finish.dark),
      ],
    ),
  ],
  'iron_board': [
    ShapeDesign(
      'board',
      _classic,
      (w, d, h) => [
        for (final s in const [-1, 1]) ...[
          _box(s * w * 0.28, 0, 0, 2.5, d * 0.9, 2.5, Finish.metal, 0),
          _box(s * w * 0.28, 0, 2, 2.5, 2.5, h - 8, Finish.metal, 0),
        ],
        _box(0, 0, h * 0.4, w * 0.56, 2, 2, Finish.metal, 0),
        _box(w * 0.08, 0, h - 7, w * 0.84, d, 4, Finish.fabric, 1.8),
        _cylOf(-w * 0.34, 0, h - 7, w * 0.32, d, 4, Finish.fabric),
        _box(w * 0.32, 0, h - 3, 22, 11, 7, Finish.white, 3),
        _box(w * 0.32, 0, h + 3.6, 15, 3, 3, Finish.dark, 1.2),
      ],
    ),
    ShapeDesign(
      'steamer',
      'مكواة بخار ستاند',
      (w, d, h) => [
        _box(0, 0, 0, w * 0.34, d * 0.9, h * 0.2, Finish.main, 4),
        _cyl(0, 0, h * 0.18, 3, h * 0.8, Finish.metal),
        _box(0, 0, h - 3, w * 0.42, 2, 2, Finish.dark, 0.6),
        _box(w * 0.12, 0, h * 0.72, 9, 7, 13, Finish.main, 2.5),
      ],
    ),
  ],
  'heater': [
    ShapeDesign('oil', 'زيت', (w, d, h) {
      final fins = (w / 6).floor().clamp(4, 16);
      return [
        for (var i = 0; i < fins; i++)
          _box((i - (fins - 1) / 2) * (w - 12) / fins - 4, 0, 6, 4.4, d * 0.7, h - 6, Finish.main, 1.6),
        _box(w / 2 - 4, 0, 6, 8, d * 0.75, h - 10, Finish.dark, 1.5),
        for (final s in const [-1, 1]) _box(s * w * 0.34, 0, 0, 5, d, 6, Finish.dark, 1.5),
      ];
    }),
    ShapeDesign(
      'halogen',
      'هالوجين',
      (w, d, h) => [
        _box(0, 0, 0, w, d, 4, Finish.dark, 1.2),
        _box(0, 2, 4, w * 0.92, d * 0.6, h - 4, Finish.main, 2),
        _box(0, -d * 0.3 + 1.4, 10, w * 0.8, 1, h - 20, Finish.metal, 0),
        for (final z in const [0.28, 0.5, 0.72])
          _box(0, -d * 0.3 + 0.8, h * z, w * 0.72, 1.4, 2, Finish.lamp, 0.6),
      ],
    ),
  ],
  'laptop': [
    ShapeDesign(
      'laptop',
      'لاب توب',
      (w, d, h) => [
        _box(0, 0, 0, w, d, 1.6, Finish.main, 0.5),
        _box(0, d * 0.1, 1.4, w * 0.86, d * 0.46, 0.5, Finish.dark, 0),
        _box(0, d / 2 - 0.8, 1.4, w, 1.4, h - 1.4, Finish.main, 0.4),
        _box(0, d / 2 - 1.6, 2.6, w - 2, 0.4, h - 3.8, Finish.screen, 0),
      ],
    ),
    ShapeDesign(
      'desktop',
      'كمبيوتر',
      (w, d, h) => [
        _box(0, d * 0.3, 0, w * 0.4, d * 0.3, 1.4, Finish.main, 0.4),
        _box(0, d * 0.34, 1, 4, 3, h * 0.4, Finish.main, 0.4),
        _box(0, d * 0.26, h * 0.26, w, 2.4, h * 0.74, Finish.main, 0.5),
        _box(0, d * 0.26 - 1.3, h * 0.29, w - 2, 0.4, h * 0.68, Finish.screen, 0),
        _box(-w * 0.08, -d * 0.3, 0, w * 0.7, d * 0.3, 1.6, Finish.dark, 0.5),
        _ell(w * 0.38, -d * 0.3, 0, 6, 9, 3, Finish.dark),
      ],
    ),
  ],
  'printer': [
    ShapeDesign(
      'printer',
      'طابعة',
      (w, d, h) => [
        _box(0, d * 0.08, 0, w, d * 0.8, h * 0.9, Finish.main, 2),
        _box(0, d * 0.1, h * 0.86, w - 6, d * 0.6, h * 0.14, Finish.dark, 1),
        _box(0, -d * 0.36, h * 0.2, w * 0.7, d * 0.26, 1.4, Finish.dark, 0.4),
        _box(0, -d * 0.36, h * 0.2 + 1.3, w * 0.56, d * 0.2, 0.4, Finish.white, 0),
      ],
    ),
    ShapeDesign(
      'router',
      'راوتر',
      (w, d, h) => [
        _box(0, 0, 0, w * 0.7, d * 0.55, 4, Finish.main, 1.4),
        for (final s in const [-1, 0, 1]) _box(s * w * 0.28, d * 0.22, 3, 1.6, 1.6, h - 3, Finish.dark, 0.6),
        for (var i = 0; i < 4; i++) _box((i - 1.5) * 4, -d * 0.275, 1.6, 1.4, 0.6, 1, Finish.lamp, 0),
      ],
    ),
  ],
  'speaker': [
    ShapeDesign(
      'tower',
      'سماعة',
      (w, d, h) => [
        _box(0, 1, 0, w, d - 2, h, Finish.main, 1),
        for (final (z, k) in const [(0.12, 0.8), (0.44, 0.8), (0.76, 0.4)])
          _ell(0, -d / 2 + 1.5, h * z, _min(w, h * 0.34) * k, 3, _min(w, h * 0.34) * k, Finish.metal),
        for (final (z, k) in const [(0.12, 0.8), (0.44, 0.8)])
          _ell(
            0,
            -d / 2 + 1.1,
            h * z + _min(w, h * 0.34) * 0.12,
            _min(w, h * 0.34) * (k - 0.24),
            2.2,
            _min(w, h * 0.34) * (k - 0.24),
            Finish.dark,
          ),
      ],
    ),
    ShapeDesign(
      'smart',
      'بلوتوث',
      (w, d, h) => [
        _cylOf(0, 0, 0, w, d, h - 2, Finish.fabric),
        _cylOf(0, 0, h - 2.4, w * 0.94, d * 0.94, 2.4, Finish.dark),
        _cylOf(0, 0, h - 0.4, w * 0.5, d * 0.5, 0.4, Finish.lamp),
      ],
    ),
  ],
  'soundbar': [
    ShapeDesign(
      'bar',
      'ساوند بار',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 1.6),
        _box(0, -d / 2 + 0.3, h * 0.15, w * 0.96, 0.6, h * 0.7, Finish.dark, 0),
      ],
    ),
    ShapeDesign(
      'console',
      'بلايستيشن',
      (w, d, h) => [
        _box(-w * 0.15, 0, 0, w * 0.4, d, h, Finish.white, 1),
        _box(-w * 0.15, -0.2, h * 0.36, w * 0.41, d - 0.4, h * 0.28, Finish.main, 0.3),
        for (final s in const [-1, 1]) _ell(w * 0.28 + s * 4, -d * 0.15, 0, 6, d * 0.6, h * 0.7, Finish.main),
        _box(w * 0.28, -d * 0.12, h * 0.2, 9, d * 0.34, h * 0.42, Finish.white, 1),
      ],
    ),
    ShapeDesign(
      'receiver',
      'رسيفر',
      (w, d, h) => [
        _box(0, 0, 0, w * 0.4, d, h, Finish.main, 0.6),
        _box(0, -d / 2 + 0.3, h * 0.35, w * 0.14, 0.6, h * 0.35, Finish.screen, 0),
      ],
    ),
  ],
  'ceiling_fan': [
    ShapeDesign(
      'blades',
      '٤ ريش',
      (w, d, h) => [
        _cyl(0, 0, h - 4, 14, 4, Finish.metal),
        _cyl(0, 0, h * 0.3, 3, h * 0.66, Finish.metal),
        _cyl(0, 0, h * 0.14, 24, h * 0.24, Finish.metal),
        _box(0, 0, h * 0.2, w, 13, 1.4, Finish.grain, 0.5),
        _box(0, 0, h * 0.2, 13, d, 1.4, Finish.grain, 0.5),
        _ell(0, 0, 0, 18, 18, h * 0.26, Finish.lamp),
      ],
    ),
    ShapeDesign(
      'plain',
      'من غير لمبة',
      (w, d, h) => [
        _cyl(0, 0, h - 4, 14, 4, Finish.main),
        _cyl(0, 0, h * 0.2, 3, h * 0.76, Finish.main),
        _cyl(0, 0, 0, 22, h * 0.3, Finish.main),
        _box(0, 0, h * 0.1, w, 12, 1.4, Finish.main, 0.5),
        _box(0, 0, h * 0.1, 12, d, 1.4, Finish.main, 0.5),
      ],
    ),
  ],
  'tv': [
    ShapeDesign('wall', 'على الحيطة', _tv(stand: false, frame: false)),
    ShapeDesign('stand', 'على رجول', _tv(stand: true, frame: false)),
    ShapeDesign('frame', 'برواز دهبي', _tv(stand: false, frame: true)),
  ],
  'toilet': [
    ShapeDesign(
      'floor',
      _classic,
      (w, d, h) => [
        _box(0, d / 2 - 9, 36, w, 18, h - 36, Finish.main, 3),
        _box(0, d / 2 - 20, 0, w * 0.55, 34, 38, Finish.main, 6),
        ShapePart(PartKind.leg, 0, -d * 0.12, 4, w * 0.92, d * 0.7, 33, Finish.main),
        _cylOf(0, -d * 0.12, 37, w, d * 0.74, 2.5, Finish.white),
        _cylOf(0, -d * 0.12, 39.8, w * 0.98, d * 0.73, 2, Finish.white),
      ],
    ),
    ShapeDesign(
      'square',
      'مربعة',
      (w, d, h) => [
        _box(0, d / 2 - 9, 34, w, 18, h - 34, Finish.main, 2),
        _box(0, d / 2 - 20, 0, w * 0.8, 38, 36, Finish.main, 2),
        _box(0, -d * 0.13, 14, w, d * 0.72, 25, Finish.main, 5),
        _box(0, -d * 0.13, 38, w * 0.98, d * 0.7, 4, Finish.white, 1.9),
      ],
    ),
    ShapeDesign(
      'hung',
      'معلقة',
      (w, d, h) => [
        _box(0, d / 2 - 7, 0, w, 14, h, Finish.main, 0.5),
        _box(0, d / 2 - 14.3, h - 12, 20, 1, 9, Finish.metal, 0.4),
        ShapePart(PartKind.leg, 0, -d * 0.1, 14, w * 0.94, d * 0.76, 23, Finish.main),
        _cylOf(0, -d * 0.1, 37, w, d * 0.8, 2.5, Finish.white),
        _cylOf(0, -d * 0.1, 39.8, w * 0.98, d * 0.79, 2, Finish.white),
      ],
    ),
  ],
  'basin': [
    for (final (id, name, style) in const [
      ('classic', _classic, _Front.panel),
      ('modern', _modern, _Front.flat),
    ])
      ShapeDesign(
        id,
        name,
        (w, d, h) => [
          _box(0, 1, 18, w, d - 2, h - 24, Finish.main, 1),
          ..._fronts(w, d, 20, h - 28, (w / 40).round().clamp(1, 4), Finish.main, style: style),
          _box(0, 0, h - 7, w, d, 7, Finish.white, 2),
          _ell(0, -3, h - 3, w * 0.62, d * 0.6, 5, Finish.white),
          _cyl(0, d / 2 - 7, h, 4, 14, Finish.metal),
          _box(0, d / 2 - 1.5, h + 30, w, 2, 70, Finish.mirror, 0.5),
        ],
      ),
    ShapeDesign(
      'vessel',
      'حوض فوق الرخامة',
      (w, d, h) => [
        _box(0, 1, h - 40, w, d - 2, 26, Finish.main, 1),
        ..._fronts(w, d, h - 38, 22, (w / 60).round().clamp(1, 3), Finish.main, drawers: true),
        _box(0, 0, h - 14, w, d, 4, Finish.stone, 0.6),
        _cylOf(0, -2, h - 10, w * 0.62, d * 0.66, 10, Finish.white),
        _cyl(0, d / 2 - 5, h - 10, 3.4, 28, Finish.metal),
        _box(0, d / 2 - 10, h + 15, 3, 12, 2.4, Finish.metal, 0.8),
        _ell(0, d / 2 - 1.5, h + 30, _min(w, 70), 2.4, _min(w, 70), Finish.mirror),
      ],
    ),
    ShapeDesign(
      'pedestal',
      'بعمود',
      (w, d, h) => [
        ShapePart(PartKind.leg, 0, d * 0.12, 0, w * 0.36, d * 0.4, h - 12, Finish.white),
        _box(0, 0, h - 15, w, d, 15, Finish.white, 5),
        _ell(0, -3, h - 4, w * 0.66, d * 0.6, 5, Finish.glass),
        _cyl(0, d / 2 - 7, h, 4, 12, Finish.metal),
        _box(0, d / 2 - 1.5, h + 30, w, 2, 60, Finish.mirror, 0.5),
      ],
    ),
  ],
  'bathtub': [
    ShapeDesign(
      'built_in',
      'بناء',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h - 3, Finish.main, 3),
        for (final s in const [-1, 1]) ...[
          _box(s * (w / 2 - 4), 0, h - 6, 8, d, 6, Finish.main, 2.5),
          _box(0, s * (d / 2 - 4), h - 6, w, 8, 6, Finish.main, 2.5),
        ],
        _box(0, 0, h - 3.2, w - 15, d - 15, 0.8, Finish.glass, 0),
        _cyl(-w / 2 + 6, 0, h - 1, 4, 16, Finish.metal),
      ],
    ),
    ShapeDesign(
      'free',
      'واقف لوحده',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.72, d * 0.72, 3, Finish.main),
        ShapePart(PartKind.leg, 0, 0, 2, w, d, h - 3, Finish.main),
        _cylOf(0, 0, h - 2, w * 0.9, d * 0.84, 1.4, Finish.glass),
        _cyl(-w * 0.4, d * 0.4, 0, 4, h + 20, Finish.gold),
      ],
    ),
  ],
  'shower': [
    ShapeDesign(
      'glass',
      'زجاج',
      (w, d, h) => [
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
    ),
    ShapeDesign(
      'black',
      'إطار أسود',
      _swap(
        {Finish.metal: Finish.dark},
        (w, d, h) => [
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
      ),
    ),
    ShapeDesign(
      'curtain',
      'ستارة',
      (w, d, h) => [
        _box(0, 0, 0, w, d, 12, Finish.main, 2),
        _box(0, -d / 2 + 2, h - 3, w, 2, 2, Finish.metal, 0),
        _box(w / 2 - 2, 0, h - 3, 2, d - 2, 2, Finish.metal, 0),
        for (var i = 0; i < 12; i++)
          _cylOf(
            -w / 2 + (i + 0.5) * w / 12,
            -d / 2 + (i.isEven ? 2.6 : 4),
            10,
            w / 10 - 1,
            4,
            h - 14,
            Finish.soft,
          ),
        _cyl(-w / 2 + 14, d / 2 - 12, h - 14, 18, 2, Finish.metal),
        _box(-w / 2 + 14, d / 2 - 4, 90, 2, 2, h - 92, Finish.metal, 0),
      ],
    ),
  ],
  'water_heater': [
    ShapeDesign(
      'electric',
      'كهرباء',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 6),
        _box(0, -d / 2 + 0.4, h * 0.2, w * 0.4, 1, h * 0.12, Finish.dark, 0),
      ],
    ),
    ShapeDesign(
      'gas',
      'غاز',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h * 0.9, Finish.main, 1.5),
        _cyl(0, d * 0.1, h * 0.88, w * 0.32, h * 0.12, Finish.metal),
        _box(0, -d / 2 + 0.4, h * 0.4, w * 0.26, 0.8, h * 0.12, Finish.dark, 0),
        for (final s in const [-1, 1]) _cyl(s * w * 0.18, -d / 2 + 3, h * 0.12, 5, 4, Finish.metal),
        _box(0, -d / 2 + 0.4, h * 0.26, w * 0.4, 0.8, h * 0.05, Finish.screen, 0),
      ],
    ),
  ],
  'air_conditioner': [
    ShapeDesign(
      'classic',
      _classic,
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 5),
        _box(0, -d / 2 + 2, 3, w - 10, 4, 3, Finish.dark, 0.5),
        _box(w / 2 - 14, -d / 2 + 0.3, h * 0.6, 8, 0.8, 3, Finish.leaf, 0),
      ],
    ),
    ShapeDesign(
      'flat',
      _modern,
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 1.5),
        _box(0, -d / 2 + 0.6, h * 0.24, w - 2, 1, h * 0.7, Finish.main, 0.4),
        _box(0, -d / 2 + 0.8, h * 0.08, w - 6, 1.4, h * 0.1, Finish.dark, 0),
        _box(w * 0.36, -d / 2 + 0.2, h * 0.5, 9, 0.4, 4, Finish.screen, 0),
      ],
    ),
  ],
  'fan': [
    ShapeDesign(
      'stand',
      'ستاند',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.8, d * 0.8, 4, Finish.dark),
        _cyl(0, 0, 3, 4, h - w * 0.9 + 6, Finish.metal),
        _ell(0, -2, h - w, w, 13, w, Finish.sheer),
        _ell(0, -2, h - w * 0.62, w * 0.24, 15, w * 0.24, Finish.main),
        _box(0, -2, h - w * 0.56, w * 0.86, 2, w * 0.12, Finish.main, 0.8),
        _box(0, -2, h - w * 0.93, w * 0.12, 2, w * 0.86, Finish.main, 0.8),
        _box(0, 6, h - w * 0.6, 11, 12, 11, Finish.main, 3),
      ],
    ),
    ShapeDesign(
      'tower',
      'برج',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.8, d * 0.8, 4, Finish.dark),
        _box(0, 0, 4, w * 0.42, d * 0.42, h - 4, Finish.main, 5),
        ..._slats2(w * 0.28, -d * 0.21 + 0.4, 18, h - 24, 4, Finish.dark),
      ],
    ),
    ShapeDesign(
      'box',
      'صندوق',
      (w, d, h) => [
        for (final s in const [-1, 1]) _box(s * w * 0.4, 0, 0, 4, d * 0.5, h - w, Finish.dark, 1),
        _box(0, 0, h - w - 2, w, d * 0.4, w + 2, Finish.main, 4),
        _ell(0, -d * 0.2, h - w + 1, w * 0.88, 5, w * 0.88, Finish.dark),
        _ell(0, -d * 0.2, h - w * 0.6, w * 0.2, 7, w * 0.2, Finish.main),
      ],
    ),
  ],
  'rug': [
    ShapeDesign(
      'persian',
      'إيراني',
      _in(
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
    ),
    ShapeDesign('kilim', 'كليم', _in(Finish.fabric, _kilim)),
    ShapeDesign('stripes', 'مقلمة', _in(Finish.fabric, _stripes)),
    ShapeDesign('checks', 'مربعات', _in(Finish.fabric, _checks)),
    ShapeDesign('abstract', 'تجريدي', _in(Finish.fabric, _blocks)),
    ShapeDesign('round', 'مدورة / بيضاوي', _in(Finish.fabric, _rings)),
    ShapeDesign('flower', 'وردة', _in(Finish.fabric, _flower)),
    ShapeDesign('shaggy', 'شاجي سادة', _in(Finish.fabric, _shaggy)),
  ],
  'chandelier': [
    ShapeDesign(
      'globes',
      'كور',
      (w, d, h) => [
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
    ),
    ShapeDesign(
      'rings',
      'حلقات ليد',
      (w, d, h) => [
        _cyl(0, 0, h - 3, 16, 3, Finish.main),
        for (final (z, k) in const [(0.06, 1.0), (0.3, 0.7), (0.52, 0.42)]) ...[
          for (final s in const [-1, 1]) ...[
            _box(0, s * d * k * 0.46, h * z, w * k * 0.7, 2.4, 3, Finish.lamp, 1),
            _box(s * w * k * 0.46, 0, h * z, 2.4, d * k * 0.7, 3, Finish.lamp, 1),
            _box(s * w * k * 0.4, 0, h * z, 0.6, 0.6, h * (1 - z) - 3, Finish.metal, 0),
            for (final t in const [-1, 1])
              _box(s * w * k * 0.4, t * d * k * 0.4, h * z, w * k * 0.14, d * k * 0.14, 3, Finish.main, 1),
          ],
        ],
      ],
    ),
    ShapeDesign(
      'crystal',
      'كريستال',
      (w, d, h) => [
        _cyl(0, 0, h - 3, 18, 3, Finish.main),
        _cyl(0, 0, h * 0.7, 2, h * 0.28, Finish.main),
        for (final (z, k) in const [(0.52, 1.0), (0.3, 0.72), (0.08, 0.44)]) ...[
          _cylOf(0, 0, h * z + h * 0.16, w * k, d * k, 2.4, Finish.main),
          ShapePart(PartKind.leg, 0, 0, h * z, w * k * 0.94, d * k * 0.94, h * 0.17, Finish.glass),
        ],
        _ell(0, 0, 0, w * 0.16, d * 0.16, h * 0.14, Finish.lamp),
      ],
    ),
    ShapeDesign(
      'pendant',
      'دلاية',
      (w, d, h) => [
        _cyl(0, 0, h - 3, 12, 3, Finish.dark),
        _cyl(0, 0, h * 0.42, 1.4, h * 0.56, Finish.dark),
        ShapePart(PartKind.shade, 0, 0, h * 0.04, w * 0.8, d * 0.8, h * 0.42, Finish.main),
        _ell(0, 0, 0, w * 0.3, d * 0.3, h * 0.2, Finish.lamp),
      ],
    ),
    ShapeDesign(
      'flush',
      'لاصق في السقف',
      (w, d, h) => [
        _cylOf(0, 0, h - 9, w, d, 9, Finish.main),
        _cylOf(0, 0, h - 11, w * 0.9, d * 0.9, 4, Finish.lamp),
      ],
    ),
  ],
  'curtain': [
    ShapeDesign(
      'pair',
      'ضلفتين وشيفون',
      _in(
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
    ),
    ShapeDesign(
      'blackout',
      'مقفولة',
      _in(
        Finish.fabric,
        (w, d, h) => [
          _box(0, d / 2 - 3, h - 4, w, 4, 4, Finish.metal, 1.5),
          for (var i = 0; i < 26; i++)
            _cylOval(-w / 2 + (i + 0.5) * w / 26, i.isEven ? 1 : -1, w / 25 - 0.4, d * 0.6, h - 4),
        ],
      ),
    ),
    ShapeDesign(
      'sheer',
      'شيفون بس',
      (w, d, h) => [
        _box(0, d / 2 - 3, h - 4, w, 4, 4, Finish.main, 1.5),
        for (var i = 0; i < 20; i++)
          _cylOf(
            -w / 2 + (i + 0.5) * w / 20,
            i.isEven ? 1 : -1,
            1,
            w / 19 - 0.6,
            d * 0.4,
            h - 4,
            Finish.sheer,
          ),
      ],
    ),
    ShapeDesign(
      'roman',
      'رومان / رول',
      _in(
        Finish.fabric,
        (w, d, h) => [
          _box(0, d / 2 - 4, h - 7, w, 8, 7, Finish.soft, 1),
          for (var i = 0; i < 4; i++)
            _box(0, d / 2 - 4 - i * 0.6, h * (0.42 + i * 0.13), w - 3, 2.4, h * 0.14, Finish.main, 1),
          _box(0, d / 2 - 4, h * 0.4, w - 3, 3, 3, Finish.wood, 0.8),
        ],
      ),
    ),
  ],
  'plant': [
    ShapeDesign(
      'bush',
      'شجرة',
      (w, d, h) => [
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
    ),
    ShapeDesign(
      'snake',
      'صبار جلد النمر',
      (w, d, h) => [
        ShapePart(PartKind.leg, 0, 0, 0, w * 0.6, d * 0.6, h * 0.3, Finish.main),
        _cylOf(0, 0, h * 0.27, w * 0.5, d * 0.5, h * 0.035, Finish.darkWood),
        for (final (x, y, k) in const [
          (0.0, 0.0, 1.0),
          (0.12, 0.06, 0.84),
          (-0.13, 0.04, 0.9),
          (0.04, -0.13, 0.74),
          (-0.06, 0.13, 0.8),
          (0.15, -0.1, 0.62),
          (-0.15, -0.11, 0.66),
        ])
          _ell(x * w, y * d, h * 0.22, w * 0.13, d * 0.08, h * 0.78 * k, Finish.leaf),
      ],
    ),
    ShapeDesign(
      'flowers',
      'ورد',
      (w, d, h) => [
        ShapePart(PartKind.shade, 0, 0, 0, w * 0.5, d * 0.5, h * 0.45, Finish.main),
        for (final (i, (x, y, z)) in const [
          (0.0, 0.0, 0.82),
          (0.24, 0.1, 0.7),
          (-0.24, 0.08, 0.74),
          (0.08, -0.25, 0.68),
          (-0.1, 0.27, 0.72),
          (0.27, -0.2, 0.58),
          (-0.26, -0.2, 0.6),
        ].indexed) ...[
          _box(x * w * 0.6, y * d * 0.6, h * 0.4, 1, 1, h * (z - 0.4) + 2, Finish.leaf, 0),
          _ell(x * w, y * d, h * (z - 0.12), w * 0.3, d * 0.3, h * 0.12, Finish.leaf),
          _ell(x * w, y * d, h * z, w * 0.24, d * 0.24, h * 0.17, i.isEven ? Finish.soft : Finish.gold),
        ],
      ],
    ),
  ],
  'mirror': [
    ShapeDesign(
      'rect',
      'مستطيلة',
      (w, d, h) => [
        _box(0, 0, 0, w, d, h, Finish.main, 1.5),
        _box(0, -d / 2, 4, w - 8, 0.8, h - 8, Finish.mirror, 0),
      ],
    ),
    ShapeDesign(
      'oval',
      'مدورة / بيضاوي',
      (w, d, h) => [
        _ell(0, 0, 0, w, d, h, Finish.main),
        _ell(0, -d * 0.2, 4, w - 8, d * 0.8, h - 8, Finish.mirror),
      ],
    ),
    ShapeDesign(
      'panes',
      'شبابيك',
      (w, d, h) => [
        _box(0, d * 0.1, 0, w, d * 0.8, h, Finish.main, 0.8),
        for (var i = 0; i < 2; i++)
          for (var j = 0; j < 3; j++)
            _box(
              (i - 0.5) * (w - 3) / 2,
              -d * 0.35,
              3 + j * (h - 3) / 3,
              (w - 3) / 2 - 3,
              0.8,
              (h - 3) / 3 - 3,
              Finish.mirror,
              0,
            ),
      ],
    ),
  ],
  'floor_lamp': [
    ShapeDesign(
      'classic',
      _classic,
      (w, d, h) => [
        _cyl(0, 0, 0, w * 0.7, 3, Finish.main),
        _cyl(0, 0, 2, 3, h - 30, Finish.main),
        _shade(0, 0, h - 32, w, 32),
      ],
    ),
    ShapeDesign(
      'globe',
      'كورة',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.7, d * 0.7, 3, Finish.main),
        _cyl(0, 0, 2, 2.4, h - w * 0.8, Finish.main),
        _ell(0, 0, h - w * 0.85, w * 0.85, d * 0.85, w * 0.85, Finish.lamp),
      ],
    ),
    ShapeDesign(
      'column',
      'عمود',
      (w, d, h) => [
        _box(0, 0, 0, w * 0.7, d * 0.7, 3, Finish.main, 0.6),
        _box(0, 0, 3, w * 0.56, d * 0.56, h - 6, Finish.lamp, 1),
        for (final sx in const [-1, 1])
          for (final sy in const [-1, 1]) _box(sx * w * 0.3, sy * d * 0.3, 0, 2, 2, h, Finish.main, 0),
        _box(0, 0, h - 3, w * 0.7, d * 0.7, 3, Finish.main, 0.6),
      ],
    ),
  ],
  'table_lamp': [
    ShapeDesign(
      'classic',
      _classic,
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.5, d * 0.5, 2, Finish.main),
        _ell(0, 0, 1, w * 0.44, d * 0.44, h * 0.42, Finish.main),
        _cyl(0, 0, h * 0.4, 2, h * 0.2, Finish.main),
        ShapePart(PartKind.shade, 0, 0, h * 0.55, w, d, h * 0.45, Finish.lamp),
      ],
    ),
    ShapeDesign(
      'globe',
      'كورة',
      (w, d, h) => [
        _cylOf(0, 0, 0, w * 0.6, d * 0.6, h * 0.2, Finish.main),
        _ell(0, 0, h * 0.16, w * 0.9, d * 0.9, h * 0.84, Finish.lamp),
      ],
    ),
  ],
  'drying_rack': [
    ShapeDesign(
      'simple',
      _classic,
      (w, d, h) => [
        ..._legs(w, d, h, Finish.metal, t: 2, inset: 1),
        for (var i = 0; i < 7; i++) _box(0, -d / 2 + 4 + i * (d - 8) / 6, h - 2, w, 1, 1, Finish.metal, 0),
        _box(-w * 0.2, -4, h - 32, w * 0.3, 2, 32, Finish.main, 0.6),
      ],
    ),
    ShapeDesign(
      'tower',
      'أدوار',
      (w, d, h) => [
        ..._legs(w, d, h, Finish.metal, t: 2, inset: 1),
        for (final z in const [0.32, 0.64, 0.97])
          for (var i = 0; i < 6; i++) _box(0, -d / 2 + 4 + i * (d - 8) / 5, h * z, w, 1, 1, Finish.metal, 0),
        _box(w * 0.2, 4, h * 0.68, w * 0.3, 2, h * 0.28, Finish.main, 0.6),
        _box(-w * 0.2, -6, h * 0.36, w * 0.36, 2, h * 0.26, Finish.soft, 0.6),
      ],
    ),
  ],
};

/// Stretches finished parts from one overall size to another.
List<ShapePart> _fit(List<ShapePart> parts, double w0, double d0, double h0, double w, double d, double h) =>
    [
      for (final p in parts)
        ShapePart(
          p.kind,
          p.cx * w / w0,
          p.cy * d / d0,
          p.z * h / h0,
          p.w * w / w0,
          p.d * d / d0,
          p.h * h / h0,
          p.finish,
          p.bevel,
        ),
    ];

List<ShapePart> _fitH(List<ShapePart> parts, double h0, double h) => _fit(parts, 1, 1, h0, 1, 1, h);

/// The parts of [design] at one size. Designs are drawn for ordinary
/// proportions, so where one breaks at an extreme size, the piece as listed is
/// stretched instead.
List<ShapePart> buildParts(
  ShapeDesign design,
  (double, double, double) size,
  (double, double, double) listed,
  Map<String, double> options,
) {
  final (w, d, h) = size;
  final parts = _raiseTrim(design.build(w, d, h, options), d);
  final sound = parts.every(
    (p) =>
        p.w > 0 &&
        p.d > 0 &&
        p.h > 0 &&
        p.z >= 0 &&
        p.rect.x0 >= -w / 2 - 1 &&
        p.rect.x1 <= w / 2 + 1 &&
        p.rect.y0 >= -d / 2 - 1 &&
        p.rect.y1 <= d / 2 + 1,
  );
  if (sound || size == listed) return parts;
  final (w0, d0, h0) = listed;
  return _fit(_raiseTrim(design.build(w0, d0, h0, options), d0), w0, d0, h0, w, d, h);
}

/// Handles and displays lying exactly in the front surface would flicker or
/// vanish in 3D, so they stand half a centimetre proud of it.
List<ShapePart> _raiseTrim(List<ShapePart> parts, double d) => [
  for (final p in parts)
    if (const {Finish.dark, Finish.metal, Finish.screen, Finish.gold}.contains(p.finish) &&
        p.d <= 2.5 &&
        (p.rect.y0 + d / 2).abs() < 0.15)
      ShapePart(p.kind, p.cx, p.cy - 0.5, p.z, p.w, p.d, p.h, p.finish, p.bevel)
    else
      p,
];
