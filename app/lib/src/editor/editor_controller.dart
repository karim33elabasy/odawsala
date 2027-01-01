import 'package:flutter/foundation.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import '../core/doors.dart';
import '../core/floors.dart';
import '../core/furnish.dart';
import '../core/geometry.dart';
import '../core/placement.dart';
import '../core/plan.dart';
import '../core/shapes.dart';

/// Owns the design being edited. Every change, from the 2D plan or from Unity,
/// goes through here so undo, saving and the placement rules always apply.
class EditorController extends ChangeNotifier {
  EditorController({required this.plan, required this.catalog, required this._design, this.onSave})
    : rules = PlacementRules(plan);

  final ApartmentPlan plan;
  final Catalog catalog;
  final PlacementRules rules;
  final void Function(Design)? onSave;

  Design _design;
  final List<Design> _undo = [], _redo = [];
  PlacedItem? _dragged;
  bool _resizing = false;
  String? _selectedId;
  String? _selectedRoomId;
  String? _doorId;
  final Set<String> _openDoors = {};
  String? _notice;
  Viewpoint? _view;

  /// Where the user last put or moved something.
  Room? _lastRoom;

  static const int _historyLimit = 100;

  Design get design => _design;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  String? get selectedRoomId => _selectedRoomId;
  String? get selectedId => _selectedId;
  bool get dragging => _dragged != null && !_resizing;

  /// Items as they should be drawn now, including an uncommitted drag.
  List<PlacedItem> get items => _dragged == null ? [..._design.items] : _withChanged(_dragged!);

  /// The design's items with [item] in its new state, and whatever stands on
  /// it carried along.
  List<PlacedItem> _withChanged(PlacedItem item) {
    final before = _design.items.where((i) => i.id == item.id).firstOrNull;
    if (before == null) return [..._design.items, item];
    final riders = {
      for (final i in _design.items)
        if (i.type.onTop && i.type.z > 0 && rules.supportOf(i, _design.items)?.id == item.id) i.id,
    };
    if (riders.isEmpty) {
      return [for (final i in _design.items) i.id == item.id ? item : i];
    }
    final turn = (item.quarterTurns - before.quarterTurns) % 4;
    PlacedItem carried(PlacedItem r) {
      final at = RectCm(r.x - before.x, r.y - before.y, r.x - before.x, r.y - before.y).rotated(turn);
      return rules.rest(
        r.copyWith(x: item.x + at.cx, y: item.y + at.cy, quarterTurns: r.quarterTurns + turn),
        [item],
      );
    }

    return [
      for (final i in _design.items)
        if (i.id == item.id) item else if (riders.contains(i.id)) carried(i) else i,
    ];
  }

  PlacementIssue? _issueOf(PlacedItem item) {
    final all = _withChanged(item);
    final carried = {
      for (final i in all)
        if (!_design.items.contains(i)) i.id,
    };
    for (final i in all) {
      if (!carried.contains(i.id)) continue;
      final issue = rules.check(i, all);
      if (issue != null) return issue;
    }
    return null;
  }

  PlacedItem? get selected => items.where((i) => i.id == _selectedId).firstOrNull;

  /// Why the piece being dragged cannot stay where it is, if it cannot.
  PlacementIssue? get dragIssue => _dragged == null ? null : _issueOf(_dragged!);

  /// Doors the piece being dragged would be in the way of.
  List<DoorClearance> get doorsInTheWay => _dragged == null ? const [] : rules.doorsInTheWay(_dragged!);

  /// Whether the properties of the selected piece are on show.
  bool get inspecting => _inspecting;
  bool _inspecting = false;

  void inspect(bool on) {
    _inspecting = on;
    notifyListeners();
  }

  /// What the user added lately, newest first.
  List<FurnitureType> get recent => _recent;
  final List<FurnitureType> _recent = [];

  /// Catalogue ids of the pieces in [room], or anywhere.
  Set<String> presentIn(Room? room) => {
    for (final i in _design.items)
      if (room == null || rules.roomOf(i) == room) i.type.id,
  };

  /// Returns the pending message for the user once, then clears it.
  String? takeNotice() {
    final n = _notice;
    _notice = null;
    return n;
  }

  void _commit(Design next) {
    _undo.add(_design);
    if (_undo.length > _historyLimit) _undo.removeAt(0);
    _redo.clear();
    _design = next;
    onSave?.call(next);
    notifyListeners();
  }

  void _say(String message) {
    _notice = message;
    notifyListeners();
  }

  void undo() => _step(_undo, _redo);
  void redo() => _step(_redo, _undo);

