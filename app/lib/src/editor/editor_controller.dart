import 'package:flutter/foundation.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import '../core/placement.dart';
import '../core/plan.dart';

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
  String? _selectedId;
  String? _selectedRoomId;
  String? _notice;

  static const int _historyLimit = 100;

  Design get design => _design;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  String? get selectedRoomId => _selectedRoomId;
  String? get selectedId => _selectedId;
  bool get dragging => _dragged != null;

  /// Items as they should be drawn now, including an uncommitted drag.
  List<PlacedItem> get items => [for (final i in _design.items) i.id == _dragged?.id ? _dragged! : i];

  PlacedItem? get selected => items.where((i) => i.id == _selectedId).firstOrNull;

  /// Why the piece being dragged cannot stay where it is, if it cannot.
  PlacementIssue? get dragIssue => _dragged == null ? null : rules.check(_dragged!, _design.items);

  /// Doors the piece being dragged would be in the way of.
  List<DoorClearance> get doorsInTheWay => _dragged == null ? const [] : rules.doorsInTheWay(_dragged!);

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
    to.add(_design);
    _design = from.removeLast();
    if (_design.items.every((i) => i.id != _selectedId)) _selectedId = null;
    onSave?.call(_design);
    notifyListeners();
  }

  void selectItem(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }

  void selectRoom(String? id) {
    _selectedRoomId = id;
    _selectedId = null;
    notifyListeners();
  }

  String _newId() {
    var n = _design.items.length + 1;
    while (_design.items.any((i) => i.id == 'item$n')) {
      n++;
    }
    return 'item$n';
  }

  void add(FurnitureType type) {
    final room = _selectedRoomId == null ? null : plan.roomById(_selectedRoomId!);
    final spot = rules.findSpot(_newId(), type, _design.items, preferred: room);
    if (spot == null) {
      _say('مفيش مكان فاضي يكفي «${type.nameAr}»');
      return;
    }
    _selectedId = spot.id;
    _commit(_design.copyWith(items: [..._design.items, spot]));
    if (room != null && rules.roomOf(spot) != room) {
      _say('«${type.nameAr}» مالهاش مكان في ${room.nameAr}، اتحطت في ${rules.roomOf(spot)!.nameAr}');
    }
  }

  void _replace(PlacedItem item) =>
      _commit(_design.copyWith(items: [for (final i in _design.items) i.id == item.id ? item : i]));

  void removeSelected() {
    final id = _selectedId;
    if (id == null) return;
    _dragged = null;
    _selectedId = null;
    _commit(
      _design.copyWith(
        items: [
          for (final i in _design.items)
            if (i.id != id) i,
        ],
      ),
    );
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
          spot.copyWith(color: source.color),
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
    const reach = 80, step = 10;
    PlacedItem? best;
    var bestDistance = double.infinity;
    for (var dx = -reach; dx <= reach; dx += step) {
      for (var dy = -reach; dy <= reach; dy += step) {
        final distance = (dx * dx + dy * dy).toDouble();
        if (distance >= bestDistance) continue;
        final moved = turned.copyWith(x: turned.x + dx, y: turned.y + dy);
        final candidate = distance == 0 ? moved : rules.snap(moved, _design.items);
        if (rules.check(candidate, _design.items) == null) {
          best = candidate;
          bestDistance = distance;
        }
      }
    }
    best == null ? _say('مفيش مساحة كفاية للّف هنا') : _replace(best);
  }

  void colorSelected(int argb) {
    final item = selected;
    if (item != null) _replace(item.copyWith(color: argb));
  }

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
    _dragged = rules.snap(base.copyWith(x: x, y: y), _design.items);
    notifyListeners();
  }

  /// Keeps the piece where it is if allowed, otherwise puts it back.
  void endDrag() {
    final item = _dragged;
    if (item == null) return;
    final issue = dragIssue;
    _dragged = null;
    issue == null ? _replace(item) : _say(issue.messageAr);
  }
}
