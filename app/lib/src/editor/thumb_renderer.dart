import 'dart:math' as math;
import 'dart:typed_data';

import '../core/design.dart';
import '../core/shapes.dart';

/// A finished picture: straight RGBA rows from the top.
class ThumbPixels {
  const ThumbPixels(this.width, this.height, this.rgba);
  final int width, height;
  final Uint8List rgba;
}

const double _yaw = 32 * math.pi / 180, _pitch = 27 * math.pi / 180;
final double _cosYaw = math.cos(_yaw), _sinYaw = math.sin(_yaw);
final double _cosPitch = math.cos(_pitch), _sinPitch = math.sin(_pitch);

// The direction of view: from the front right corner, looking slightly down.
final double _dx = -_sinYaw * _cosPitch, _dy = _cosYaw * _cosPitch, _dz = -_sinPitch;

/// Renders a piece as seen from its front right corner. Each pixel keeps the
/// nearest surface, so parts sunk into each other come out right.
ThumbPixels renderThumb(PlacedItem item, {int longSide = 260}) {
  final parts = item.type.parts;
  double right(double x, double y) => x * _cosYaw + y * _sinYaw;
  double up(double x, double y, double z) => z * _cosPitch + (y * _cosYaw - x * _sinYaw) * _sinPitch;

  var left = double.infinity, bottom = double.infinity, r = -double.infinity, top = -double.infinity;
  final spans = <(double, double, double, double)>[];
  for (final p in parts) {
    final q = p.rect;
    final s = (right(q.x0, q.y0), up(q.x1, q.y0, p.z), right(q.x1, q.y1), up(q.x0, q.y1, p.z + p.h));
    spans.add(s);
    left = math.min(left, s.$1);
    bottom = math.min(bottom, s.$2);
    r = math.max(r, s.$3);
    top = math.max(top, s.$4);
  }
  final scale = (longSide - 4) / math.max(r - left, top - bottom);
  final w = ((r - left) * scale).ceil() + 4, h = ((top - bottom) * scale).ceil() + 4;

  final depth = Float64List(w * h)..fillRange(0, w * h, double.infinity);
  final owner = Int32List(w * h)..fillRange(0, w * h, -1);
  final color = Float32List(w * h * 4);
  final hit = _Hit();

  void draw(int index, {required bool clear}) {
    final p = parts[index];
    final finish = item.finishOf(p);
    if (finish.clear != clear) return;
    final argb = item.colorOf(p);
    final cr = (argb >> 16 & 255) / 255, cg = (argb >> 8 & 255) / 255, cb = (argb & 255) / 255;
    final shiny = switch (finish) {
      Finish.metal || Finish.gold || Finish.steel || Finish.mirror || Finish.screen => 0.35,
      Finish.leather || Finish.marble || Finish.glass => 0.2,
      _ => 0.0,
    };
    final (s0, s1, s2, s3) = spans[index];
    final x0 = math.max(0, ((s0 - left) * scale).floor() + 1);
    final x1 = math.min(w - 1, ((s2 - left) * scale).ceil() + 2);
    final y0 = math.max(0, ((top - s3) * scale).floor() + 1);
    final y1 = math.min(h - 1, ((top - s1) * scale).ceil() + 2);
    for (var py = y0; py <= y1; py++) {
      final v = top - (py - 1.5) / scale;
      for (var px = x0; px <= x1; px++) {
        final u = left + (px - 1.5) / scale;
        // The point of this pixel on the plane through the origin.
        final ox = u * _cosYaw - v * _sinYaw * _sinPitch;
        final oy = u * _sinYaw + v * _cosYaw * _sinPitch;
        if (!hit.trace(p, ox, oy, v * _cosPitch)) continue;
        final at = py * w + px;
        if (hit.t >= depth[at] - 1e-6) continue;
        final facing = -(hit.nx * _dx + hit.ny * _dy + hit.nz * _dz);
        final light = 0.5 + 0.42 * math.max(0, hit.nz * 0.8 - hit.ny * 0.5 + hit.nx * 0.1) + 0.1 * facing;
        final gleam = shiny * math.pow(math.max(0, hit.nz * 0.55 - hit.ny * 0.8), 6);
        final a = clear ? 0.38 : 1.0, i = at * 4;
        void put(int k, double c) => color[i + k] = color[i + k] * (1 - a) + (c * light + gleam) * a;
        put(0, cr);
        put(1, cg);
        put(2, cb);
        color[i + 3] = color[i + 3] * (1 - a) + a;
        if (!clear) {
          depth[at] = hit.t;
          owner[at] = index;
        }
      }
    }
  }

  for (var i = 0; i < parts.length; i++) {
    draw(i, clear: false);
  }
  for (var i = 0; i < parts.length; i++) {
    draw(i, clear: true);
  }

  final rgba = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final at = y * w + x, i = at * 4;
      final alpha = color[i + 3];
      if (alpha == 0) continue;
      // A thin line where one part ends and another begins.
      final other = x + 1 < w && y + 1 < h && (owner[at] != owner[at + 1] || owner[at] != owner[at + w]);
      final edge = other ? 0.8 : 1.0;
      for (var k = 0; k < 3; k++) {
        // Stored premultiplied, which is what the decoder expects.
        rgba[i + k] = (math.min(color[i + k] * edge, alpha) * 255).round().clamp(0, 255);
      }
      rgba[i + 3] = (alpha * 255).round();
    }
  }
  return ThumbPixels(w, h, rgba);
}