  void _step(List<Design> from, List<Design> to) {
    if (from.isEmpty) return;
    _dragged = null;
    _resizing = false;
    to.add(_design);
    _design = from.removeLast();
    if (_design.items.every((i) => i.id != _selectedId)) _selectedId = null;
    onSave?.call(_design);
    notifyListeners();
  }

  void selectItem(String? id) {
    if (_selectedId == id && _doorId == null) return;
    _selectedId = id;
    _doorId = null;
    notifyListeners();
  }

  void selectRoom(String? id) {
    _selectedRoomId = id;
    _selectedId = null;
    _doorId = null;
    notifyListeners();
  }

  // Doors -----------------------------------------------------------------

  /// Every door that opens and closes.
  late final List<Opening> doors = [
    for (final o in plan.openings)
      if (o.kind == OpeningKind.door || o.kind == OpeningKind.balconyDoor) o,
  ];

  Opening? get selectedDoor => doors.where((d) => d.id == _doorId).firstOrNull;
  bool isOpen(String doorId) => _openDoors.contains(doorId);
  String doorName(Opening door) {
    if (door.kind == OpeningKind.balconyDoor) return 'باب البلكونة';
    final into = plan.roomsBeside(door).where((r) => r.type != RoomType.corridor).firstOrNull;
    if (plan.roomsBeside(door).length < 2) return 'باب الشقة';
    return into == null ? 'باب' : 'باب ${into.nameAr}';
  }

  DoorSwing swingOf(Opening door) => _design.swingOf(plan, door);

  void selectDoor(String? id) {
    if (_doorId == id) return;
    _doorId = id;
    if (id != null) _selectedId = null;
    notifyListeners();
  }

  /// Opening a door is looking around, not designing, so it is not undoable.
  void toggleDoor(String id) {
    if (!_openDoors.remove(id)) _openDoors.add(id);
    notifyListeners();
  }

  void toggleAllDoors() {
    _openDoors.length == doors.length ? _openDoors.clear() : _openDoors.addAll(doors.map((d) => d.id));
    notifyListeners();
  }

  void flipHinge() => _swing((s) => s.copyWith(hingeAtEnd: !s.hingeAtEnd));
  void flipSide() => _swing((s) => s.copyWith(positiveSide: !s.positiveSide));

  void _swing(DoorSwing Function(DoorSwing) change) {
    final door = selectedDoor;
    if (door == null || door.sliding) return;
    _openDoors.add(door.id);
    _commit(_design.copyWith(doors: {..._design.doors, door.id: change(swingOf(door))}));
  }

  // Furniture -------------------------------------------------------------

  String _newId() {
    var n = _design.items.length + 1;
    while (_design.items.any((i) => i.id == 'item$n')) {
      n++;
    }
    return 'item$n';
  }

  void add(FurnitureType type) {
    var room = _selectedRoomId == null ? null : plan.roomById(_selectedRoomId!);
    final view = _view;
    if (view != null && room != null) {
      for (final r in {room, ?plan.roomAt(view.lookX, view.lookY)}) {
        if (!r.furnishable) continue;
        final near = rules.findSpotNear(view, r, _newId(), type, _design.items);
        if (near != null) return _insert(near);
      }
      // Nothing much fits in the corridor, so there it may go elsewhere.
      if (room.type != RoomType.corridor) {
        return _say('مفيش مكان فاضي في ${room.nameAr} يكفي «${type.nameAr}»');
      }
    } else if (room == null && type.rooms.contains(_lastRoom?.type)) {
      room = _lastRoom;
    }
    final spot = rules.findSpot(_newId(), type, _design.items, preferred: room);
    if (spot == null) {
      _say('مفيش مكان فاضي يكفي «${type.nameAr}»');
      return;
    }
    _insert(spot);
    if (_selectedRoomId != null && rules.roomOf(spot) != room) {
      _say('«${type.nameAr}» مالهاش مكان في ${room!.nameAr}، اتحطت في ${rules.roomOf(spot)!.nameAr}');
    }
  }

  /// Puts a new piece where the user dropped it, or as near as it fits.
  void addAt(FurnitureType type, double x, double y) {
    final dropped = PlacedItem(id: _newId(), type: type, x: x, y: y);
    final wall = rules.facingRoom(dropped);
    final spot = rules.settle(rules.snap(wall, _design.items, within: 30), _design.items, reach: 150);
    spot == null ? _say('«${type.nameAr}» مالهاش مكان هنا') : _insert(spot);
  }

