import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/design.dart';
import '../core/plan.dart';
import 'share_doc.dart';
import 'share_image.dart';
import 'shopping_list.dart';

/// What the share sheet needs to know about the design on screen.
class ShareSubject {
  const ShareSubject({required this.plan, required this.design, required this.name, this.unit, this.areaM2});

  final ApartmentPlan plan;
  final Design design;
  final String name;
  final int? unit, areaM2;

  SharedDesign get doc => SharedDesign.of(design, name: name, unit: unit);
}

/// The ways a design leaves the app. Each returns a line to show the user
/// afterwards, or null when there is nothing to say (the system sheet took
/// over, or the user backed out). They throw only when the platform does.
///
/// The three functions are the doors to the platform, replaceable in tests.
class ShareActions {
  const ShareActions({this.send = _send, this.save = _save, this.copy = _copy});

  /// Opens the system share sheet.
  final Future<void> Function(ShareParams params) send;

  /// Asks where to keep a file and writes it; false when the user backed out.
  final Future<bool> Function(String fileName, Uint8List bytes) save;

  /// Puts text on the clipboard.
  final Future<void> Function(String text) copy;

  static Future<void> _send(ShareParams params) => SharePlus.instance.share(params);

  static Future<bool> _save(String fileName, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: fileName, bytes: bytes) != null;

  static Future<void> _copy(String text) => Clipboard.setData(ClipboardData(text: text));

  /// WhatsApp cuts a picture's caption at 1024 characters, link and all.
  static const int _captionLimit = 900;

  static String linkText(SharedDesign d) =>
      'شوف فرشت شقتي إزاي على «$appNameAr» 🏠\nافتح اللينك وعدّل فيها براحتك:\n${linkFor(d)}';

  /// «ابعت لينك». [origin] is where the button is, for the iPad's popover.
  Future<String?> link(ShareSubject s, {Rect? origin}) => _text(linkText(s.doc), origin, 'اللينك اتنسخ');

  /// «ابعت صورة»: the furnished plan, and the link with it when it is short enough.
  Future<String?> image(ShareSubject s, {Rect? origin}) async {
    final png = await renderDesignPng(
      plan: s.plan,
      design: s.design,
      name: s.name,
      areaM2: s.areaM2,
      unit: s.unit,
    );
    final text = linkText(s.doc);
    await send(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: 'oda-w-sala.png')],
        fileNameOverrides: const ['oda-w-sala.png'],
        text: text.length <= _captionLimit ? text : 'اتعملت على «$appNameAr»: $appTaglineAr',
        sharePositionOrigin: origin,
      ),
    );
    return null;
  }

  /// «احفظ ملف»: `<name>.odasala`, which [pickDesignFile] reads back.
  Future<String?> file(ShareSubject s) async {
    final doc = s.doc;
    final saved = await save(doc.fileName, utf8.encode(doc.encodeFile()));
    return saved ? 'الملف اتحفظ' : null;
  }

  String listText(ShareSubject s) => shoppingList(s.design, s.plan, name: s.name);

  /// Sends «قايمة العفش» as text.
  Future<String?> list(ShareSubject s, {Rect? origin}) => _text(listText(s), origin, 'القايمة اتنسخت');

  Future<String?> copyText(String text, String done) async {
    await copy(text);
    return done;
  }

  Future<String?> _text(String text, Rect? origin, String copied) async {
    try {
      await send(ShareParams(text: text, sharePositionOrigin: origin, mailToFallbackEnabled: !kIsWeb));
      return null;
    } on Object {
      // A browser without a share sheet: the clipboard always works.
      if (!kIsWeb) rethrow;
      return copyText(text, copied);
    }
  }
}
