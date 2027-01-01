/// A design on its way out of the app or back in: as a file, or packed into a link.
///
/// No `dart:io` and no widgets, so the web build reads the same links.
///
/// ```dart
/// final doc = SharedDesign.of(controller.design, name: 'شقتي', unit: 3);
/// final link = linkFor(doc);                      // https://<base>/#/d/<payload>
/// final back = parseLink(link);                   // null for anything else
/// final design = back?.build(catalog);            // FormatException if it is damaged
/// final text = doc.encodeFile();                  // contents of شقتي.odasala
/// final same = SharedDesign.decodeFile(text);     // FormatException with an Arabic message
/// ```
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/catalog.dart';
import '../core/design.dart';

/// Where the web build of the app is served; the page a shared link opens.
const String shareBase = String.fromEnvironment(
  'SHARE_BASE',
  defaultValue: 'https://karim33elabasy.github.io/odawsala',
);

/// The scheme the installed app answers to: `odawsala://d/<payload>`.
const String appScheme = 'odawsala';

const String designFileExtension = 'odasala';
const String designFileSchema = 'oda-w-sala-file/1';

/// Longest payload read from a link, and the most it may unpack to.
const int maxPayloadChars = 24000;
const int maxDesignBytes = 400 * 1024;

/// Largest file read; a flat full of customised pieces is about 20 KB.
const int maxFileBytes = 1024 * 1024;

class SharedDesign {
  const SharedDesign({required this.name, this.unit, required this.design});

  factory SharedDesign.of(Design design, {required String name, int? unit}) =>
      SharedDesign(name: name, unit: unit, design: design.toJson());

  /// What the user called it.
  final String name;

  /// Number of the flat on its floor, which decides how the plan is turned.
  final int? unit;

  /// Exactly `Design.toJson()`. Not looked into here, so new fields pass through.
  final Map<String, dynamic> design;

  /// The plan it was drawn on, needed to open it.
  String? get planId => design['plan'] is String ? design['plan'] as String : null;

  /// The design itself. Pieces the catalogue no longer has are dropped.
  Design build(Catalog catalog) {
    try {
      return Design.fromJson(design, catalog);
    } on FormatException {
      rethrow;
    } on Object catch (e) {
      // A cast that failed deep inside: the data is not a design.
      throw FormatException('$_damaged ($e)');
    }
  }

  Map<String, dynamic> toFileJson() => {
    'schema': designFileSchema,
    'app': 'oda-w-sala',
    'name': name,
    'unit': unit,
    'design': design,
  };

  String encodeFile() => jsonEncode(toFileJson());

  /// `شقتي.odasala`, without the characters file systems refuse.
  String get fileName {
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ').trim();
    return '${safe.isEmpty ? 'design' : safe}.$designFileExtension';
  }

  static const _damaged = 'الملف ده مش تصميم من «أوضة وصالة» أو باظ وهو بيتبعت';

  /// Reads what [encodeFile] wrote. Throws a [FormatException] whose message
  /// can be shown to the user.
  static SharedDesign decodeFile(String text) {
    if (text.length > maxFileBytes) throw const FormatException('الملف أكبر من إنه يكون تصميم');
    final Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      throw const FormatException(_damaged);
    }
    if (j is! Map<String, dynamic>) throw const FormatException(_damaged);
    final schema = j['schema'];
    // A bare design, as the app keeps it, is welcome too.
    if (schema is String && schema.startsWith('oda-w-sala-design/')) return _checked('', null, j);
    if (schema is! String || !schema.startsWith('oda-w-sala-file/')) throw const FormatException(_damaged);
    if (schema != designFileSchema) {
      throw const FormatException('الملف ده معمول بنسخة أحدث من التطبيق. حدّث «أوضة وصالة» وجرّب تاني');
    }
    return _checked(j['name'], j['unit'], j['design']);
  }

  static SharedDesign decodeFileBytes(List<int> bytes) {
    if (bytes.length > maxFileBytes) throw const FormatException('الملف أكبر من إنه يكون تصميم');
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw const FormatException(_damaged);
    }
    return decodeFile(text);
  }

  static SharedDesign _checked(Object? name, Object? unit, Object? design) {
    if (design is! Map<String, dynamic> || design['plan'] is! String || design['items'] is! List) {
      throw const FormatException(_damaged);
    }
    final n = name is String ? name.trim() : '';
    return SharedDesign(
      name: n.length > 80 ? n.substring(0, 80) : n,
      unit: unit is num && unit == unit.roundToDouble() && unit >= 0 && unit < 100000 ? unit.toInt() : null,
      design: design,
    );
  }
}

// Links ----------------------------------------------------------------------

/// First character of a payload; says how the rest is packed.
const String _v1 = '1';

