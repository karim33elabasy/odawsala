import 'dart:convert';

import '../core/design.dart';
import '../core/scene_builder.dart';
import '../core/shapes.dart';
import '../core/catalog.dart';
import '../editor/editor_controller.dart';

enum CameraMode { orbit, walk }

/// Mirrors the editor into Unity and feeds touches back.
///
/// Protocol (JSON strings, see docs/ARCHITECTURE.md):
///   Flutter -> Unity: ping, load, put, move, remove, select, paint, camera, walk
///   Unity -> Flutter: ready, tap, drag, drop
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
  final Map<String, (PlacedItem, bool)> _sent = {};
  Map<String, int> _sentPaint = {};
  String? _sentSelection;

  void dispose() => controller.removeListener(_sync);

  void _post(Map<String, dynamic> message) => _send(jsonEncode(message));

  void onMessage(String text) {
    final m = jsonDecode(text) as Map<String, dynamic>;
    switch (m['type']) {
      case 'ready':
        _loadAll();
      case 'tap':
        final id = m['id'] as String? ?? '';
        controller.selectItem(id.isEmpty ? null : id);
      case 'drag':
        controller.dragTo(m['id'] as String, (m['x'] as num).toDouble(), (m['y'] as num).toDouble());
      case 'drop':
        controller.endDrag();
    }
  }

  void setCamera(CameraMode mode) {
    _mode = mode;
    if (_ready) _post({'type': 'camera', 'mode': mode.name});
  }

  /// Joystick input for walking, each axis in -1..1.
  void walk(double right, double forward) {
    if (_ready) _post({'type': 'walk', 'x': right, 'y': forward});
  }

  void _loadAll() {
    _sent.clear();
    _sentPaint = {};
    _sentSelection = null;
    _ready = true;
    _post({'type': 'load', 'scene': ApartmentScene.build(controller.plan).toJson()});
    _sync();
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
      final sameLook =
          before != null &&
          before.$1.type.id == item.type.id &&
          before.$1.effectiveColor == item.effectiveColor;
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
          'finish': p.finish.name,
          'color': toHex(p.finish == Finish.main ? i.effectiveColor : p.finish.argb),
        },
    ],
  };
}
