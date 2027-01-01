import '../core/design.dart';
import '../core/placement.dart';
import '../core/plan.dart';

String _cm(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// «قايمة العفش»: what to buy, room by room, as plain text for WhatsApp or a
/// note. Pieces of the same kind and size are counted together.
String shoppingList(Design design, ApartmentPlan plan, {String name = ''}) {
  final rules = PlacementRules(plan);
  // Room -> (piece, size) -> how many. Maps keep the order things were added in.
  final rooms = <String, Map<(String, String), int>>{
    for (final r in plan.rooms)
      if (r.furnishable) r.nameAr: {},
  };
  for (final i in design.items) {
    final t = i.type;
    final look = t.design == t.base.design ? '' : ' (${t.design.nameAr})';
    final size = [_cm(t.w), _cm(t.d), if (!t.isRug) _cm(t.h)].join(' × ');
    rooms
        .putIfAbsent(rules.roomOf(i)?.nameAr ?? 'حاجات تانية', () => {})
        .update(('${t.nameAr}$look', size), (n) => n + 1, ifAbsent: () => 1);
  }

  final out = StringBuffer('قايمة العفش');
  if (name.isNotEmpty) out.write(' — $name');
  out.writeln();
  if (design.items.isEmpty) {
    out.writeln('لسه مفيش عفش في التصميم.');
  } else {
    out.writeln('المجموع: ${design.items.length} قطعة');
    for (final MapEntry(key: room, value: pieces) in rooms.entries) {
      if (pieces.isEmpty) continue;
      out
        ..writeln()
        ..writeln('$room:');
      for (final MapEntry(key: (piece, size), value: count) in pieces.entries) {
        out.writeln('• $piece${count > 1 ? ' ×$count' : ''} — $size سم');
      }
    }
    out
      ..writeln()
      ..writeln('المقاسات بالسنتي: طول × عمق × ارتفاع. قيس على الطبيعة قبل ما تشتري.');
  }
  out.write('معمولة بتطبيق «أوضة وصالة»');
  return out.toString();
}
