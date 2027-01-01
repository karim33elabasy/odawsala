import 'floors.dart';

/// What a room is used for, worked out from the plan alone: the biggest
/// bedroom is the master, the others take turns as kids' and guest rooms.
enum RoomRole { master, kids, guest, reception, kitchen, bathroom, utility, balcony, corridor }

/// How a piece finds its place. The rules live in furnish.dart; a style only
/// says which pieces it wants where.
enum Spot {
  /// On every window and balcony door of the room.
  curtain,

  /// A double bed, headboard on a solid wall. Solved together with the
  /// [wardrobe] that follows it.
  bed,

  /// Single beds, each in a corner. Also solved with the [wardrobe].
  single,

  /// Beside the beds, against the headboard wall.
  bedside,

  /// Tall storage on a wall, with room to open its doors.
  wardrobe,

  /// Any other piece that stands against a wall and is used from the front.
  storage,

  /// By the window if possible.
  desk,

  /// In front of the [Want.anchor] piece, facing it.
  chair,

  /// The main sofa, solved together with the [tv] that follows it.
  sofa,

  /// Opposite the sofa.
  tv,

  /// Between the sofa and the TV.
  coffee,

  /// More seats around the coffee table.
  seat,

  /// The dining table, as near the kitchen as it fits.
  dining,

  /// On a wall near the dining table.
  nearDining,

  /// On a wall near the entrance door.
  entrance,

  /// In a free corner.
  corner,

  /// On the wall above the [Want.anchor] piece, or mid-wall without one.
  above,

  /// Standing on the [Want.anchor] pieces.
  onTop,

  /// Under the ceiling over the [Want.anchor] piece, or mid-room.
  ceiling,

  /// Under the [Want.anchor] group, or on the largest open floor.
  rug,

  sink,
  cooker,
  fridge,

  /// Base units that continue a run.
  counter,

  /// Wall units over the counters.
  upper,

  /// Only if the flat has no washing machine yet.
  washer,
  shower,
  toilet,
  basin,

  /// Anything else that just goes against a wall.
  loose,
}

/// A catalogue piece, optionally in another design, colour or width.
class Pick {
  const Pick(this.id, {this.design, this.color, this.w});
  final String id;
  final String? design;
  final int? color;
  final double? w;
}

/// One thing a room should have. [picks] are tried in order: the first that
/// fits is used, so list the biggest first.
class Want {
  const Want(this.spot, this.picks, {this.count = 1, this.anchor});
  final Spot spot;
  final List<Pick> picks;
  final int count;
  final Spot? anchor;
}

/// A ready way of furnishing a whole flat.
class FurnishStyle {
  const FurnishStyle({
    required this.id,
    required this.nameAr,
    required this.descriptionAr,
    required this.rooms,
    this.walls = const {},
    this.floors = const {},
  });

  final String id, nameAr, descriptionAr;

  /// What each kind of room gets, in the order it is placed.
  final Map<RoomRole, List<Want>> rooms;
  final Map<RoomRole, int> walls;
  final Map<RoomRole, Floor> floors;

  static FurnishStyle? byId(String id) => furnishStyles.where((s) => s.id == id).firstOrNull;
}

const _offWhite = 0xFFF2EDE3, _white = 0xFFFAFAF7, _beige = 0xFFE3D3B8, _lightGrey = 0xFFD3D6D6;
const _sky = 0xFFB3D2DE, _rose = 0xFFE7C3C5, _mint = 0xFFBBD8C6, _simon = 0xFFEDB99E;

const _walnut = 0xFF6B472C, _oak = 0xFFC99B6B, _cream = 0xFFEDE6DA, _charcoal = 0xFF3C4146;

const _curtains = Want(Spot.curtain, [Pick('curtain_150'), Pick('curtain_220')]);

const _bath = [
  Want(Spot.shower, [Pick('shower')]),
  Want(Spot.toilet, [Pick('toilet')]),
  Want(Spot.basin, [Pick('basin')]),
  Want(Spot.above, [Pick('water_heater')], anchor: Spot.toilet),
  Want(Spot.washer, [Pick('washer'), Pick('washer_top')]),
];

