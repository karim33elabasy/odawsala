import 'dart:convert';

import '../core/design.dart';
import '../core/catalog.dart';
import '../core/floors.dart';
import '../core/placement.dart';
import '../core/scene_builder.dart';
import '../editor/editor_controller.dart';

enum CameraMode { orbit, walk }

/// Mirrors the editor into Unity and feeds touches back.
///
/// Protocol (JSON strings, see docs/ARCHITECTURE.md):
///   Flutter -> Unity: ping, load, put, move, remove, select, paint, floor,
///     doors, camera, walls, walk
///   Unity -> Flutter: ready, tap, drag, drop, door, near, at
class UnityLink {
  UnityLink(this.controller, this._send) {
    controller.addListener(_sync);
    // Unity stays loaded between screens, so it may already be listening.
    _post({'type': 'ping'});
  }

  final EditorController controller;
  final void Function(String json) _send;

  bool _ready = false;
  CameraMode _mode = CameraMode.orbit;
  double _wallCm = defaultWallCm;

  /// How high the walls stand when looking in from above.
  static const double defaultWallCm = 120;
  final Map<String, (PlacedItem, bool)> _sent = {};
  Map<String, int> _sentPaint = {};
  final Map<String, Floor> _sentFloors = {};
  final Map<String, (bool, bool, bool)> _sentDoors = {};
  String? _sentSelection;

  void dispose() {
    controller
      ..removeListener(_sync)
      ..walkTo(null);
  }

  void _post(Map<String, dynamic> message) => _send(jsonEncode(message));

  void onMessage(String text) {
    final m = jsonDecode(text) as Map<String, dynamic>;
    switch (m['type']) {
      case 'ready':
        _loadAll();
      case 'tap':
        final id = m['id'] as String? ?? '';
        controller.selectItem(id.isEmpty ? null : id);
        if (id.isEmpty && _mode == CameraMode.orbit) _tapFloor(m);
      case 'drag':
        controller.dragTo(m['id'] as String, (m['x'] as num).toDouble(), (m['y'] as num).toDouble());
      case 'drop':
        controller.endDrag();
      case 'door':
        controller
          ..selectDoor(m['id'] as String)
          ..toggleDoor(m['id'] as String);
      case 'at':
        double n(String k) => (m[k] as num).toDouble();
        if (_mode == CameraMode.walk) controller.walkTo(Viewpoint(n('x'), n('y'), n('lookX'), n('lookY')));
      case 'near':
        _near(m['id'] as String? ?? '');
    }
  }

  /// The door the walker stands at shows its button; walking away hides it.
  void _near(String id) {
    if (id.isNotEmpty) {
      if (controller.selected == null || !controller.inspecting) controller.selectDoor(id);
    } else {
      controller.selectDoor(null);
    }
  }

  /// Picks the room, as a tap on the 2D plan does.
  void _tapFloor(Map<String, dynamic> m) {
    if (m['hit'] != true) return controller.selectRoom(null);
    final room = controller.plan.roomAt((m['x'] as num).toDouble(), (m['y'] as num).toDouble());
    controller.selectRoom(room != null && room.furnishable ? room.id : null);
  }

  void setWallHeight(double cm) {
    _wallCm = cm;
    if (_ready) _post({'type': 'walls', 'h': cm});
  }

  void setCamera(CameraMode mode) {
    _mode = mode;
    if (mode == CameraMode.orbit) controller.walkTo(null);
    if (_ready) _post({'type': 'camera', 'mode': mode.name});
  }

  /// Joystick input for walking, each axis in -1..1.
  void walk(double right, double forward) {
    if (_ready) _post({'type': 'walk', 'x': right, 'y': forward});
  }

  void _loadAll() {
    _sent.clear();
    _sentPaint = {};
    _sentFloors.clear();
    _sentDoors.clear();
    _sentSelection = null;
    _ready = true;
    _post({'type': 'load', 'scene': ApartmentScene.build(controller.plan).toJson()});
    _sync();
    setWallHeight(_wallCm);
    setCamera(_mode);
  }

  void _sync() {
    if (!_ready) return;
    final paint = {for (final r in controller.plan.rooms) r.id: controller.design.wallColor(r.id)};
    final repainted = [
      for (final e in paint.entries)
        if (_sentPaint[e.key] != e.value) {'room': e.key, 'color': toHex(e.value)},
    ];
    if (repainted.isNotEmpty) _post({'type': 'paint', 'rooms': repainted});
    _sentPaint = paint;

    final design = controller.design, plan = controller.plan;
    final laid = [
      for (final (id, floor) in [
        for (final r in plan.rooms) (r.id, design.floorOf(r)),
        // Doorways take the floor of the first room, the one you enter by.
        (ApartmentScene.thresholdId, design.floorOf(plan.rooms.first)),
      ])
        if (_sentFloors[id] != floor)
          {'room': id, 'color': toHex((_sentFloors[id] = floor).color), 'finish': floor.kind.name},
    ];
    if (laid.isNotEmpty) _post({'type': 'floor', 'rooms': laid});

    final turned = <Map<String, dynamic>>[];
    for (final door in controller.doors) {
      final swing = controller.swingOf(door), open = controller.isOpen(door.id);
      final now = (open, swing.hingeAtEnd, swing.positiveSide);
      if (_sentDoors[door.id] == now) continue;
      _sentDoors[door.id] = now;
      turned.add({'id': door.id, 'open': open, 'end': swing.hingeAtEnd, 'positive': swing.positiveSide});
    }
    if (turned.isNotEmpty) _post({'type': 'doors', 'doors': turned});

    final items = controller.items;
    final ids = {for (final i in items) i.id};
    for (final gone in _sent.keys.where((id) => !ids.contains(id)).toList()) {
      _sent.remove(gone);
      _post({'type': 'remove', 'id': gone});
    }
    final issue = controller.dragIssue;
    for (final item in items) {
      final ok = !(controller.dragging && item.id == controller.selectedId && issue != null);
      final before = _sent[item.id];
      if (before != null && identical(before.$1, item) && before.$2 == ok) continue;
      final sameLook = before != null && before.$1.looksLike(item);
      _post(sameLook ? _pose('move', item, ok) : {..._pose('put', item, ok), ...look(item)});
      _sent[item.id] = (item, ok);
    }
    if (_sentSelection != controller.selectedId) {
      _sentSelection = controller.selectedId;
      _post({'type': 'select', 'id': _sentSelection ?? ''});
    }
  }

  Map<String, dynamic> _pose(String type, PlacedItem i, bool ok) => {
    'type': type,
    'id': i.id,
    'x': i.x,
    'y': i.y,
    'z': i.type.z,
    'turns': i.quarterTurns,
    'ok': ok,
  };

  static Map<String, dynamic> look(PlacedItem i) => {
    'rug': i.type.isRug,
    'parts': [
      for (final p in i.type.parts)
        {
          'kind': p.kind.name,
          'x': p.cx,
          'y': p.cy,
          'z': p.z,
          'w': p.w,
          'd': p.d,
          'h': p.h,
          'bevel': p.bevel,
          'finish': i.finishOf(p).name,
          'color': toHex(i.colorOf(p)),
        },
    ],
  };
}
