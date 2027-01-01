import 'geometry.dart';
import 'plan.dart';

/// Which way a hinged door opens.
class DoorSwing {
  const DoorSwing({required this.hingeAtEnd, required this.positiveSide});

  factory DoorSwing.fromJson(Map<String, dynamic> j) =>
      DoorSwing(hingeAtEnd: j['end'] as bool, positiveSide: j['positive'] as bool);

  /// A guess, because the source drawings do not say: the door opens into the
  /// room rather than the corridor or the stairs, against the nearer side wall.
  /// The user can change it. Where the plan gives no reason to prefer one way,
  /// a mirrored flat gets the mirror image of what the plan file's flat gets.
  factory DoorSwing.assumed(ApartmentPlan plan, Opening o) {
    final alongY = plan.runsAlongY(o);
    final r = o.rect;
    Room? beyond(double by) {
      final at = by > 0 ? (alongY ? r.x1 : r.y1) + by : (alongY ? r.x0 : r.y0) + by;
      return alongY ? plan.roomAt(at, r.cy) : plan.roomAt(r.cx, at);
    }

    int liking(Room? room) => room == null ? 0 : (room.type == RoomType.corridor ? 1 : 2);
    final positive = beyond(10), negative = beyond(-10);
    final across = alongY ? plan.flip.x : plan.flip.y, along = alongY ? plan.flip.y : plan.flip.x;
    final positiveSide = liking(positive) == liking(negative) ? !across : liking(positive) > liking(negative);
    final room = positiveSide ? positive : negative;
    if (room == null) return DoorSwing(hingeAtEnd: along, positiveSide: positiveSide);
    final b = room.outline.bounds;
    final before = alongY ? r.y0 - b.y0 : r.x0 - b.x0, after = alongY ? b.y1 - r.y1 : b.x1 - r.x1;
    return DoorSwing(hingeAtEnd: after == before ? along : after < before, positiveSide: positiveSide);
  }

  /// Hinged at the end with the higher coordinate along the wall.
  final bool hingeAtEnd;

  /// Opens towards higher coordinates across the wall.
  final bool positiveSide;

  /// The same door in a flat mirrored by [by]; [alongY] says how its wall runs.
  DoorSwing flipped(PlanFlip by, bool alongY) => DoorSwing(
    hingeAtEnd: hingeAtEnd != (alongY ? by.y : by.x),
    positiveSide: positiveSide != (alongY ? by.x : by.y),
  );

  @override
  bool operator ==(Object other) =>
      other is DoorSwing && other.hingeAtEnd == hingeAtEnd && other.positiveSide == positiveSide;

  @override
  int get hashCode => Object.hash(hingeAtEnd, positiveSide);

  DoorSwing copyWith({bool? hingeAtEnd, bool? positiveSide}) =>
      DoorSwing(hingeAtEnd: hingeAtEnd ?? this.hingeAtEnd, positiveSide: positiveSide ?? this.positiveSide);

  Map<String, dynamic> toJson() => {'end': hingeAtEnd, 'positive': positiveSide};

  /// Hinge and the leaf's free end when open and when closed, in plan space.
  ({double x, double y, double openX, double openY, double closedX, double closedY}) leaf(
    RectCm r,
    bool alongY,
  ) {
    final length = alongY ? r.d : r.w;
    final sign = positiveSide ? 1 : -1;
    if (alongY) {
      final x = positiveSide ? r.x1 : r.x0;
      final y = hingeAtEnd ? r.y1 : r.y0;
      return (x: x, y: y, openX: x + sign * length, openY: y, closedX: x, closedY: hingeAtEnd ? r.y0 : r.y1);
    }
    final x = hingeAtEnd ? r.x1 : r.x0;
    final y = positiveSide ? r.y1 : r.y0;
    return (x: x, y: y, openX: x, openY: y + sign * length, closedX: hingeAtEnd ? r.x0 : r.x1, closedY: y);
  }
}