/// The styles on offer, the simplest first.
const List<FurnishStyle> furnishStyles = [
  FurnishStyle(
    id: 'newlyweds',
    nameAr: 'عرسان اقتصادي',
    descriptionAr: 'الأساسيات بس: أوضة نوم، أنتريه، سفرة صغيرة ومطبخ على القد',
    walls: {RoomRole.reception: _offWhite, RoomRole.master: _beige, RoomRole.kitchen: _white},
    floors: {
      RoomRole.master: Floor(FloorKind.tile, 0xFFDDD2BF),
      RoomRole.kids: Floor(FloorKind.tile, 0xFFDDD2BF),
      RoomRole.guest: Floor(FloorKind.tile, 0xFFDDD2BF),
    },
    rooms: {
      RoomRole.master: [
        _curtains,
        Want(Spot.bed, [Pick('bed_160', design: 'wood'), Pick('bed_120', design: 'wood')]),
        Want(Spot.wardrobe, [Pick('wardrobe_4'), Pick('wardrobe_kids')]),
        Want(Spot.bedside, [Pick('nightstand')], count: 2),
        Want(Spot.storage, [Pick('dresser'), Pick('chest')]),
        Want(Spot.rug, [Pick('rug_kilim')], anchor: Spot.bed),
      ],
      RoomRole.kids: [
        _curtains,
        Want(Spot.single, [Pick('bed_120', design: 'wood'), Pick('bed_90', design: 'wood', color: _oak)]),
        Want(Spot.wardrobe, [Pick('wardrobe_kids')]),
      ],
      RoomRole.guest: [
        _curtains,
        Want(Spot.single, [Pick('bed_90', design: 'wood', color: _oak)]),
        Want(Spot.wardrobe, [Pick('wardrobe_kids')]),
      ],
      RoomRole.reception: [
        _curtains,
        Want(Spot.sofa, [Pick('sofa_3'), Pick('sofa_2')]),
        Want(Spot.tv, [Pick('tv_unit'), Pick('media_unit')]),
        Want(Spot.coffee, [Pick('coffee_table')]),
        Want(Spot.seat, [Pick('armchair', color: 0xFF7A8B7F)], count: 2),
        Want(Spot.dining, [Pick('dining_4')]),
        Want(Spot.rug, [Pick('rug_200'), Pick('rug_round')], anchor: Spot.coffee),
      ],
      RoomRole.kitchen: [
        Want(Spot.sink, [Pick('kitchen_sink'), Pick('kitchen_sink', w: 80)]),
        Want(Spot.counter, [Pick('kitchen_base_80'), Pick('kitchen_base_60')]),
        Want(Spot.cooker, [Pick('stove_60')]),
        Want(Spot.fridge, [Pick('fridge')]),
        Want(Spot.counter, [Pick('kitchen_base_80'), Pick('kitchen_base_60')]),
        Want(Spot.washer, [Pick('washer'), Pick('washer_top')]),
        Want(Spot.upper, [Pick('kitchen_wall_80')], count: 2),
      ],
      RoomRole.bathroom: _bath,
      RoomRole.utility: [
        Want(Spot.loose, [Pick('washer'), Pick('washer_top')]),
      ],
      RoomRole.balcony: [
        Want(Spot.loose, [Pick('drying_rack')]),
      ],
    },
  ),
  FurnishStyle(
    id: 'modern',
    nameAr: 'مودرن',
    descriptionAr: 'ألوان هادية وخطوط بسيطة، ركن تليفزيون ومطبخ كامل',
    walls: {
      RoomRole.reception: _lightGrey,
      RoomRole.corridor: _lightGrey,
      RoomRole.master: _offWhite,
      RoomRole.kids: _sky,
      RoomRole.guest: _offWhite,
      RoomRole.kitchen: _white,
      RoomRole.bathroom: _white,
    },
    floors: {
      RoomRole.reception: Floor(FloorKind.marbleTile, 0xFFEDE9E2),
      RoomRole.corridor: Floor(FloorKind.marbleTile, 0xFFEDE9E2),
      RoomRole.master: Floor(FloorKind.planks, 0xFFC79F72),
      RoomRole.kids: Floor(FloorKind.planks, 0xFFC79F72),
      RoomRole.guest: Floor(FloorKind.planks, 0xFFC79F72),
    },
    rooms: {
      RoomRole.master: [
        _curtains,
        Want(Spot.bed, [Pick('bed_180'), Pick('bed_160'), Pick('bed_120')]),
        Want(Spot.wardrobe, [
          Pick('wardrobe_slide'),
          Pick('wardrobe_4', design: 'modern'),
          Pick('wardrobe_kids', design: 'modern'),
        ]),
        Want(Spot.bedside, [Pick('nightstand', design: 'modern')], count: 2),
        Want(Spot.onTop, [Pick('table_lamp')], count: 2, anchor: Spot.bedside),
        Want(Spot.storage, [Pick('dresser', design: 'lights'), Pick('chest', design: 'modern')]),
        Want(Spot.above, [Pick('ac')], anchor: Spot.bed),
        Want(Spot.rug, [Pick('rug_modern'), Pick('rug_shaggy')], anchor: Spot.bed),
      ],
      RoomRole.kids: [
        _curtains,
        Want(Spot.single, [Pick('bed_90', design: 'storage', color: 0xFF5E9BA8), Pick('bunk_bed')], count: 2),
        Want(Spot.wardrobe, [Pick('wardrobe_kids', design: 'modern')]),
        Want(Spot.desk, [Pick('desk'), Pick('desk', w: 85)]),
        Want(Spot.chair, [Pick('desk_chair')], anchor: Spot.desk),
        Want(Spot.bedside, [Pick('nightstand', design: 'modern', color: _white)]),
        Want(Spot.rug, [Pick('rug_round'), Pick('rug_kids')]),
      ],
      RoomRole.guest: [
        _curtains,
        Want(Spot.single, [Pick('bed_120'), Pick('bed_90')]),
        Want(Spot.wardrobe, [Pick('wardrobe_kids', design: 'modern')]),
        Want(Spot.desk, [Pick('desk'), Pick('desk', w: 85)]),
        Want(Spot.chair, [Pick('desk_chair', color: _charcoal)], anchor: Spot.desk),
        Want(Spot.onTop, [Pick('laptop')], anchor: Spot.desk),
        Want(Spot.storage, [Pick('bookshelf', design: 'cubes')]),
        Want(Spot.rug, [Pick('rug_checks')]),
      ],
      RoomRole.reception: [
        _curtains,
        Want(Spot.sofa, [
          Pick('sofa_3', design: 'modern', color: 0xFF8C8376),
          Pick('sofa_2', design: 'modern', color: 0xFF8C8376),
        ]),
        Want(Spot.tv, [Pick('media_unit', design: 'modern')]),
        Want(Spot.above, [Pick('tv_55'), Pick('tv_43')], anchor: Spot.tv),
        Want(Spot.coffee, [Pick('coffee_glass'), Pick('coffee_table', design: 'slab')]),
        Want(Spot.seat, [
          Pick('sofa_2', design: 'modern', color: 0xFF8C8376),
          Pick('armchair', design: 'modern', color: 0xFF2F6B72),
        ]),
        Want(Spot.seat, [Pick('armchair', design: 'modern', color: 0xFF2F6B72)]),
        Want(Spot.entrance, [Pick('console_table')]),
        Want(Spot.above, [Pick('mirror')], anchor: Spot.entrance),
        Want(Spot.nearDining, [Pick('buffet', design: 'modern', color: _oak)]),
        Want(Spot.dining, [Pick('dining_6', design: 'modern'), Pick('dining_4', design: 'modern')]),
        Want(Spot.corner, [Pick('plant')], anchor: Spot.sofa),
        Want(Spot.corner, [Pick('floor_lamp')], anchor: Spot.sofa),
        Want(Spot.rug, [Pick('rug_modern'), Pick('rug_shaggy')], anchor: Spot.coffee),
        Want(Spot.above, [Pick('ac')], anchor: Spot.sofa),
      ],
      RoomRole.kitchen: [
        Want(Spot.sink, [
          Pick('kitchen_sink', color: _charcoal),
          Pick('kitchen_sink', w: 80, color: _charcoal),
        ]),
        Want(Spot.counter, [
          Pick('kitchen_base_80', color: _charcoal),
          Pick('kitchen_base_60', color: _charcoal),
        ]),
        Want(Spot.cooker, [Pick('stove_90'), Pick('stove_60')]),
        Want(Spot.above, [Pick('hood_60')], anchor: Spot.cooker),
        Want(Spot.fridge, [Pick('fridge_twin'), Pick('fridge')]),
        Want(Spot.counter, [
          Pick('kitchen_base_120', color: _charcoal),
          Pick('kitchen_base_80', color: _charcoal),
          Pick('kitchen_base_60', color: _charcoal),
        ], count: 3),
        Want(Spot.washer, [Pick('washer')]),
        Want(Spot.upper, [Pick('kitchen_wall_80', color: _white)], count: 4),
        Want(Spot.onTop, [Pick('microwave')], anchor: Spot.counter),
        Want(Spot.onTop, [Pick('kettle')], anchor: Spot.counter),
      ],
      RoomRole.bathroom: [
        ..._bath,
        Want(Spot.rug, [Pick('bath_mat')], anchor: Spot.basin),
      ],
      RoomRole.utility: [
        Want(Spot.loose, [Pick('washer')]),
        Want(Spot.loose, [Pick('dryer')]),
      ],
      RoomRole.balcony: [
        Want(Spot.loose, [Pick('balcony_table')]),
        Want(Spot.loose, [Pick('balcony_chair', color: _charcoal)], count: 2),
        Want(Spot.corner, [Pick('plant')]),
      ],
      RoomRole.corridor: [
        Want(Spot.above, [Pick('mirror')]),
      ],
    },
  ),
  FurnishStyle(
    id: 'classic',
    nameAr: 'كلاسيك',
    descriptionAr: 'صالون مدهب، نيش وسفرة كبيرة وأوضة نوم خشب غامق',
    walls: {
      RoomRole.reception: _beige,
      RoomRole.corridor: _beige,
      RoomRole.master: _beige,
      RoomRole.kids: _rose,
      RoomRole.guest: _offWhite,
      RoomRole.kitchen: _offWhite,
    },
    floors: {
      RoomRole.reception: Floor(FloorKind.marbleTile, 0xFFEDE9E2),
      RoomRole.corridor: Floor(FloorKind.marbleTile, 0xFFEDE9E2),
      RoomRole.master: Floor(FloorKind.herringbone, 0xFFB98A5C),
      RoomRole.kids: Floor(FloorKind.herringbone, 0xFFB98A5C),
      RoomRole.guest: Floor(FloorKind.herringbone, 0xFFB98A5C),
    },
    rooms: {
      RoomRole.master: [
        _curtains,
        Want(Spot.bed, [
          Pick('bed_180', design: 'wood', color: _walnut),
          Pick('bed_160', design: 'wood', color: _walnut),
          Pick('bed_120', design: 'wood', color: _walnut),
        ]),
        Want(Spot.wardrobe, [
          Pick('wardrobe_6', color: _walnut),
          Pick('wardrobe_4', color: _walnut),
          Pick('wardrobe_kids', color: _walnut),
        ]),
        Want(Spot.bedside, [Pick('nightstand', color: _walnut)], count: 2),
        Want(Spot.onTop, [Pick('table_lamp')], count: 2, anchor: Spot.bedside),
        Want(Spot.storage, [Pick('dresser', color: _walnut), Pick('chest', color: _walnut)]),
        Want(Spot.ceiling, [Pick('chandelier')]),
        Want(Spot.rug, [Pick('rug_200')], anchor: Spot.bed),
      ],
      RoomRole.kids: [
        _curtains,
        Want(Spot.single, [Pick('bed_90', design: 'wood', color: _cream), Pick('bunk_bed')], count: 2),
        Want(Spot.wardrobe, [Pick('wardrobe_kids')]),
        Want(Spot.desk, [Pick('desk'), Pick('desk', w: 85)]),
        Want(Spot.chair, [Pick('desk_chair', color: 0xFFD98E73)], anchor: Spot.desk),
        Want(Spot.bedside, [Pick('nightstand', color: _cream)]),
        Want(Spot.rug, [Pick('rug_kids'), Pick('rug_round')]),
      ],
      RoomRole.guest: [
        _curtains,
        Want(Spot.single, [Pick('bed_120', design: 'wood', color: _walnut), Pick('bed_90', design: 'wood')]),
        Want(Spot.wardrobe, [Pick('wardrobe_4', color: _walnut), Pick('wardrobe_kids', color: _walnut)]),
        Want(Spot.bedside, [Pick('nightstand', color: _walnut)]),
        Want(Spot.storage, [Pick('chest', color: _walnut)]),
        Want(Spot.rug, [Pick('rug_kilim')]),
      ],
      RoomRole.reception: [
        _curtains,
        Want(Spot.sofa, [Pick('salon_sofa'), Pick('sofa_3', design: 'chester', color: 0xFF8E2F3C)]),
        Want(Spot.tv, [Pick('tv_unit', color: _walnut)]),
        Want(Spot.coffee, [Pick('coffee_marble'), Pick('coffee_table')]),
        Want(Spot.seat, [Pick('salon_chair')], count: 2),
        Want(Spot.entrance, [Pick('console_marble')]),
        Want(Spot.above, [Pick('mirror')], anchor: Spot.entrance),
        Want(Spot.nearDining, [Pick('neesh'), Pick('buffet')]),
        Want(Spot.dining, [Pick('dining_6'), Pick('dining_4')]),
        Want(Spot.rug, [Pick('rug_300'), Pick('rug_200')], anchor: Spot.coffee),
        Want(Spot.ceiling, [Pick('chandelier')], anchor: Spot.dining),
        Want(Spot.corner, [Pick('plant')], anchor: Spot.sofa),
      ],
      RoomRole.kitchen: [
        Want(Spot.sink, [Pick('kitchen_sink', color: _cream), Pick('kitchen_sink', w: 80, color: _cream)]),
        Want(Spot.counter, [Pick('kitchen_base_80', color: _cream), Pick('kitchen_base_60', color: _cream)]),
        Want(Spot.cooker, [Pick('stove_90'), Pick('stove_60')]),
        Want(Spot.above, [Pick('hood_60')], anchor: Spot.cooker),
        Want(Spot.fridge, [Pick('fridge')]),
        Want(Spot.counter, [
          Pick('kitchen_base_120', color: _cream),
          Pick('kitchen_base_80', color: _cream),
          Pick('kitchen_base_60', color: _cream),
        ], count: 2),
        Want(Spot.washer, [Pick('washer')]),
        Want(Spot.upper, [Pick('kitchen_wall_80', color: _cream)], count: 3),
        Want(Spot.onTop, [Pick('microwave')], anchor: Spot.counter),
      ],
      RoomRole.bathroom: [
        Want(Spot.shower, [Pick('bathtub'), Pick('shower')]),
        Want(Spot.toilet, [Pick('toilet')]),
        Want(Spot.basin, [Pick('basin')]),
        Want(Spot.above, [Pick('water_heater')], anchor: Spot.toilet),
        Want(Spot.washer, [Pick('washer')]),
        Want(Spot.rug, [Pick('bath_mat')], anchor: Spot.basin),
      ],
      RoomRole.utility: [
        Want(Spot.loose, [Pick('washer')]),
      ],
      RoomRole.balcony: [
        Want(Spot.loose, [Pick('balcony_table')]),
        Want(Spot.loose, [Pick('balcony_chair')], count: 2),
        Want(Spot.corner, [Pick('plant')]),
      ],
      RoomRole.corridor: [
        Want(Spot.rug, [Pick('rug_runner')]),
      ],
    },
  ),
  FurnishStyle(
    id: 'family',
    nameAr: 'عيلة بأطفال',
    descriptionAr: 'أوض أطفال بسريرين ومكتب مذاكرة، وأنتريه يكفي الكل',
    walls: {
      RoomRole.reception: _offWhite,
      RoomRole.master: _simon,
      RoomRole.kids: _mint,
      RoomRole.guest: _sky,
      RoomRole.kitchen: _white,
    },
    floors: {
      RoomRole.kids: Floor(FloorKind.planks, 0xFFC79F72),
      RoomRole.guest: Floor(FloorKind.planks, 0xFFC79F72),
    },
    rooms: {
      RoomRole.master: [
        _curtains,
        Want(Spot.bed, [Pick('bed_160'), Pick('bed_120')]),
        Want(Spot.wardrobe, [Pick('wardrobe_6'), Pick('wardrobe_4'), Pick('wardrobe_kids')]),
        Want(Spot.bedside, [Pick('nightstand')], count: 2),
        Want(Spot.storage, [Pick('dresser'), Pick('chest')]),
        Want(Spot.rug, [Pick('rug_shaggy')], anchor: Spot.bed),
      ],
      RoomRole.kids: [
        _curtains,
        Want(Spot.single, [Pick('bed_90'), Pick('bunk_bed')], count: 2),
        Want(Spot.wardrobe, [Pick('wardrobe_kids')]),
        Want(Spot.desk, [Pick('desk'), Pick('desk', w: 85)]),
        Want(Spot.chair, [Pick('desk_chair')], anchor: Spot.desk),
        Want(Spot.bedside, [Pick('nightstand', color: _white)]),
        Want(Spot.rug, [Pick('rug_kids'), Pick('rug_round')]),
      ],
      RoomRole.guest: [
        _curtains,
        Want(Spot.single, [Pick('bed_90', color: 0xFF5E9BA8), Pick('bunk_bed', design: 'metal')], count: 2),
        Want(Spot.wardrobe, [Pick('wardrobe_kids')]),
        Want(Spot.desk, [Pick('desk'), Pick('desk', w: 85)]),
        Want(Spot.chair, [Pick('desk_chair')], anchor: Spot.desk),
        Want(Spot.storage, [Pick('bookshelf')]),
        Want(Spot.rug, [Pick('rug_round'), Pick('rug_checks')]),
      ],
      RoomRole.reception: [
        _curtains,
        Want(Spot.sofa, [Pick('sofa_3', color: 0xFF5E6B73), Pick('sofa_2', color: 0xFF5E6B73)]),
        Want(Spot.tv, [Pick('tv_unit'), Pick('media_unit')]),
        Want(Spot.coffee, [Pick('coffee_drawer'), Pick('coffee_table')]),
        Want(Spot.seat, [Pick('sofa_2', color: 0xFF5E6B73), Pick('armchair', color: 0xFFC2603A)]),
        Want(Spot.seat, [Pick('armchair', color: 0xFFC2603A)]),
        Want(Spot.nearDining, [Pick('buffet')]),
        Want(Spot.dining, [Pick('dining_6'), Pick('dining_4')]),
        Want(Spot.rug, [Pick('rug_200'), Pick('rug_checks')], anchor: Spot.coffee),
        Want(Spot.corner, [Pick('plant')], anchor: Spot.sofa),
      ],
      RoomRole.kitchen: [
        Want(Spot.sink, [Pick('kitchen_sink'), Pick('kitchen_sink', w: 80)]),
        Want(Spot.counter, [Pick('kitchen_base_80'), Pick('kitchen_base_60')]),
        Want(Spot.cooker, [Pick('stove_90'), Pick('stove_60')]),
        Want(Spot.above, [Pick('hood_60')], anchor: Spot.cooker),
        Want(Spot.fridge, [Pick('fridge')]),
        Want(Spot.counter, [
          Pick('kitchen_base_120'),
          Pick('kitchen_base_80'),
          Pick('kitchen_base_60'),
        ], count: 3),
        Want(Spot.washer, [Pick('washer')]),
        Want(Spot.upper, [Pick('kitchen_wall_80')], count: 4),
        Want(Spot.onTop, [Pick('microwave')], anchor: Spot.counter),
      ],
      RoomRole.bathroom: [
        ..._bath,
        Want(Spot.rug, [Pick('bath_mat')], anchor: Spot.basin),
      ],
      RoomRole.utility: [
        Want(Spot.loose, [Pick('washer')]),
      ],
      RoomRole.balcony: [
        Want(Spot.loose, [Pick('drying_rack')]),
        Want(Spot.corner, [Pick('plant')]),
      ],
    },
  ),
];