  /// Follows someone walking through the flat, so that what they add lands in
  /// front of them. Null when they stop walking.
  void walkTo(Viewpoint? view) {
    _view = view;
    final room = view == null ? null : plan.roomAt(view.x, view.y);
    // In a doorway they are still in the room they came from.
    if (room == null || !room.furnishable || room.id == _selectedRoomId) return;
    _selectedRoomId = room.id;
    notifyListeners();
  }

  void _insert(PlacedItem item) {
    _selectedId = item.id;
    _lastRoom = rules.roomOf(item);
    _doorId = null;
    _recent
      ..remove(item.type.base)
      ..insert(0, item.type.base);
    if (_recent.length > 12) _recent.removeLast();
    _commit(_design.copyWith(items: [..._design.items, item]));
  }

  void _replace(PlacedItem item) => _commit(_design.copyWith(items: _withChanged(item)));

  void removeSelected() {
    final id = _selectedId;
    if (id == null) return;
    _dragged = null;
    _resizing = false;
    _selectedId = null;
    final left = [
      for (final i in _design.items)
        if (i.id != id) i,
    ];
    // What stood on the piece comes down to the floor, or goes to a free spot.
    for (final (n, i) in left.indexed) {
      if (!i.type.onTop) continue;
      final down = rules.settle(i, left);
      if (down != null) left[n] = down;
    }
    _commit(_design.copyWith(items: left));
  }

  void duplicateSelected() {
    final source = selected;
    if (source == null) return;
    final copyId = _newId();
    final room = rules.roomOf(source);
    // Right beside the original first, so rows of cabinets line up.
    for (final (dx, dy) in [
      (source.bounds.w, 0.0),
      (-source.bounds.w, 0.0),
      (0.0, source.bounds.d),
      (0.0, -source.bounds.d),
    ]) {
      final copy = source.copyWith(id: copyId, x: source.x + dx, y: source.y + dy);
      if (rules.roomOf(copy) == room && rules.check(copy, _design.items) == null) {
        _selectedId = copyId;
        _commit(_design.copyWith(items: [..._design.items, copy]));
        return;
      }
    }
    final spot = rules.findSpot(copyId, source.type, _design.items, preferred: room);
    if (spot == null) {
      _say('مفيش مكان فاضي لنسخة تانية');
      return;
    }
    _selectedId = copyId;
    _commit(
      _design.copyWith(
        items: [
          ..._design.items,
          spot.copyWith(color: source.color, material: source.material, accents: source.accents),
        ],
      ),
    );
  }

  /// Quarter turn. If the turned piece does not fit in place, nudges it to the
  /// nearest spot where it does.
  void rotateSelected() {
    final source = selected;
    if (source == null) return;
    final turned = source.copyWith(quarterTurns: source.quarterTurns + 1);
    final best = _settled(turned);
    best == null ? _say('مفيش مساحة كفاية للّف هنا') : _replace(best);
  }

  PlacedItem? _settled(PlacedItem item) {
    if (_issueOf(item) == null) return item;
    final best = rules.settle(item, _design.items);
    return best == null || _issueOf(best) != null ? null : best;
  }

  void colorSelected(int argb) {
    final item = selected;
    if (item != null) _replace(item.copyWith(color: argb));
  }

  void accentSelected(Finish surface, int argb) {
    final item = selected;
    if (item != null) _replace(item.copyWith(accents: {...item.accents, surface: argb}));
  }

  void materialSelected(Finish material) {
    final item = selected;
    if (item != null) _replace(item.copyWith(material: material));
  }

  void designSelected(ShapeDesign design) {
    final item = selected;
    if (item != null) _replace(item.copyWith(type: item.type.designed(design)));
  }

  /// Shows the selected piece at a new size without committing to it, so it can
  /// follow a slider. A side that touches a wall stays there.
  void resizeTo(Measure m, double value) => _preview((t) => t.resized(m, value));

  /// The same for a length that only this shape has.
  void stretchTo(ShapeOption o, double value) => _preview((t) => t.withOption(o, value));

  void optionSelected(ShapeOption o, double value) {
    stretchTo(o, value);
    endResize();
  }

  void _preview(FurnitureType Function(FurnitureType) change) {
    final source = _design.items.where((i) => i.id == _selectedId).firstOrNull;
    if (source == null) return;
    final from = _dragged ?? source;
    final next = source.copyWith(type: change(from.type));
    final walls = rules.wallsTouched(source);
    final a = source.bounds, b = next.bounds;
    double hold(bool low, bool high, double atLow, double atHigh) => low == high ? 0 : (low ? atLow : atHigh);
    _resizing = true;
    _dragged = next.copyWith(
      x: next.x + hold(walls.x0, walls.x1, a.x0 - b.x0, a.x1 - b.x1),
      y: next.y + hold(walls.y0, walls.y1, a.y0 - b.y0, a.y1 - b.y1),
    );
    notifyListeners();
  }