/// Text that designs are full of, so that even a short one packs well. Part of
/// format 1: changing a single character makes every link sent so far unreadable.
const String _dictionary1 =
    '"accents":{"gold":"#"wood":"#"darkWood":"#"metal":"#"white":"#"dark":"#"stone":"#'
    '"material":"leather""material":"velvet""material":"marble""material":"fabric""material":"grain"'
    '"custom":{"options":{"design":"modern""classic","z":,"h":,"d":"w":'
    '"kind":"carpet""kind":"concrete""kind":"cement""kind":"checker""kind":"terrazzo""kind":"herringbone"'
    '"kind":"marbleTile""kind":"smallTile""kind":"planks""kind":"tile","color":"#'
    '{"end":false,"positive":true}{"end":true,"positive":false}'
    '"shaft":"utility":"balcony":"bathroom":"kitchen":"corridor":"bedroom_front":"bedroom_middle":'
    '"bedroom_master":"reception":"#F2EDE3"'
    'wardrobe_bed_double_single_nightstand_dresser_chair_dining_table_coffee_tv_unit_fridge_stove_cabinet_rug_sofa_3'
    '{"n":"","u":1,"d":{"schema":"oda-w-sala-design/1","plan":"social_90_a","walls":{},"floors":{},"doors":{},'
    '"items":[{"id":"item1","type":"","x":,"y":,"turns":0},{"id":"item,"turns":1,"color":"#'
    '},{"id":"item","type":"","x":.5,"y":.5,"turns":';

final Uint8List _dictionaryBytes1 = utf8.encode(_dictionary1);

/// Whole numbers lose their ".0" and the rest keep 0.01 cm: far shorter, and
/// nothing a saw could follow is lost.
Object? _slim(Object? v) => switch (v) {
  final Map<String, dynamic> m => {for (final e in m.entries) e.key: _slim(e.value)},
  final List<dynamic> l => [for (final e in l) _slim(e)],
  final double d when d.isFinite => () {
    final r = (d * 100).roundToDouble() / 100;
    return r == r.truncateToDouble() && r.abs() < 1e15 ? r.toInt() : r;
  }(),
  _ => v,
};

/// The design as it travels inside a link.
String encodePayload(SharedDesign d) {
  final json = jsonEncode({'n': d.name, if (d.unit != null) 'u': d.unit, 'd': _slim(d.design)});
  final packed = ZLibEncoder(dictionary: _dictionaryBytes1).encodeBytes(utf8.encode(json), level: 9);
  return _v1 + base64Url.encode(packed).replaceAll('=', '');
}

/// Throws a [FormatException] for anything [encodePayload] did not write.
SharedDesign decodePayload(String payload) {
  const bad = FormatException('اللينك ناقص أو باظ وهو بيتبعت. اطلب من صاحبه يبعته تاني');
  if (payload.length < 2 || payload.length > maxPayloadChars) throw bad;
  if (payload[0] != _v1) {
    // A later format: digits and letters are kept for those.
    if (RegExp(r'^[0-9A-Za-z]$').hasMatch(payload[0])) {
      throw const FormatException('اللينك ده معمول بنسخة أحدث من التطبيق. حدّث «أوضة وصالة» وجرّب تاني');
    }
    throw bad;
  }
  final body = payload.substring(1);
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(body) || body.length % 4 == 1) throw bad;
  try {
    final packed = base64Url.decode(body.padRight((body.length + 3) ~/ 4 * 4, '='));
    final bytes = ZLibDecoder(dictionary: _dictionaryBytes1)
        .decodeBytes(packed, verify: true, throwOnError: true, maxOutputSize: maxDesignBytes);
    final j = jsonDecode(utf8.decode(bytes));
    if (j is! Map<String, dynamic>) throw bad;
    return SharedDesign._checked(j['n'], j['u'], j['d']);
  } on FormatException catch (e) {
    throw e.message.contains('«') ? e : bad;
  } on Object {
    // The unpacker's own errors, whatever it calls them on this platform.
    throw bad;
  }
}

/// The link to send. It opens the web build, which offers the app.
/// With [inApp] it is the `odawsala://` form that only the installed app opens.
Uri linkFor(SharedDesign d, {bool inApp = false}) {
  final payload = encodePayload(d);
  return inApp ? Uri.parse('$appScheme://d/$payload') : Uri.parse('$shareBase/#/d/$payload');
}

/// The payload of a link to a design, whichever of the two forms it has.
String? payloadOf(Uri link) {
  String? after(String path) {
    final m = RegExp(r'^/?d/([^/?#&]+)/?$').firstMatch(path);
    return m?.group(1);
  }

  if (link.scheme == appScheme) {
    // odawsala://d/<payload>, and odawsala:///d/<payload> or odawsala:d/<payload> from sloppy senders.
    return link.host == 'd' ? after('d${link.path}') : after(link.path);
  }
  if (link.scheme != 'https' && link.scheme != 'http') return null;
  // Any host: the page may move, and the payload carries nothing secret or trusted.
  return link.fragment.isEmpty ? null : after(link.fragment);
}

/// The design a link carries, or null when the link is not one of ours or
/// cannot be read. [linkProblem] tells the two apart.
SharedDesign? parseLink(Uri link) {
  final payload = payloadOf(link);
  if (payload == null) return null;
  try {
    return decodePayload(payload);
  } on FormatException {
    return null;
  }
}

/// Why [parseLink] gave nothing for a link that is meant for this app, in
/// words for the user; null when the link is fine or simply not ours.
String? linkProblem(Uri link) {
  final payload = payloadOf(link);
  if (payload == null) return null;
  try {
    decodePayload(payload);
    return null;
  } on FormatException catch (e) {
    return e.message;
  }
}