/// Where a line of sight meets a part, and which way the surface faces there.
class _Hit {
  double t = 0, nx = 0, ny = 0, nz = 0;

  bool trace(ShapePart p, double ox, double oy, double oz) => switch (p.kind) {
    PartKind.box || PartKind.cushion => _box(p, ox, oy, oz),
    PartKind.ellipsoid => _ellipsoid(p, ox, oy, oz),
    PartKind.cylinder => _cone(p, ox, oy, oz, 1, 1),
    PartKind.shade => _cone(p, ox, oy, oz, 1, 0.65),
    PartKind.leg => _cone(p, ox, oy, oz, 0.6, 1),
  };

  bool _box(ShapePart p, double ox, double oy, double oz) {
    final hx = p.w / 2, hy = p.d / 2, hz = p.h / 2;
    final x = ox - p.cx, y = oy - p.cy, z = oz - p.z - hz;
    // Only the right, front and top faces can be seen.
    final tx = (hx - x) / _dx, ty = (-hy - y) / _dy, tz = (hz - z) / _dz;
    final enter = math.max(tx, math.max(ty, tz));
    final leave = math.min((-hx - x) / _dx, math.min((hy - y) / _dy, (-hz - z) / _dz));
    if (enter >= leave) return false;
    t = enter;
    final round = math.min(
      p.kind == PartKind.cushion ? 14.0 : p.bevel,
      math.min(hx, math.min(hy, hz)) * 0.95,
    );
    if (round < 0.3) {
      nx = enter == tx ? 1 : 0;
      ny = enter == ty && nx == 0 ? -1 : 0;
      nz = nx == 0 && ny == 0 ? 1 : 0;
      return true;
    }
    // Rounded edges: the surface turns towards the neighbouring face near them.
    double lean(double at, double half) {
      final over = (at.abs() - (half - round)) / round;
      return over <= 0 ? 0 : (at < 0 ? -over : over);
    }

    nx = enter == tx ? 1 : lean(x + enter * _dx, hx);
    ny = enter == ty ? -1 : lean(y + enter * _dy, hy);
    nz = enter == tz ? 1 : lean(z + enter * _dz, hz);
    final corner = nx * nx + ny * ny + nz * nz;
    // Take the very corners off soft pieces, so cushions are not bricks.
    if (p.kind == PartKind.cushion && corner > 2.55) return false;
    _unit();
    return true;
  }

  bool _ellipsoid(ShapePart p, double ox, double oy, double oz) {
    final a = p.w / 2, b = p.d / 2, c = p.h / 2;
    final x = (ox - p.cx) / a, y = (oy - p.cy) / b, z = (oz - p.z - c) / c;
    final ux = _dx / a, uy = _dy / b, uz = _dz / c;
    final qa = ux * ux + uy * uy + uz * uz, qb = x * ux + y * uy + z * uz;
    final under = qb * qb - qa * (x * x + y * y + z * z - 1);
    if (under < 0) return false;
    t = (-qb - math.sqrt(under)) / qa;
    nx = (x + t * ux) / a;
    ny = (y + t * uy) / b;
    nz = (z + t * uz) / c;
    _unit();
    return true;
  }

  /// An elliptical cone frustum; [low] and [high] scale its two ends.
  bool _cone(ShapePart p, double ox, double oy, double oz, double low, double high) {
    final a = p.w / 2, b = p.d / 2;
    final x = (ox - p.cx) / a, y = (oy - p.cy) / b, z = oz - p.z;
    final ux = _dx / a, uy = _dy / b;
    final atTop = (p.h - z) / _dz;
    final cx = x + atTop * ux, cy = y + atTop * uy;
    if (cx * cx + cy * cy <= high * high) {
      t = atTop;
      nx = ny = 0;
      nz = 1;
      return true;
    }
    final slope = (high - low) / p.h;
    final k = low + slope * z, dk = slope * _dz;
    final qa = ux * ux + uy * uy - dk * dk, qb = x * ux + y * uy - k * dk, qc = x * x + y * y - k * k;
    final under = qb * qb - qa * qc;
    if (under < 0 || qa <= 0) return false;
    t = (-qb - math.sqrt(under)) / qa;
    final height = z + t * _dz;
    if (height < 0 || height > p.h) return false;
    nx = (x + t * ux) / a;
    ny = (y + t * uy) / b;
    nz = -slope * (low + slope * height);
    _unit();
    return true;
  }

  void _unit() {
    final length = math.sqrt(nx * nx + ny * ny + nz * nz);
    nx /= length;
    ny /= length;
    nz /= length;
  }
}
