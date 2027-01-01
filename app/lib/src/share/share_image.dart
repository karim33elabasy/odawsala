import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../core/design.dart';
import '../core/geometry.dart';
import '../core/placement.dart';
import '../core/plan.dart';
import '../core/scene_builder.dart';
import '../editor/floor_painter.dart';
import '../editor/furniture_painter.dart';
import '../theme.dart';

const String appNameAr = 'أوضة وصالة';
const String appTaglineAr = 'افرش شقتك قبل ما تشتري';

/// The words under the name on a shared picture, e.g. `90 م² · شقة رقم 3 · 14 قطعة`.
String designCaption(Design design, {int? areaM2, int? unit}) => [
  if (areaM2 != null) '$areaM2 م²',
  if (unit != null) 'شقة رقم $unit',
  if (design.items.isNotEmpty) '${design.items.length} قطعة',
].join(' · ');

/// The furnished plan as a PNG, with its name above and the app's name below,
/// so a picture passed around on WhatsApp says where it was made.
///
/// [width] is in pixels; the height follows the shape of the flat.
Future<Uint8List> renderDesignPng({
  required ApartmentPlan plan,
  required Design design,
  required String name,
  int? areaM2,
  int? unit,
  int width = 1080,
}) async {
  final (picture, size) = paintDesignCard(
    plan: plan,
    design: design,
    name: name,
    areaM2: areaM2,
    unit: unit,
    width: width.toDouble(),
  );
  final image = await picture.toImage(size.width.round(), size.height.round());
  picture.dispose();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('The picture could not be encoded');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    image.dispose();
  }
}

/// Draws the card [renderDesignPng] encodes. Sizes below are for a width of
/// 1080 and scale with it.
(ui.Picture, ui.Size) paintDesignCard({
  required ApartmentPlan plan,
  required Design design,
  required String name,
  int? areaM2,
  int? unit,
  double width = 1080,
}) {
  final k = width / 1080;
  final pad = 44 * k, inner = 28 * k;
  final caption = designCaption(design, areaM2: areaM2, unit: unit);

  TextPainter text(String s, double size, ui.Color color, FontWeight weight, double maxWidth) => TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: size * k,
        height: 1.3,
        fontWeight: weight,
        color: color,
      ),
    ),
    textDirection: ui.TextDirection.rtl,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);

  final title = text(name.isEmpty ? appNameAr : name, 46, AppColors.ink, FontWeight.w800, width - 2 * pad);
  final sub = caption.isEmpty ? null : text(caption, 28, AppColors.muted, FontWeight.w600, width - 2 * pad);
  final header = pad + title.height + (sub?.height ?? 0) + 22 * k;

  // The flat fills the width unless that makes the picture taller than a phone screen shows well.
  final b = plan.bounds;
  final scale = math.min((width - 2 * pad - 2 * inner) / b.w, 1560 * k / b.d);
  final card = ui.Rect.fromLTWH(pad, header, width - 2 * pad, b.d * scale + 2 * inner);
  final footer = 124 * k;
  final size = ui.Size(width, card.bottom + pad + footer);

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, ui.Offset.zero & size);
  canvas.drawRect(ui.Offset.zero & size, ui.Paint()..color = AppColors.background);
  title.paint(canvas, ui.Offset(width - pad - title.width, pad));
  sub?.paint(canvas, ui.Offset(width - pad - sub.width, pad + title.height));
  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(card, ui.Radius.circular(28 * k)),
    ui.Paint()..color = AppColors.card,
  );

  final origin = ui.Offset(card.center.dx - b.cx * scale, card.center.dy + b.cy * scale);
  _paintPlan(canvas, plan, design, origin, scale, k);

  final band = ui.Rect.fromLTWH(0, size.height - footer, width, footer);
  canvas.drawRect(band, ui.Paint()..color = AppColors.primary);
  final mark = text(appNameAr, 42, const ui.Color(0xFFFFFFFF), FontWeight.w800, width / 2);
  final tag = text(appTaglineAr, 27, const ui.Color(0xD9FFFFFF), FontWeight.w600, width / 2 - pad);
  mark.paint(canvas, ui.Offset(width - pad - mark.width, band.center.dy - mark.height / 2));
  tag.paint(canvas, ui.Offset(pad, band.center.dy - tag.height / 2));
  for (final t in [title, ?sub, mark, tag]) {
    t.dispose();
  }
  return (recorder.endRecording(), size);
}

ui.Rect _r(RectCm r) => ui.Rect.fromLTRB(r.x0, r.y0, r.x1, r.y1);

