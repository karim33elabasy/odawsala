import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import '../core/geometry.dart';
import '../core/orientation.dart';
import '../core/plan.dart';
import '../core/scene_builder.dart';
import '../theme.dart';
import 'editor_controller.dart';
import 'floor_painter.dart';
import 'furniture_painter.dart';

/// The 2D editor. One finger on a piece moves it, elsewhere it pans; two
/// fingers zoom. Mouse wheel zooms too.
class PlanCanvas extends StatefulWidget {
  const PlanCanvas({super.key, required this.controller});

  final EditorController controller;

  @override
  State<PlanCanvas> createState() => _PlanCanvasState();
}

class _PlanCanvasState extends State<PlanCanvas> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _zoomAtStart = 1;
  Offset _focalAtStart = Offset.zero, _panAtStart = Offset.zero;
  String? _dragId;
  Offset _grab = Offset.zero;
  late final ApartmentScene _scene = ApartmentScene.build(widget.controller.plan);

  EditorController get _c => widget.controller;

  _View _view(Size size) => _View.fit(size, _c.plan.bounds, _zoom, _pan);

  /// Topmost piece under a point. Rugs lose to whatever stands on them, and
  /// small pieces get a finger-sized target.
  PlacedItem? _itemAt(Offset plan, double cmPerPixel) {
    final slack = math.min(12 * cmPerPixel, 12.0);
    PlacedItem? hit(double by) {
      final found = _c.items.where((i) => i.footprint.any((r) => r.inflate(by).contains(plan.dx, plan.dy)));
      return found.fold<PlacedItem?>(
        null,
        (best, i) => best == null || i.type.top >= best.type.top ? i : best,
      );
    }

    final selected = _c.selected;
    if (selected != null && selected.footprint.any((r) => r.inflate(slack).contains(plan.dx, plan.dy))) {
      return selected;
    }
    return hit(0) ?? hit(slack);
  }

  Opening? _doorAt(Offset plan, double cmPerPixel) {
    final slack = math.max(6.0, 14 * cmPerPixel);
    return _c.doors.where((d) => d.rect.inflate(slack).contains(plan.dx, plan.dy)).firstOrNull;
  }

  void _zoomBy(double factor, Offset focal, Size size) {
    final next = (_zoom * factor).clamp(0.8, 6.0);
    final k = next / _zoom;
    final centre = size.center(Offset.zero);
    setState(() {
      _pan = (focal - centre) - ((focal - centre) - _pan) * k;
      _zoom = next;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final view = _view(size);
      return Listener(
        onPointerSignal: (e) {
          if (e is PointerScrollEvent) _zoomBy(math.exp(-e.scrollDelta.dy / 400), e.localPosition, size);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final p = view.toPlan(d.localPosition);
            final item = _itemAt(p, 1 / view.scale);
            if (item != null) return _c.selectItem(item.id);
            final door = _doorAt(p, 1 / view.scale);
            if (door != null) return _c.selectDoor(door.id);
            final room = _c.plan.roomAt(p.dx, p.dy);
            _c.selectRoom(room != null && room.furnishable ? room.id : null);
          },
          onScaleStart: (d) {
            _zoomAtStart = _zoom;
            _panAtStart = _pan;
            _focalAtStart = d.localFocalPoint;
            if (d.pointerCount == 1) {
              final p = view.toPlan(d.localFocalPoint);
              final item = _itemAt(p, 1 / view.scale);
              if (item != null) {
                _dragId = item.id;
                _grab = p - Offset(item.x, item.y);
              }
            }
          },
          onScaleUpdate: (d) {
            final id = _dragId;
            if (id != null) {
              final p = view.toPlan(d.localFocalPoint) - _grab;
              _c.dragTo(id, p.dx, p.dy);
              return;
            }
            final next = (_zoomAtStart * d.scale).clamp(0.8, 6.0);
            final centre = size.center(Offset.zero);
            setState(() {
              _zoom = next;
              _pan =
                  (d.localFocalPoint - centre) -
                  ((_focalAtStart - centre) - _panAtStart) * (next / _zoomAtStart);
            });
          },
          onScaleEnd: (_) {
            if (_dragId != null) _c.endDrag();
            _dragId = null;
          },
          child: DragTarget<FurnitureType>(
            onAcceptWithDetails: (d) {
              final local = (context.findRenderObject()! as RenderBox).globalToLocal(d.offset);
              final p = view.toPlan(local);
              _c.addAt(d.data, p.dx, p.dy);
            },
            builder: (context, _, _) => ListenableBuilder(
              listenable: _c,
              builder: (context, _) => CustomPaint(
                size: size,
                painter: _PlanPainter(_scene, view, _c, Directionality.of(context)),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _View {
  const _View(this.scale, this.origin);

  factory _View.fit(Size size, RectCm bounds, double zoom, Offset pan) {
    const margin = 14.0;
    final fit = math.min((size.width - 2 * margin) / bounds.w, (size.height - 2 * margin) / bounds.d);
    final scale = math.max(fit, 0.01) * zoom;
    return _View(scale, size.center(Offset.zero) + pan + Offset(-bounds.cx * scale, bounds.cy * scale));
  }

  final double scale;

  /// Screen position of plan (0, 0).
  final Offset origin;

  Offset toPlan(Offset p) => Offset((p.dx - origin.dx) / scale, (origin.dy - p.dy) / scale);
  Offset toScreen(double x, double y) => Offset(origin.dx + x * scale, origin.dy - y * scale);
}

class _PlanPainter extends CustomPainter {
  _PlanPainter(this.scene, this.view, this.c, this.direction);

  final ApartmentScene scene;
  final _View view;
  final EditorController c;
  final TextDirection direction;

  static Rect _r(RectCm r) => Rect.fromLTRB(r.x0, r.y0, r.x1, r.y1);

  static Color _floor(RoomType t) => switch (t) {
    RoomType.bedroom => const Color(0xFFEBDDC6),
    RoomType.reception || RoomType.corridor => const Color(0xFFF3ECDF),
    RoomType.kitchen || RoomType.bathroom => const Color(0xFFDFE8E8),
    RoomType.shaft => const Color(0xFFB4B9B7),
    _ => const Color(0xFFD9DEDA),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final plan = c.plan;
    canvas
      ..save()
      ..translate(view.origin.dx, view.origin.dy)
      ..scale(view.scale, -view.scale);

    for (final f in scene.floors) {
      final room = plan.roomById(f.roomId);
      final area = _r(f.box.rect.inflate(0.3));
      room == null
          ? canvas.drawRect(area, Paint()..color = const Color(0xFFF3ECDF))
          : paintFloor(canvas, area, c.design.floorOf(room));
    }
    final active = c.selectedRoomId;
    if (active != null) {
      for (final r in plan.roomById(active)!.outline.rects) {
        canvas.drawRect(_r(r), Paint()..color = const Color(0x2614524F));
      }
    }

    // Wall paint, shown as a wide band just inside each room.
    for (final p in scene.paints) {
      if (p.box.z > 0 || p.box.h < 150) continue;
      final r = p.box.rect;
      final thick = r.w < r.d
          ? RectCm(r.x0 - 7, r.y0, r.x1 + 7, r.y1)
          : RectCm(r.x0, r.y0 - 7, r.x1, r.y1 + 7);
      canvas.drawRect(_r(thick), Paint()..color = Color(c.design.wallColor(p.roomId)));
    }
    for (final w in plan.walls) {
      canvas.drawRect(
        _r(w.rect),
        Paint()..color = w.height < plan.ceiling ? AppColors.muted : AppColors.wall,
      );
    }
    for (final col in plan.columns) {
      canvas.drawRect(_r(col.rect), Paint()..color = AppColors.column);
    }
    for (final o in scene.openings) {
      final r = o.box.rect;
      canvas.drawRect(
        _r(r),
        Paint()..color = o.opening.walkThrough ? const Color(0xFFF7F3EA) : const Color(0xFF8EC3DA),
      );
      final line = Paint()
        ..color = AppColors.primary
        ..strokeWidth = 1.5;
      if (o.opening.sliding) {
        // Two overlapping leaves on parallel tracks.
        for (final s in const [-1, 1]) {
          final mid = o.alongY ? r.cy : r.cx, half = (o.alongY ? r.d : r.w) / 2;
          final a = s < 0 ? mid - half : mid - 6, b = s < 0 ? mid + 6 : mid + half;
          o.alongY
              ? canvas.drawLine(Offset(r.cx + s * r.w / 5, a), Offset(r.cx + s * r.w / 5, b), line)
              : canvas.drawLine(Offset(a, r.cy + s * r.d / 5), Offset(b, r.cy + s * r.d / 5), line);
        }
      } else if (o.opening.kind == OpeningKind.door) {
        _door(canvas, o, line);
      } else if (o.opening.kind != OpeningKind.passage) {
        o.alongY
            ? canvas.drawLine(Offset(r.cx, r.y0), Offset(r.cx, r.y1), line)
            : canvas.drawLine(Offset(r.x0, r.cy), Offset(r.x1, r.cy), line);
      }
    }

    // While dragging, show the door areas; strongly where the piece is in the way.
    if (c.dragging) {
      final inTheWay = c.doorsInTheWay;
      for (final clear in plan.doorClearances) {
        canvas.drawRect(
          _r(clear.rect),
          Paint()..color = Color(inTheWay.contains(clear) ? 0x80C0342B : 0x1FC0342B),
        );
      }
    }

    final items = [...c.items]..sort((a, b) => a.type.top.compareTo(b.type.top));
    final issue = c.dragIssue;
    for (final i in items) {
      final hung = i.type.z >= 140;
      canvas
        ..save()
        ..translate(i.x, i.y)
        ..rotate(i.quarterTurns * math.pi / 2);
      if (hung) {
        canvas.saveLayer(null, Paint()..color = const Color(0x99000000));
      }
      paintFurniture(canvas, i);
      if (hung) canvas.restore();
      canvas.restore();
      if (i.id == c.selectedId) {
        final color = issue == null ? AppColors.accent : AppColors.error;
        for (final r in i.footprint) {
          if (issue != null) canvas.drawRect(_r(r), Paint()..color = const Color(0x55C0342B));
        }
        canvas.drawRect(
          _r(i.bounds.inflate(2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5 / view.scale
            ..color = color,
        );
      }
    }
    canvas.restore();

    for (final room in plan.rooms) {
      if (room.furnishable && !items.any((i) => !i.type.isRug && c.rules.roomOf(i) == room)) {
        _label(canvas, room);
      }
    }
    final selected = c.selected;
    if (selected != null) _sizes(canvas, selected);
  }

  /// The leaf standing open with the arc it sweeps, as on a drawing.
  void _door(Canvas canvas, OpeningBox o, Paint line) {
    final l = c.swingOf(o.opening).leaf(o.box.rect, o.alongY);
    final hinge = Offset(l.x, l.y), open = Offset(l.openX, l.openY), closed = Offset(l.closedX, l.closedY);
    final chosen = c.selectedDoor?.id == o.opening.id;
    if (chosen) {
      canvas.drawRect(_r(o.box.rect.inflate(3)), Paint()..color = AppColors.accent.withValues(alpha: 0.5));
    }
    final leaf = Paint()
      ..color = chosen ? AppColors.accent : const Color(0xFF7A5233)
      ..strokeWidth = 4;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x667A5233)
      ..strokeWidth = 1;
    canvas
      ..drawPath(
        Path()
          ..moveTo(open.dx, open.dy)
          ..arcToPoint(
            closed,
            radius: Radius.circular((open - hinge).distance),
            clockwise: (open - hinge).dx * (closed - hinge).dy - (open - hinge).dy * (closed - hinge).dx > 0,
          ),
        arc,
      )
      ..drawLine(hinge, c.isOpen(o.opening.id) ? open : closed, leaf);
  }

  void _label(Canvas canvas, Room room) {
    final r = room.outline.rects.reduce((a, b) => a.area >= b.area ? a : b);
    final upright = r.w < r.d * 0.5;
    final text = TextPainter(
      text: TextSpan(
        text: room.nameAr,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: math.min(13, 15 * view.scale + 3),
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: direction,
    )..layout(maxWidth: math.max(20, (upright ? r.d : r.w) * view.scale - 6));
    final at = view.toScreen(r.cx, r.cy);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(upright ? -math.pi / 2 : 0);
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore();
  }

  /// Distances from the selected piece to the room's walls on each side.
  void _sizes(Canvas canvas, PlacedItem item) {
    final room = c.rules.roomOf(item);
    if (room == null) return;
    final b = item.bounds;
    double? left, right, down, up;
    for (final e in room.outline.edges) {
      if (e.vertical && e.from < b.cy && e.to > b.cy) {
        if (e.at <= b.x0 + 1) left = math.max(left ?? e.at, e.at);
        if (e.at >= b.x1 - 1) right = math.min(right ?? e.at, e.at);
      } else if (!e.vertical && e.from < b.cx && e.to > b.cx) {
        if (e.at <= b.y0 + 1) down = math.max(down ?? e.at, e.at);
        if (e.at >= b.y1 - 1) up = math.min(up ?? e.at, e.at);
      }
    }
    void measure(Offset a, Offset z, double cm) {
      if (cm < 5) return;
      canvas.drawLine(
        a,
        z,
        Paint()
          ..color = AppColors.accent
          ..strokeWidth = 1.5,
      );
      final t = TextPainter(
        text: TextSpan(
          text: cm.round().toString(),
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: AppColors.accent,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final box = Rect.fromCenter(center: (a + z) / 2, width: t.width + 8, height: t.height + 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = AppColors.card,
      );
      t.paint(canvas, box.topLeft + const Offset(4, 1));
    }

    if (left != null) measure(view.toScreen(left, b.cy), view.toScreen(b.x0, b.cy), b.x0 - left);
    if (right != null) measure(view.toScreen(b.x1, b.cy), view.toScreen(right, b.cy), right - b.x1);
    if (down != null) measure(view.toScreen(b.cx, down), view.toScreen(b.cx, b.y0), b.y0 - down);
    if (up != null) measure(view.toScreen(b.cx, b.y1), view.toScreen(b.cx, up), up - b.y1);
  }

  @override
  bool shouldRepaint(_PlanPainter old) => true;
}

/// Small picture of a plan for the home screen: floors and walls, and the
/// pieces of [design] as plain blocks. [entrance] marks the front door.
class PlanThumb extends StatelessWidget {
  const PlanThumb(this.scene, {super.key, this.design, this.entrance = false});

  final ApartmentScene scene;
  final Design? design;
  final bool entrance;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PlanThumbPainter(scene, design, entrance));
}

class _PlanThumbPainter extends CustomPainter {
  _PlanThumbPainter(this.scene, this.design, this.entrance);

  final ApartmentScene scene;
  final Design? design;
  final bool entrance;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = scene.plan;
    final view = _View.fit(size, plan.bounds, 1, Offset.zero);
    canvas
      ..translate(view.origin.dx, view.origin.dy)
      ..scale(view.scale, -view.scale);
    for (final f in scene.floors) {
      final type = plan.roomById(f.roomId)?.type ?? RoomType.corridor;
      canvas.drawRect(_PlanPainter._r(f.box.rect.inflate(0.3)), Paint()..color = _PlanPainter._floor(type));
    }
    final d = design;
    if (d != null) {
      // Rugs under everything else, and what hangs high not at all.
      for (final rugs in const [true, false]) {
        for (final i in d.items) {
          if (i.type.isRug != rugs || i.type.z >= 150) continue;
          final fill = Paint()..color = Color(i.effectiveColor).withValues(alpha: rugs ? 0.55 : 1);
          for (final r in i.footprint) {
            canvas.drawRect(_PlanPainter._r(r), fill);
          }
        }
      }
    }
    for (final s in scene.solids) {
      if (s.z == 0 && s.h > 150) {
        canvas.drawRect(_PlanPainter._r(s.rect), Paint()..color = AppColors.wall);
      }
    }
    final door = entrance ? entranceOf(plan) : null;
    if (door != null) {
      canvas.drawRect(_PlanPainter._r(door.rect.inflate(6)), Paint()..color = AppColors.accent);
    }
  }

  @override
  bool shouldRepaint(_PlanThumbPainter old) =>
      old.scene != scene || old.design != design || old.entrance != entrance;
}
