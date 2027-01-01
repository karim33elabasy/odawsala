/// Designs coming into the app: from a file the user picks, or from a link.
///
/// For the home screen:
///
/// ```dart
/// // «افتح ملف»
/// try {
///   final doc = await pickDesignFile();          // null: the user backed out
///   if (doc != null) open(doc);
/// } on FormatException catch (e) {
///   show(e.message);                             // Arabic, ready for a SnackBar
/// }
///
/// // Links, once, where the app starts (needs the catalogue and plans loaded):
/// final links = IncomingLinks();
/// final first = await links.initial();           // the link that launched the app, if any
/// if (first != null) open(first);
/// final sub = links.later.listen(open);          // links tapped while the app runs
/// links.problems.listen(show);                   // our link, but unreadable: Arabic message
///
/// void open(SharedDesign doc) {
///   final plan = plans[doc.planId];              // unknown plan: tell the user to update
///   final design = doc.build(catalog);           // FormatException if it is damaged
///   // doc.name and doc.unit are what the sender called it and which flat it is.
/// }
/// ```
///
/// `odawsala://d/<payload>` reaches the app through the intent filter in
/// AndroidManifest.xml and `CFBundleURLTypes` in Info.plist. In the web build
/// the page's own address is the initial link (`https://<base>/#/d/<payload>`).
library;

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'share_doc.dart';

/// Lets the user pick a `.odasala` file (or a design saved as `.json`).
///
/// Null when nothing was picked. A file that is not a design throws a
/// [FormatException] whose message is written for the user.
Future<SharedDesign?> pickDesignFile() async {
  // Any file: Android and iOS know no type for ".odasala" and would grey ours out.
  final file = await FilePicker.pickFile(dialogTitle: 'اختار ملف التصميم');
  if (file == null) return null;
  return readDesignFile(file.name, file.lengthSync(), file.readAsBytes);
}

/// The checks behind [pickDesignFile], apart from the picker.
Future<SharedDesign> readDesignFile(String name, int? length, Future<List<int>> Function() read) async {
  final dot = name.lastIndexOf('.');
  final extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  // Some file managers rename downloads ("x.odasala.txt", "x (1).bin"), so only the
  // clearly foreign ones are turned away unread.
  const foreign = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'pdf', 'mp4', 'mov', 'mp3', 'zip', 'apk'};
  if (foreign.contains(extension)) {
    throw const FormatException('ده مش ملف تصميم. ملفات «أوضة وصالة» آخرها ‎.odasala');
  }
  if (length != null && length > maxFileBytes) throw const FormatException('الملف أكبر من إنه يكون تصميم');
  final List<int> bytes;
  try {
    bytes = await read();
  } on Object {
    throw const FormatException('الملف مش راضي يتفتح. جرّب تنزّله على الموبايل الأول');
  }
  final doc = SharedDesign.decodeFileBytes(bytes);
  if (doc.name.isNotEmpty) return doc;
  // A bare design has no name of its own; the file's will do.
  return SharedDesign(name: dot > 0 ? name.substring(0, dot) : name, unit: doc.unit, design: doc.design);
}

/// Links to designs that open the app or reach it while it runs.
class IncomingLinks {
  /// Listens to the platform, and to [also]. Create it once, early, or the
  /// launch link is missed.
  factory IncomingLinks({Stream<Uri>? also}) {
    final links = AppLinks();
    final all = StreamController<Uri>();
    links.uriLinkStream.listen(all.add, onError: (Object _) {});
    also?.listen(all.add);
    // In a browser the page's own address is the link, whatever the plugin makes of it.
    return IncomingLinks.from(kIsWeb ? () async => Uri.base : links.getInitialLink, all.stream);
  }

  /// With another source of links, for tests.
  IncomingLinks.from(this._initial, this._stream);

  final Future<Uri?> Function() _initial;
  final Stream<Uri> _stream;
  // Not broadcast: a problem with the launch link waits for its listener.
  final StreamController<String> _problems = StreamController();
  Future<Uri?>? _launch;

  Future<Uri?> get _launchLink => _launch ??= Future.sync(_initial).catchError((Object _) => null);

  SharedDesign? _read(Uri link) {
    final problem = linkProblem(link);
    if (problem != null) _problems.add(problem);
    return problem == null ? parseLink(link) : null;
  }

  /// The design in the link that started the app, or null: started some other
  /// way, or the link was not a readable design (see [problems]).
  Future<SharedDesign?> initial() async {
    final link = await _launchLink;
    return link == null ? null : _read(link);
  }

  /// Designs from links that arrive after the start. The platform repeats the
  /// launch link to its first listener; that one is left to [initial].
  Stream<SharedDesign> get later {
    var first = true;
    return _stream
        .asyncMap((link) async {
          final launch = await _launchLink;
          final repeat = first && launch != null && link == launch;
          first = false;
          return repeat ? null : _read(link);
        })
        .where((d) => d != null)
        .cast<SharedDesign>();
  }

  /// Arabic messages for links that were meant for the app but could not be
  /// read. One listener; what happened before it listened is kept for it.
  Stream<String> get problems => _problems.stream;
}
