import 'geometry.dart';
import 'plan.dart';
import 'shapes.dart';

int parseHex(String hex) => 0xFF000000 | int.parse(hex.substring(1), radix: 16);

String toHex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class FurnitureCategory {
  const FurnitureCategory(this.id, this.nameAr);
  final String id, nameAr;
}

/// A measurement the user can change.
enum Measure {
  w('الطول'),
  d('العرض (العمق)'),
  h('الارتفاع'),
  z('بُعده عن الأرض');

  const Measure(this.nameAr);
  final String nameAr;
}

/// A piece as the catalogue lists it, or with the user's own size and design
/// ([resized], [designed]). Placement and drawing only ever see this, so they
/// treat both alike.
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
    required this.onTop,
    required this.essential,
    required this.keywords,
    required this.design,
    this.options = const {},
    this._base,
  });

  factory FurnitureType.fromJson(Map<String, dynamic> j) {
    final shape = j['shape'] as String;
    final designs = shapeDesigns[shape];
    if (designs == null) throw FormatException('Unknown shape: $shape');
    final design = j['design'] as String?;
    double n(String k) => (j[k] as num? ?? 0).toDouble();
    final options = j['options'] as Map<String, dynamic>? ?? const {};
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
      onTop: j['on_top'] as bool? ?? false,
      essential: j['essential'] as bool? ?? false,
      keywords: j['keywords'] as String? ?? '',
      options: {
        for (final o in shapeOptions[shape] ?? const <ShapeOption>[])
          o.id: (options[o.id] as num?)?.toDouble() ?? o.initial,
      },
      design: design == null
          ? designs.first
          : designs.firstWhere(
              (d) => d.id == design,
              orElse: () => throw FormatException('Unknown design: $shape/$design'),
            ),
    );
  }

  final String id, nameAr, categoryId, shape;

  /// Size in cm; [z] is the height of the underside above the floor.
  final double w, d, h, z;
  final int color;

  /// Where the piece usually goes, best first. A hint, not a restriction.
  final List<RoomType> rooms;

  /// Small things that rest on whatever is below them, a counter or the floor.
  final bool onTop;

  /// Nearly every home has one, so it is suggested first.
  final bool essential;
  final String keywords;
  final ShapeDesign design;

  /// A value for each of the shape's [ShapeOption]s.
  final Map<String, double> options;
  final FurnitureType? _base;

  /// The catalogue entry this came from.
  FurnitureType get base => _base ?? this;

  double get top => z + h;
  bool get isRug => shape == 'rug';
  List<ShapeDesign> get designs => shapeDesigns[shape]!;

  late final List<ShapePart> parts = buildParts(design, (w, d, h), (base.w, base.d, base.h), options);

  List<ShapeOption> get optionList => shapeOptions[shape] ?? const [];

  static const _surfaces = {
    'table',
    'round_table',
    'nest_tables',
    'console',
    'accent_table',
    'dining_set',
    'media_unit',
    'sideboard',
    'nightstand',
    'chest',
    'desk',
    'base_cabinet',
    'washer',
    'dishwasher',
    'freezer',
    'fridge',
  };

  /// Whether an [onTop] piece can stand on this one.
  bool get isSurface => _surfaces.contains(shape);

  FurnitureType _with({
    double? w,
    double? d,
    double? h,
    double? z,
    ShapeDesign? design,
    Map<String, double>? options,
  }) => FurnitureType(
    id: id,
    nameAr: nameAr,
    categoryId: categoryId,
    shape: shape,
    w: w ?? this.w,
    d: d ?? this.d,
    h: h ?? this.h,
    z: z ?? this.z,
    color: color,
    rooms: rooms,
    onTop: onTop,
    essential: essential,
    keywords: keywords,
    design: design ?? this.design,
    options: options ?? this.options,
    base: base,
  );

  double measure(Measure m) => switch (m) {
    Measure.w => w,
    Measure.d => d,
    Measure.h => h,
    Measure.z => z,
  };

  /// The measurements that make sense for this piece.
  List<Measure> get measures => [Measure.w, Measure.d, if (!isRug) Measure.h, if (base.z > 0) Measure.z];

  /// The range [m] may take, given the height of the room.
  (double, double) range(Measure m, double ceiling) {
    final from = base.measure(m);
    double round(double v) => (v / 5).ceil() * 5;
    return switch (m) {
      _ when m != Measure.z && from < 12 => (from * 0.6, from * 2),
      Measure.w => (round(from * 0.6), round(from * 2)),
      Measure.d => (round(from * 0.7), round(from * (isRug ? 2 : 1.6))),
      Measure.h => (round(from * 0.75), _min(round(from * 1.4), ceiling - z)),
      Measure.z => (0, ceiling - h),
    };
  }

  static double _min(double a, double b) => a < b ? a : b;

  FurnitureType resized(Measure m, double value) => switch (m) {
    Measure.w => _with(w: value),
    Measure.d => _with(d: value),
    Measure.h => _with(h: value),
    Measure.z => _with(z: value),
  };

  FurnitureType designed(ShapeDesign design) => _with(design: design);

  FurnitureType withOption(ShapeOption o, double value) => _with(options: {...options, o.id: o.clamp(value)});

  bool get customised => _base != null && toJson().isNotEmpty;

  /// What differs from the catalogue entry.
  Map<String, dynamic> toJson() => {
    for (final m in Measure.values)
      if (measure(m) != base.measure(m)) m.name: measure(m),
    if (design != base.design) 'design': design.id,
    if (options.entries.any((e) => base.options[e.key] != e.value))
      'options': {
        for (final e in options.entries)
          if (base.options[e.key] != e.value) e.key: e.value,
      },
  };

  /// Applies what [toJson] wrote. A design that no longer exists is ignored.
  FurnitureType customisedBy(Map<String, dynamic> j) {
    double? n(Measure m) => (j[m.name] as num?)?.toDouble();
    final chosen = designs.where((d) => d.id == j['design']).firstOrNull;
    final size = [for (final m in Measure.values) n(m)];
    final set = j['options'] as Map<String, dynamic>? ?? const {};
    if (chosen == null && set.isEmpty && size.every((v) => v == null)) return this;
    return _with(
      w: size[0],
      d: size[1],
      h: size[2],
      z: size[3],
      design: chosen,
      options: {
        ...options,
        for (final o in optionList)
          if (set[o.id] is num) o.id: o.clamp((set[o.id] as num).toDouble()),
      },
    );
  }

  /// The surface the item's main colour goes on.
  late final Finish? mainFinish = parts.map((p) => p.finish).where((f) => f.tinted).firstOrNull;

  /// What the main surface can be made of, as it comes first.
  List<Finish> get materials => switch (mainFinish) {
    _ when isRug => const [],
    Finish.fabric => const [Finish.fabric, Finish.velvet, Finish.leather],
    Finish.grain => const [Finish.grain, Finish.main, Finish.marble],
    Finish.marble => const [Finish.marble, Finish.grain, Finish.main],
    Finish.main => const [Finish.main, Finish.steel, Finish.grain],
    Finish.steel => const [Finish.steel, Finish.main],
    _ => const [],
  };

  static const _editable = [
    Finish.soft,
    Finish.wood,
    Finish.darkWood,
    Finish.gold,
    Finish.metal,
    Finish.stone,
    Finish.dark,
  ];

  /// Other surfaces whose colour can be changed.
  late final List<Finish> accents = [
    for (final f in _editable)
      if (parts.any((p) => p.finish == f)) f,
  ];

  /// Floor area the piece really occupies, centred on the origin.
  late final List<RectCm> footprint = shape == 'corner_sofa' ? _corner() : [RectCm.centered(0, 0, w, d)];

  List<RectCm> _corner() {
    final (:seat, :leg) = cornerSizes(w, d, options);
    final front = d / 2 - seat;
    return [
      RectCm(-w / 2, front, w / 2, d / 2),
      options['side'] == 0
          ? RectCm(-w / 2, -d / 2, -w / 2 + leg, front)
          : RectCm(w / 2 - leg, -d / 2, w / 2, front),
    ];
  }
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

  /// Pieces whose name, category or keywords contain every word of [query].
  /// Pieces matching by name come first.
  List<FurnitureType> search(String query) {
    final words = normaliseArabic(query).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    bool has(String text) {
      final t = normaliseArabic(text);
      return words.every(t.contains);
    }

    final named = [
      for (final t in all)
        if (has(t.nameAr)) t,
    ];
    final categoryName = {for (final c in categories) c.id: c.nameAr};
    return [
      ...named,
      for (final t in all)
        if (!named.contains(t) && has('${t.nameAr} ${t.keywords} ${categoryName[t.categoryId]}')) t,
    ];
  }

  /// What to offer next in [room], or for the whole flat: essentials first,
  /// then pieces this room is best for, and what is already there last.
  List<FurnitureType> suggest(RoomType? room, Set<String> present) {
    final fitting = [
      for (final t in all)
        if (room == null ? t.essential : t.rooms.contains(room)) t,
    ];
    int rank(FurnitureType t) =>
        (present.contains(t.id) ? 100 : 0) +
        (t.essential ? 0 : 10) +
        (room == null ? 0 : t.rooms.indexOf(room));
    final order = {for (final (i, t) in fitting.indexed) t: i};
    return fitting..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : order[a]!.compareTo(order[b]!);
    });
  }
}

/// Spelling differences people do not type consistently are levelled out.
String normaliseArabic(String text) {
  final out = StringBuffer();
  for (final r in text.toLowerCase().runes) {
    out.write(switch (r) {
      0x623 || 0x625 || 0x622 => 'ا',
      0x629 => 'ه',
      0x649 => 'ي',
      0x624 => 'و',
      0x626 => 'ي',
      0x640 || (>= 0x64B && <= 0x652) => '',
      >= 0x660 && <= 0x669 => String.fromCharCode(r - 0x660 + 0x30),
      _ => String.fromCharCode(r),
    });
  }
  return out.toString().trim();
}
