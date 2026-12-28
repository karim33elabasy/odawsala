import 'dart:math' as math;

/// Tolerance for "touching is not overlapping", in cm.
const double kEps = 0.05;

/// Axis-aligned rectangle in plan space: centimetres, x right, y up the page.
class RectCm {
  const RectCm(this.x0, this.y0, this.x1, this.y1);

  RectCm.centered(double cx, double cy, double w, double d)
    : this(cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2);

  final double x0, y0, x1, y1;

  double get w => x1 - x0;
  double get d => y1 - y0;
  double get cx => (x0 + x1) / 2;
  double get cy => (y0 + y1) / 2;
  double get area => w * d;

  bool overlaps(RectCm o) => x0 < o.x1 - kEps && o.x0 < x1 - kEps && y0 < o.y1 - kEps && o.y0 < y1 - kEps;

  bool contains(double x, double y) => x >= x0 && x <= x1 && y >= y0 && y <= y1;

  bool containsRect(RectCm o) => o.x0 >= x0 && o.x1 <= x1 && o.y0 >= y0 && o.y1 <= y1;

  /// Null when the two do not share any area.
  RectCm? intersect(RectCm o) {
    if (!overlaps(o)) return null;
    return RectCm(math.max(x0, o.x0), math.max(y0, o.y0), math.min(x1, o.x1), math.min(y1, o.y1));
  }

  RectCm inflate(double by) => RectCm(x0 - by, y0 - by, x1 + by, y1 + by);

  RectCm shift(double dx, double dy) => RectCm(x0 + dx, y0 + dy, x1 + dx, y1 + dy);

  RectCm union(RectCm o) =>
      RectCm(math.min(x0, o.x0), math.min(y0, o.y0), math.max(x1, o.x1), math.max(y1, o.y1));

  /// Rotates about the origin by [quarterTurns] x 90 degrees counter-clockwise.
  RectCm rotated(int quarterTurns) => switch (quarterTurns % 4) {
    1 => RectCm(-y1, x0, -y0, x1),
    2 => RectCm(-x1, -y1, -x0, -y0),
    3 => RectCm(y0, -x1, y1, -x0),
    _ => this,
  };

  @override
  String toString() => 'RectCm($x0, $y0, $x1, $y1)';
}

/// One side of a rectilinear room outline. [inward] is +1 or -1 and gives the
/// direction of the room along the axis perpendicular to the edge.
class Edge {
  const Edge({
    required this.vertical,
    required this.at,
    required this.from,
    required this.to,
    required this.inward,
  });

  /// True when the edge runs along y (constant x).
  final bool vertical;
  final double at, from, to;
  final int inward;
}

/// A room outline whose sides are all parallel to x or y.
class RectilinearPolygon {
  RectilinearPolygon(this.points) {
    if (points.length < 4) {
      throw const FormatException('A room needs at least 4 corners');
    }
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      if ((a.x - b.x).abs() > kEps && (a.y - b.y).abs() > kEps) {
        throw const FormatException('Only horizontal and vertical sides are supported');
      }
    }
  }

  final List<math.Point<double>> points;

  late final RectCm bounds = RectCm(
    points.map((p) => p.x).reduce(math.min),
    points.map((p) => p.y).reduce(math.min),
    points.map((p) => p.x).reduce(math.max),
    points.map((p) => p.y).reduce(math.max),
  );

  /// Non-overlapping rectangles that cover the outline exactly.
  late final List<RectCm> rects = _decompose();

  late final double area = rects.fold(0, (sum, r) => sum + r.area);

  bool containsPoint(double x, double y) {
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final a = points[i], b = points[j];
      if ((a.y > y) != (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x) {
        inside = !inside;
      }
    }
    return inside;
  }

  bool containsRect(RectCm r) {
    var covered = 0.0;
    final shrunk = r.inflate(-kEps);
    for (final part in rects) {
      final w = math.min(part.x1, shrunk.x1) - math.max(part.x0, shrunk.x0);
      final d = math.min(part.y1, shrunk.y1) - math.max(part.y0, shrunk.y0);
      if (w > 0 && d > 0) covered += w * d;
    }
    return (covered - shrunk.area).abs() < 0.01;
  }

  late final List<Edge> edges = [
    for (var i = 0; i < points.length; i++) ?_edge(points[i], points[(i + 1) % points.length]),
  ];

  Edge? _edge(math.Point<double> a, math.Point<double> b) {
    final vertical = (a.x - b.x).abs() <= kEps;
    final from = vertical ? math.min(a.y, b.y) : math.min(a.x, b.x);
    final to = vertical ? math.max(a.y, b.y) : math.max(a.x, b.x);
    if (to - from <= kEps) return null;
    final at = vertical ? a.x : a.y;
    final mid = (from + to) / 2;
    final inside = vertical ? containsPoint(at + 0.5, mid) : containsPoint(mid, at + 0.5);
    return Edge(vertical: vertical, at: at, from: from, to: to, inward: inside ? 1 : -1);
  }

  List<RectCm> _decompose() {
    final ys = points.map((p) => p.y).toSet().toList()..sort();
    final xs = points.map((p) => p.x).toSet().toList()..sort();
    final out = <RectCm>[];
    for (var j = 0; j + 1 < ys.length; j++) {
      double? start;
      for (var i = 0; i + 1 < xs.length; i++) {
        final inside = containsPoint((xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2);
        if (inside) start ??= xs[i];
        if (start != null && (!inside || i + 2 == xs.length)) {
          out.add(RectCm(start, ys[j], inside ? xs[i + 1] : xs[i], ys[j + 1]));
          start = null;
        }
      }
    }
    return out;
  }
}