  /// Keeps the size shown by [resizeTo], moving the piece a little if it has to.
  void endResize() {
    final item = _dragged;
    if (item == null || !_resizing) return;
    final fits = _settled(item);
    _dragged = null;
    _resizing = false;
    fits == null ? _say('المقاس ده مش هيكفي هنا') : _replace(fits);
  }

  /// Back to the catalogue's size, design and colours.
  void resetSelected() {
    final item = selected;
    if (item == null) return;
    final fits = _settled(rules.rest(item.reset(), _design.items));
    fits == null ? _say('المقاس الأصلي مش هيكفي هنا') : _replace(fits);
  }

  // Ready-made furnishing -------------------------------------------------

  /// How many pieces stand in the room [roomId], or in the whole flat.
  int countIn(String? roomId) {
    if (roomId == null) return _design.items.length;
    final room = plan.roomById(roomId);
    return _design.items.where((i) => rules.roomOf(i) == room).length;
  }

  /// Furnishes every room in [style], in place of whatever stands there.
  void furnishAll(FurnishStyle style) {
    final next = furnish(plan, catalog, _design, style);
    _swap(
      next,
      next.items.isEmpty
          ? 'ستايل «${style.nameAr}» ملقاش مكان لحاجة في الشقة دي'
          : 'الشقة اتفرشت «${style.nameAr}»: ${next.items.length} قطعة. غيّر فيها براحتك، ولو مش عاجباك دوس رجوع',
    );
  }

  /// Furnishes one room in [style], in place of whatever stands in it.
  void furnishRoom(String roomId, FurnishStyle style) {
    final room = plan.roomById(roomId);
    if (room == null || !room.furnishable) return;
    final next = furnish(plan, catalog, _design, style, only: room);
    final added = next.items.where((i) => rules.roomOf(i) == room).length;
    if (added == 0 && countIn(roomId) == 0) {
      return _say('ستايل «${style.nameAr}» مفيهوش حاجة لـ${room.nameAr}');
    }
    _selectedRoomId = roomId;
    _swap(next, '${room.nameAr} اتفرشت «${style.nameAr}»: $added قطعة');
  }

  /// Takes every piece out of one room.
  void clearRoom(String roomId) {
    final room = plan.roomById(roomId);
    if (room == null) return;
    final removed = countIn(roomId);
    if (removed == 0) return _say('${room.nameAr} فاضية أصلًا');
    _swap(emptied(plan, _design, only: room), 'اتشال $removed قطعة من ${room.nameAr}');
  }

  /// Takes every piece out of the flat. Walls and floors stay as they are.
  void clearAll() {
    final removed = _design.items.length;
    if (removed == 0) return _say('الشقة فاضية أصلًا');
    _swap(emptied(plan, _design), 'اتشال العفش كله: $removed قطعة');
  }

  /// One undoable step that changes many pieces at once.
  void _swap(Design next, String notice) {
    _dragged = null;
    _resizing = false;
    _selectedId = null;
    _doorId = null;
    _inspecting = false;
    _notice = notice;
    _commit(next);
  }

  // Walls and floors ------------------------------------------------------

  /// In one room, or in the whole flat when [roomId] is null.
  void layFloor(String? roomId, Floor floor) => _commit(
    _design.copyWith(
      floors: {
        ..._design.floors,
        for (final r in plan.rooms)
          if (roomId == null ? r.furnishable : r.id == roomId) r.id: floor,
      },
    ),
  );

  void paintRoom(String roomId, int argb) =>
      _commit(_design.copyWith(wallColors: {..._design.wallColors, roomId: argb}));

  void paintAllRooms(int argb) => _commit(
    _design.copyWith(
      wallColors: {
        for (final r in plan.rooms)
          if (r.furnishable) r.id: argb,
      },
    ),
  );

  void dragTo(String id, double x, double y) {
    final base = _design.items.where((i) => i.id == id).firstOrNull;
    if (base == null) return;
    _selectedId = id;
    _doorId = null;
    _resizing = false;
    final others = _design.items;
    _dragged = rules.rest(rules.snap(base.copyWith(x: x, y: y), others), others);
    notifyListeners();
  }

  /// Keeps the piece where it is if allowed, otherwise puts it back.
  void endDrag() {
    final item = _dragged;
    if (item == null || _resizing) return;
    final issue = dragIssue;
    _dragged = null;
    if (issue != null) return _say(issue.messageAr);
    _lastRoom = rules.roomOf(item);
    _replace(item);
  }
}
