import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import '../core/shapes.dart';
import 'thumb_renderer.dart';

/// Draws a furniture piece from above, from the same parts Unity renders.
/// Expects a canvas in plan units, centred on the piece, with +y pointing up.
void paintFurniture(Canvas canvas, PlacedItem item) {
  final parts = [...item.type.parts]..sort((a, b) => (a.z + a.h).compareTo(b.z + b.h));
  final outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = item.type.isRug ? 0.4 : 1.2
    ..color = const Color(0x59000000);
  for (final p in parts) {
    final base = Color(item.colorOf(p));
    // Higher surfaces catch more light, which keeps same-coloured parts legible.
    final lift = ((p.z + p.h) / item.type.h).clamp(0.0, 1.0);
    final shade = Color.lerp(const Color(0xFF000000), base, 0.78 + 0.22 * lift)!;
    final rect = Rect.fromLTRB(p.rect.x0, p.rect.y0, p.rect.x1, p.rect.y1);
    final fill = Paint()..color = p.finish.clear ? shade.withValues(alpha: 0.7) : shade;
    if (p.kind == PartKind.box || p.kind == PartKind.cushion) {
      final round = p.kind == PartKind.box ? p.bevel : rect.shortestSide * 0.3;
      final r = RRect.fromRectAndRadius(rect, Radius.circular(round));
      canvas
        ..drawRRect(r, fill)
        ..drawRRect(r, outline);
    } else {
      canvas
        ..drawOval(rect, fill)
        ..drawOval(rect, outline);
    }
  }
}

/// A small picture of a piece seen from its front right corner.
class FurnitureThumb extends StatefulWidget {
  FurnitureThumb(FurnitureType type, {super.key}) : item = PlacedItem(id: '', type: type, x: 0, y: 0);
  const FurnitureThumb.of(this.item, {super.key});

  final PlacedItem item;

  @override
  State<FurnitureThumb> createState() => _FurnitureThumbState();
}

class _FurnitureThumbState extends State<FurnitureThumb> {
  /// Finished pictures, the least recently used first.
  static final Map<String, Future<ui.Image>> _made = {};
  static const int _keep = 160;

  String _key = '';
  ui.Image? _image;

  static String _keyOf(PlacedItem i) =>
      '${i.type.id}/${i.type.toJson()}/${i.color}/${i.material?.name}/${i.accents}';

  static Future<ui.Image> _make(PlacedItem item) {
    final done = Completer<ui.Image>();
    // Between frames, so scrolling a list full of new pieces stays smooth.
    SchedulerBinding.instance.scheduleTask(() {
      final p = renderThumb(item);
      ui.decodeImageFromPixels(p.rgba, p.width, p.height, ui.PixelFormat.rgba8888, done.complete);
    }, Priority.animation);
    return done.future;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(FurnitureThumb old) {
    super.didUpdateWidget(old);
    _load();
  }

  Future<void> _load() async {
    final key = _keyOf(widget.item);
    if (key == _key) return;
    _key = key;
    final picture = _made[key] = _made.remove(key) ?? _make(widget.item);
    if (_made.length > _keep) _made.remove(_made.keys.first);
    final image = await picture;
    if (mounted && key == _key) setState(() => _image = image);
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: RawImage(image: _image, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
  );
}
