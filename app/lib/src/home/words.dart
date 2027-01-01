/// Small pieces of Egyptian Arabic the home screens share.
library;

const _digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// [n] in the digits Egyptians read, e.g. `٩٠`.
String arNum(int n) => n.toString().split('').map((c) => _digits[int.tryParse(c) ?? 0]).join();

/// Western or Arabic digits typed by the user; null for anything else.
int? parseNum(String text) {
  final t = text.trim();
  if (t.isEmpty || t.length > 4) return null;
  var n = 0;
  for (final c in t.split('')) {
    final at = _digits.indexOf(c);
    final d = at >= 0 ? at : int.tryParse(c);
    if (d == null) return null;
    n = n * 10 + d;
  }
  return n;
}

const _floors = ['الأرضي', 'الأول', 'التاني', 'التالت', 'الرابع', 'الخامس', 'السادس', 'السابع'];

/// [floor] counted from 0, the ground floor.
String floorNameAr(int floor) =>
    floor < _floors.length ? 'الدور ${_floors[floor]}' : 'الدور رقم ${arNum(floor)}';

/// How long ago [then] was, as people say it.
String agoAr(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.inMinutes < 2) return 'دلوقتي';
  if (d.inMinutes < 60) return 'من ${arNum(d.inMinutes)} دقيقة';
  final sameDay = now.day == then.day && d.inHours < 24;
  if (sameDay) return d.inHours == 1 ? 'من ساعة' : 'من ${arNum(d.inHours)} ساعة';
  DateTime day(DateTime t) => DateTime(t.year, t.month, t.day);
  final days = day(now).difference(day(then)).inDays;
  if (days <= 1) return 'امبارح';
  if (days < 30) return 'من ${arNum(days)} يوم';
  return '${arNum(then.day)}/${arNum(then.month)}/${arNum(then.year)}';
}

/// [base] itself, or with the first number after it that makes it unlike all of [taken].
String uniqueName(String base, Iterable<String> taken) {
  final used = taken.toSet();
  if (!used.contains(base)) return base;
  for (var n = 2; ; n++) {
    final name = '$base ${arNum(n)}';
    if (!used.contains(name)) return name;
  }
}
