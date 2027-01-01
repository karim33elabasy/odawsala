import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oda_w_sala/src/core/catalog.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';
import 'package:oda_w_sala/src/editor/editor_screen.dart';
import 'package:oda_w_sala/src/share/design_import.dart';
import 'package:oda_w_sala/src/share/share_actions.dart';
import 'package:oda_w_sala/src/share/share_doc.dart';
import 'package:oda_w_sala/src/share/share_image.dart';
import 'package:oda_w_sala/src/share/shopping_list.dart';
import 'package:oda_w_sala/src/theme.dart';
import 'package:share_plus/share_plus.dart';

import 'share_support.dart';
import 'support.dart';

void main() {
  final plan = loadPlan();
  final catalog = loadCatalog();
  final typical = typicalDesign(plan, catalog);
  final big = bigDesign(plan, catalog);

  /// A link keeps everything but the digits of a position past 0.01 cm.
  void expectSame(Design got, Design want) {
    Map<String, dynamic> rest(Design d) => d.toJson()..remove('items');
    expect(jsonEncode(rest(got)), jsonEncode(rest(want)));
    expect(got.items.length, want.items.length);
    for (final (n, a) in got.items.indexed) {
      final b = want.items[n];
      expect(a.x, closeTo(b.x, 0.0051));
      expect(a.y, closeTo(b.y, 0.0051));
      Map<String, dynamic> look(PlacedItem i) => i.toJson()..removeWhere((k, _) => k == 'x' || k == 'y');
      expect(jsonEncode(look(a)), jsonEncode(look(b)));
      expect(a.looksLike(b), isTrue);
    }
  }

  group('link', () {
    test('a design survives the trip, in both forms of the link', () {
      for (final (label, design, limit) in [('typical', typical, 600), ('large', big, 3300)]) {
        final doc = SharedDesign.of(design, name: 'شقة العمر', unit: 3);
        final web = linkFor(doc), app = linkFor(doc, inApp: true);
        // ignore: avoid_print
        print('$label: ${design.items.length} pieces, link of ${web.toString().length} characters');
        expect(web.toString().length, lessThan(limit));
        expect(web.toString(), startsWith('$shareBase/#/d/1'));
        expect(app.toString(), startsWith('odawsala://d/1'));
        for (final link in [web, app, Uri.parse(web.toString()), Uri.parse(app.toString())]) {
          final back = parseLink(link)!;
          expect(back.name, 'شقة العمر');
          expect(back.unit, 3);
          expect(back.planId, plan.id);
          expectSame(back.build(catalog), design);
          expect(linkProblem(link), isNull);
        }
      }
    });

    test('the payload holds only characters every chat app leaves alone', () {
      final payload = encodePayload(SharedDesign.of(big, name: 'a/b?c#d&e "f"'));
      expect(payload, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
      expect(decodePayload(payload).name, 'a/b?c#d&e "f"');
      expect(decodePayload(payload).unit, isNull);
    });

    test('what is not a link to a design is nothing, without a complaint', () {
      for (final other in [
        'https://example.com/',
        'https://example.com/#/about',
        '$shareBase/',
        '$shareBase/#/',
        'odawsala://open',
        'mailto:someone@example.com',
        'file:///d/1abc',
      ]) {
        expect(parseLink(Uri.parse(other)), isNull, reason: other);
        expect(linkProblem(Uri.parse(other)), isNull, reason: other);
      }
    });

    test('a damaged link is refused with words for the user', () {
      final good = encodePayload(SharedDesign.of(typical, name: 'x'));
      final middle = good.length ~/ 2;
      final flipped = good.replaceRange(middle, middle + 1, good[middle] == 'A' ? 'B' : 'A');
      // Unpacks to far more than any design.
      final bomb = encodePayload(
        SharedDesign(name: 'x' * 80, design: {'plan': 'p', 'items': <Object>[], 'pad': 'a' * 900000}),
      );
      for (final bad in [
        '1',
        '1!!!',
        '1AAAA',
        '1${base64Url.encode(utf8.encode('{"d":{}}'))}',
        good.substring(0, good.length - 7), // cut short by a chat app
        flipped,
        '2${good.substring(1)}', // a later format
        '~${good.substring(1)}',
        '1${'A' * 40000}',
        bomb,
      ]) {
        for (final link in ['$shareBase/#/d/$bad', 'odawsala://d/$bad']) {
          final uri = Uri.tryParse(link);
          if (uri == null) continue;
          expect(parseLink(uri), isNull, reason: bad.length > 60 ? bad.substring(0, 60) : bad);
          expect(linkProblem(uri), contains('اللينك'));
        }
        expect(() => decodePayload(bad), throwsFormatException);
      }
      expect(linkProblem(Uri.parse('odawsala://d/2abc')), contains('أحدث'));
    });

    test('a design that is not one fails when it is built, not later', () {
      final odd = SharedDesign(name: 'x', design: {'plan': 'p', 'items': <Object>[], 'schema': 'other'});
      expect(() => odd.build(catalog), throwsFormatException);
      final broken = SharedDesign(
        name: 'x',
        design: {'schema': 'oda-w-sala-design/1', 'plan': 'p', 'walls': 7, 'items': <Object>[]},
      );
      expect(() => broken.build(catalog), throwsFormatException);
      final link = linkFor(broken);
      expect(() => parseLink(link)!.build(catalog), throwsFormatException);
    });
  });

  group('file', () {
    test('keeps the design exactly', () {
      final doc = SharedDesign.of(big, name: 'بيت/العيلة: "الجديد"', unit: 12);
      expect(doc.fileName, 'بيت العيلة   الجديد.odasala');
      expect(const SharedDesign(name: ' ', design: {}).fileName, 'design.odasala');
      final json = jsonDecode(doc.encodeFile()) as Map<String, dynamic>;
      expect(json['schema'], 'oda-w-sala-file/1');
      expect(json['app'], 'oda-w-sala');
      final back = SharedDesign.decodeFileBytes(utf8.encode(doc.encodeFile()));
      expect(back.name, doc.name);
      expect(back.unit, 12);
      expect(jsonEncode(back.build(catalog).toJson()), jsonEncode(big.toJson()));
    });

    test('a design as the app stores it is read too', () async {
      final doc = await readDesignFile(
        'شقتي.json',
        null,
        () async => utf8.encode(jsonEncode(typical.toJson())),
      );
      expect(doc.name, 'شقتي');
      expect(doc.unit, isNull);
      expect(doc.build(catalog).items.length, typical.items.length);
    });

    test('other files are refused in Arabic', () async {
      final good = SharedDesign.of(typical, name: 'x').toFileJson();
      for (final bad in [
        '',
        'hello',
        '[]',
        '{}',
        '{"schema":"furniture-catalog/1.0"}',
        jsonEncode({...good, 'design': null}),
        jsonEncode({...good, 'design': <String, dynamic>{}}),
        jsonEncode({
          ...good,
          'design': {'plan': 'p', 'items': 3},
        }),
      ]) {
        expect(
          () => SharedDesign.decodeFile(bad),
          throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('أوضة وصالة'))),
          reason: bad,
        );
      }
      expect(
        () => SharedDesign.decodeFile(jsonEncode({...good, 'schema': 'oda-w-sala-file/2'})),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('أحدث'))),
      );
      expect(() => SharedDesign.decodeFileBytes([0xff, 0xfe, 0x00, 0x80]), throwsFormatException);
      expect(() => SharedDesign.decodeFileBytes(Uint8List(maxFileBytes + 1)), throwsFormatException);

      var read = false;
      Future<List<int>> bytes() async {
        read = true;
        return [1, 2, 3];
      }

      await expectLater(readDesignFile('صورة.JPG', 10, bytes), throwsFormatException);
      await expectLater(readDesignFile('x.odasala', maxFileBytes + 1, bytes), throwsFormatException);
      expect(read, isFalse);
      await expectLater(readDesignFile('x.odasala', 3, bytes), throwsFormatException);
      await expectLater(
        readDesignFile('x.odasala', 3, () => throw StateError('gone')),
        throwsFormatException,
      );
    });
  });

  group('incoming links', () {
    test('the launch link comes once, later ones as they arrive', () async {
      final a = linkFor(SharedDesign.of(typical, name: 'الأولاني'), inApp: true);
      final b = linkFor(SharedDesign.of(typical, name: 'التاني'));
      final source = StreamController<Uri>();
      final links = IncomingLinks.from(() async => a, source.stream);
      final problems = <String>[];
      links.problems.listen(problems.add);

      expect((await links.initial())!.name, 'الأولاني');
      final later = <String>[];
      final sub = links.later.listen((d) => later.add(d.name));
      source
        ..add(a) // the platform repeats the launch link
        ..add(Uri.parse('https://example.com/'))
        ..add(b)
        ..add(Uri.parse('odawsala://d/1broken'))
        ..add(a); // tapped again
      await pumpEventQueue();
      expect(later, ['التاني', 'الأولاني']);
      expect(problems, hasLength(1));
      await sub.cancel();
    });

    test('an app opened from its icon has no launch link', () async {
      final links = IncomingLinks.from(() async => null, const Stream.empty());
      expect(await links.initial(), isNull);
      expect(await links.later.toList(), isEmpty);
      final failing = IncomingLinks.from(() => throw StateError('no plugin'), const Stream.empty());
      expect(await failing.initial(), isNull);
    });
  });

  group('shopping list', () {
    test('counts the pieces of each room with their sizes', () {
      final c = EditorController(
        plan: plan,
        catalog: catalog,
        design: Design(planId: plan.id),
      );
      Room room(String id) => plan.roomById(id)!;
      c
        ..selectRoom('reception')
        ..add(catalog.find('armchair')!)
        ..add(catalog.find('armchair')!)
        ..add(catalog.find('sofa_3')!.resized(Measure.w, 225))
        ..selectRoom('bedroom_master')
        ..add(catalog.find('armchair')!);
      addTearDown(c.dispose);
      expect(c.design.items, hasLength(4));

      final text = shoppingList(c.design, plan, name: 'شقة العمر');
      final lines = text.split('\n');
      expect(lines.first, 'قايمة العفش — شقة العمر');
      expect(lines[1], 'المجموع: 4 قطعة');
      final reception = lines.indexOf('${room('reception').nameAr}:');
      final bedroom = lines.indexOf('${room('bedroom_master').nameAr}:');
      expect(reception, greaterThan(1));
      expect(bedroom, greaterThan(reception));
      expect(lines.sublist(reception + 1, reception + 3), [
        '• فوتيه ×2 — 88 × 84 × 84 سم',
        '• كنبة ٣ مقاعد — 225 × 88 × 82 سم',
      ]);
      expect(lines[bedroom + 1], '• فوتيه — 88 × 84 × 84 سم');
      // Rooms with nothing in them are left out.
      expect(text, isNot(contains(room('kitchen').nameAr)));
      expect(lines.last, contains('أوضة وصالة'));
    });

    test('says so when there is nothing to buy yet', () {
      final text = shoppingList(Design(planId: plan.id), plan);
      expect(text.split('\n').first, 'قايمة العفش');
      expect(text, contains('لسه مفيش عفش'));
    });
  });

  group('picture', () {
    test('caption', () {
      expect(designCaption(typical, areaM2: 90, unit: 3), '90 م² · شقة رقم 3 · 12 قطعة');
      expect(designCaption(Design(planId: plan.id)), '');
    });

    testWidgets('is a PNG 1080 wide with the whole flat on it', (tester) async {
      final png = (await tester.runAsync(
        () => renderDesignPng(plan: plan, design: big, name: 'شقة العمر', areaM2: 90, unit: 3),
      ))!;
      expect(png.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      final header = ByteData.sublistView(png, 16, 24);
      final width = header.getUint32(0), height = header.getUint32(4);
      expect(width, 1080);
      expect(height, inInclusiveRange(1200, 2200));
      // ignore: avoid_print
      print('picture: $width×$height, ${png.length ~/ 1024} KB');
    });
  });

  for (final (name, size) in [('small phone', const Size(360, 640)), ('tablet', const Size(1180, 820))]) {
    testWidgets('the share sheet on a $name', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final sent = <ShareParams>[];
      final saved = <String, Uint8List>{};
      final copied = <String>[];
      final controller = EditorController(
        plan: plan,
        catalog: catalog,
        design: Design(planId: plan.id),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: EditorScreen(
              title: 'نموذج أ',
              designName: 'شقة العمر',
              unit: 3,
              areaM2: 90,
              controller: controller,
              shareActions: ShareActions(
                send: (p) async => sent.add(p),
                save: (name, bytes) async {
                  saved[name] = bytes;
                  return true;
                },
                copy: (text) async => copied.add(text),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('كنبة ٣ مقاعد'));
      await tester.pumpAndSettle();
      expect(find.text('نموذج أ'), findsOneWidget);

      Future<void> open() async {
        await tester.tap(find.byTooltip('شارك'));
        await tester.pumpAndSettle();
      }

      await open();
      for (final choice in ['ابعت لينك', 'ابعت صورة', 'احفظ ملف', 'قايمة العفش']) {
        expect(find.text(choice), findsOneWidget);
      }

      await tester.tap(find.text('ابعت لينك'));
      await tester.pumpAndSettle();
      expect(find.text('ابعت لينك'), findsNothing);
      final link = Uri.parse(sent.single.text!.split('\n').last);
      final back = parseLink(link)!;
      expect(back.name, 'شقة العمر');
      expect(back.unit, 3);
      expect(back.build(catalog).items.single.type.id, 'sofa_3');

      await open();
      await tester.tap(find.text('احفظ ملف'));
      await tester.pumpAndSettle();
      expect(find.text('الملف اتحفظ'), findsOneWidget);
      expect(SharedDesign.decodeFileBytes(saved['شقة العمر.odasala']!).build(catalog).items, hasLength(1));

      await open();
      await tester.tap(find.text('قايمة العفش'));
      await tester.pumpAndSettle();
      expect(find.textContaining('كنبة ٣ مقاعد — 210 × 88 × 82 سم'), findsOneWidget);
      await tester.tap(find.text('انسخ'));
      await tester.pumpAndSettle();
      expect(copied.single, startsWith('قايمة العفش — شقة العمر'));
      expect(find.text('القايمة اتنسخت'), findsOneWidget);

      await open();
      await tester.runAsync(() async {
        await tester.tap(find.text('ابعت صورة'));
        for (var i = 0; i < 50 && sent.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(sent.last.files!.single.mimeType, 'image/png');
      expect(sent.last.fileNameOverrides, ['oda-w-sala.png']);
      expect(sent.last.text, contains('/#/d/1'));
    });
  }
}