/// The plan as the editor draws it, without anything that belongs to editing.
void _paintPlan(
  ui.Canvas canvas,
  ApartmentPlan plan,
  Design design,
  ui.Offset origin,
  double scale,
  double k,
) {
  final scene = ApartmentScene.build(plan);
  canvas
    ..save()
    ..translate(origin.dx, origin.dy)
    ..scale(scale, -scale);

  for (final f in scene.floors) {
    final room = plan.roomById(f.roomId);
    final area = _r(f.box.rect.inflate(0.3));
    room == null
        ? canvas.drawRect(area, ui.Paint()..color = const ui.Color(0xFFF3ECDF))
        : paintFloor(canvas, area, design.floorOf(room));
  }
  for (final p in scene.paints) {
    if (p.box.z > 0 || p.box.h < 150) continue;
    final r = p.box.rect;
    final thick = r.w < r.d ? RectCm(r.x0 - 7, r.y0, r.x1 + 7, r.y1) : RectCm(r.x0, r.y0 - 7, r.x1, r.y1 + 7);
    canvas.drawRect(_r(thick), ui.Paint()..color = ui.Color(design.wallColor(p.roomId)));
  }
  for (final w in plan.walls) {
    canvas.drawRect(
      _r(w.rect),
      ui.Paint()..color = w.height < plan.ceiling ? AppColors.muted : AppColors.wall,
    );
  }
  for (final c in plan.columns) {
    canvas.drawRect(_r(c.rect), ui.Paint()..color = AppColors.column);
  }
  final line = ui.Paint()
    ..color = AppColors.primary
    ..strokeWidth = 1.5;
  for (final o in scene.openings) {
    final r = o.box.rect;
    canvas.drawRect(
      _r(r),
      ui.Paint()..color = o.opening.walkThrough ? const ui.Color(0xFFF7F3EA) : const ui.Color(0xFF8EC3DA),
    );
    if (o.opening.sliding) {
      for (final s in const [-1, 1]) {
        final mid = o.alongY ? r.cy : r.cx, half = (o.alongY ? r.d : r.w) / 2;
        final a = s < 0 ? mid - half : mid - 6, z = s < 0 ? mid + 6 : mid + half;
        o.alongY
            ? canvas.drawLine(ui.Offset(r.cx + s * r.w / 5, a), ui.Offset(r.cx + s * r.w / 5, z), line)
            : canvas.drawLine(ui.Offset(a, r.cy + s * r.d / 5), ui.Offset(z, r.cy + s * r.d / 5), line);
      }
    } else if (o.opening.kind == OpeningKind.door) {
      // Standing open, as on a drawing.
      final l = design.swingOf(plan, o.opening).leaf(r, o.alongY);
      final hinge = ui.Offset(l.x, l.y), open = ui.Offset(l.openX, l.openY);
      final closed = ui.Offset(l.closedX, l.closedY);
      final a = open - hinge, z = closed - hinge;
      canvas
        ..drawPath(
          ui.Path()
            ..moveTo(open.dx, open.dy)
            ..arcToPoint(
              closed,
              radius: ui.Radius.circular(a.distance),
              clockwise: a.dx * z.dy - a.dy * z.dx > 0,
            ),
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..color = const ui.Color(0x667A5233)
            ..strokeWidth = 1,
        )
        ..drawLine(
          hinge,
          open,
          ui.Paint()
            ..color = const ui.Color(0xFF7A5233)
            ..strokeWidth = 4,
        );
    } else if (o.opening.kind != OpeningKind.passage) {
      o.alongY
          ? canvas.drawLine(ui.Offset(r.cx, r.y0), ui.Offset(r.cx, r.y1), line)
          : canvas.drawLine(ui.Offset(r.x0, r.cy), ui.Offset(r.x1, r.cy), line);
    }
  }

  final items = [...design.items]..sort((a, b) => a.type.top.compareTo(b.type.top));
  for (final i in items) {
    final hung = i.type.z >= 140;
    canvas
      ..save()
      ..translate(i.x, i.y)
      ..rotate(i.quarterTurns * math.pi / 2);
    if (hung) canvas.saveLayer(null, ui.Paint()..color = const ui.Color(0x99000000));
    paintFurniture(canvas, i);
    if (hung) canvas.restore();
    canvas.restore();
  }
  canvas.restore();

  // Names only where nothing stands, as in the editor.
  final rules = PlacementRules(plan);
  final used = {
    for (final i in items)
      if (!i.type.isRug) ?rules.roomOf(i)?.id,
  };
  for (final room in plan.rooms) {
    if (!room.furnishable || used.contains(room.id)) continue;
    final r = room.outline.rects.reduce((a, b) => a.area >= b.area ? a : b);
    final upright = r.w < r.d * 0.5;
    final label = TextPainter(
      text: TextSpan(
        text: room.nameAr,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 26 * k,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
      ),
      textAlign: ui.TextAlign.center,
      textDirection: ui.TextDirection.rtl,
    )..layout(maxWidth: math.max(20, (upright ? r.d : r.w) * scale - 6));
    canvas
      ..save()
      ..translate(origin.dx + r.cx * scale, origin.dy - r.cy * scale)
      ..rotate(upright ? -math.pi / 2 : 0);
    label.paint(canvas, ui.Offset(-label.width / 2, -label.height / 2));
    canvas.restore();
    label.dispose();
  }
}
