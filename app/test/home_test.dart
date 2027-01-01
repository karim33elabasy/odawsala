import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/furnish.dart';
import 'package:oda_w_sala/src/core/orientation.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/editor/plan_canvas.dart';
import 'package:oda_w_sala/src/home/home_screen.dart';
import 'package:oda_w_sala/src/home/words.dart';
import 'package:oda_w_sala/src/projects/project.dart';
import 'package:oda_w_sala/src/projects/project_store.dart';
import 'package:oda_w_sala/src/share/design_import.dart';
import 'package:oda_w_sala/src/share/share_doc.dart';
import 'package:oda_w_sala/src/theme.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support.dart';

IncomingLinks noLinks() => IncomingLinks.from(() async => null, const Stream.empty());

void main() {
  final catalog = loadCatalog();
  ApartmentPlan planOf(String id) => ApartmentPlan.fromJson(id, readJson('assets/plans/$id.json'));

  late ProjectStore store;
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    store = ProjectStore();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 640),
    IncomingLinks? links,
    Future<SharedDesign?> Function()? pickFile,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: HomeScreen(store: store, links: links ?? noLinks(), pickFile: pickFile ?? () async => null),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  Future<void> scrollTo(WidgetTester tester, Finder what) async {
    await tester.scrollUntilVisible(what, 120, scrollable: find.byType(Scrollable).first);
    await settle(tester);
  }

  Future<void> show(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await settle(tester);
  }

  Future<List<Project>> saved(WidgetTester tester) async =>
      (await tester.runAsync(() => store.list(catalog)))!;

  for (final size in const [Size(360, 640), Size(1180, 820)]) {
    testWidgets('a new furnished 75 m² flat with an even number, on ${size.width.round()} px', (
      tester,
    ) async {
      await open(tester, size: size);
      expect(find.text('لسه ما عملتش تصميم'), findsOneWidget);
      await scrollTo(tester, find.textContaining('غير تابع لصندوق الإسكان الاجتماعي'));

      await tester.tap(find.text('ابدأ تصميم جديد'));
      await settle(tester);
      await tester.tap(find.text('٧٥ متر'));
      await settle(tester);
      // Both models of this area are reconstructions, and say so.
      expect(find.text('تقريبي'), findsNWidgets(2));
      expect(find.textContaining('النموذج ده تقريبي'), findsOneWidget);
      await show(tester, find.text('الشكل القديم'));
      await tester.tap(find.text('الشكل القديم'));
      await settle(tester);
      expect(find.textContaining('رسبشن مستطيل طويل'), findsOneWidget);
      await show(tester, find.text('الشكل الجديد'));
      await tester.tap(find.text('الشكل الجديد'));
      await settle(tester);

      await show(tester, find.byType(TextField));
      expect(find.textContaining('على إيدك اليمين. لو عندك على الشمال'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '6');
      await settle(tester);
      expect(find.text('الدور الأول · شقتك معكوسة عن الرسمة'), findsOneWidget);
      expect(find.textContaining('على إيدك الشمال. لو عندك على اليمين'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '5');
      await settle(tester);
      expect(find.text('الدور الأول · شقتك زي الرسمة'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '٦');
      await settle(tester);
      expect(find.text('الدور الأول · شقتك معكوسة عن الرسمة'), findsOneWidget);

      await show(tester, find.text('مودرن'));
      await tester.tap(find.text('مودرن'));
      await settle(tester);
      await tester.tap(find.text('افرشها وافتحها'));
      await settle(tester);
      expect(find.byType(PlanCanvas), findsOneWidget);
      expect(find.text('شقتي ٧٥ متر'), findsOneWidget);

      final project = (await saved(tester)).single;
      expect(project.name, 'شقتي ٧٥ متر');
      expect(project.unit, 6);
      expect(project.design.planId, 'social_75_new');
      expect(project.design.flip, const PlanFlip(x: true));
      expect(project.design.items.length, greaterThan(25));
      // Exactly what furnishing the mirrored flat gives.
      final plan = planOf('social_75_new').flipped(const PlanFlip(x: true));
      final expected = furnish(
        plan,
        catalog,
        Design(planId: plan.id, flip: plan.flip),
        FurnishStyle.byId('modern')!,
      );
      expect(project.design.toJson(), expected.toJson());

      // Back home it is listed, and the next design starts from the same answers.
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.text('شقتي ٧٥ متر'), findsOneWidget);
      expect(find.text('٧٥ متر · الشكل الجديد · شقة ٦'), findsOneWidget);
      await tester.tap(find.text('ابدأ تصميم جديد'));
      await settle(tester);
      expect(find.textContaining('النموذج ده تقريبي'), findsOneWidget);
      await show(tester, find.byType(TextField));
      expect(find.text('الدور الأول · شقتك معكوسة عن الرسمة'), findsOneWidget);

      // Turned by hand, and empty this time.
      await show(tester, find.text('اقلب الشقة'));
      await tester.tap(find.text('اقلب الشقة'));
      await settle(tester);
      expect(find.text('الدور الأول · اتقلبت بإيدك'), findsOneWidget);
      await show(tester, find.text('شقة فاضية'));
      await tester.tap(find.text('شقة فاضية'));
      await settle(tester);
      await tester.tap(find.text('افتح الشقة'));
      await settle(tester);
      expect(find.byType(PlanCanvas), findsOneWidget);
      final second = (await saved(tester)).firstWhere((p) => p.name == 'شقتي ٧٥ متر ٢');
      expect(second.design.flip, PlanFlip.none);
      expect(second.design.items, isEmpty);
    });
  }

  Project project(String name, {String planId = 'social_90_a', int? unit, int hoursAgo = 0}) => Project(
    id: store.newId(),
    name: name,
    unit: unit,
    design: furnish(planOf(planId), catalog, Design(planId: planId), furnishStyles.first),
    updatedAt: DateTime.now().subtract(Duration(hours: hoursAgo)),
  );

  testWidgets('saved designs can be renamed, copied and deleted', (tester) async {
    await tester.runAsync(() async {
      await store.save(project('شقة ماما', hoursAgo: 50, unit: 3));
      await store.save(project('شقة العروسة', planId: 'social_75_old'));
    });
    await open(tester);
    expect(find.text('لسه ما عملتش تصميم'), findsNothing);
    // The latest first.
    expect(
      tester.getTopLeft(find.text('شقة العروسة')).dy,
      lessThan(tester.getTopLeft(find.text('شقة ماما')).dy),
    );
    expect(find.text('٩٠ متر · الشكل الجديد · شقة ٣'), findsOneWidget);
    expect(find.textContaining('من ٢ يوم'), findsOneWidget);

    Future<void> menu(String name, String choice) async {
      final card = find.ancestor(of: find.text(name), matching: find.byType(InkWell)).first;
      await tester.tap(find.descendant(of: card, matching: find.byTooltip('اختيارات التصميم')));
      await settle(tester);
      await tester.tap(find.text(choice));
      await settle(tester);
    }

    await menu('شقة ماما', 'غيّر الاسم');
    await tester.enterText(find.byType(TextField), 'بيت العيلة');
    await tester.tap(find.text('تمام'));
    await settle(tester);
    expect(find.text('شقة ماما'), findsNothing);
    expect(find.text('بيت العيلة'), findsOneWidget);

    await menu('بيت العيلة', 'اعمل نسخة');
    expect(find.text('بيت العيلة (نسخة)'), findsOneWidget);
    expect((await saved(tester)).map((p) => p.name), ['بيت العيلة (نسخة)', 'شقة العروسة', 'بيت العيلة']);

    await menu('شقة العروسة', 'امسح');
    expect(find.text('تمسح التصميم؟'), findsOneWidget);
    await tester.tap(find.text('سيبه'));
    await settle(tester);
    expect(find.text('شقة العروسة'), findsOneWidget);
    await menu('شقة العروسة', 'امسح');
    await tester.tap(find.widgetWithText(FilledButton, 'امسح'));
    await settle(tester);
    expect(find.text('شقة العروسة'), findsNothing);
    expect((await saved(tester)).map((p) => p.name), ['بيت العيلة (نسخة)', 'بيت العيلة']);

    await menu('بيت العيلة', 'شارك');
    expect(find.text('شارك تصميمك'), findsOneWidget);
  });

  testWidgets('the flat is turned and renamed from the editor', (tester) async {
    final before = project('شقة ماما', unit: 1);
    await tester.runAsync(() => store.save(before));
    await open(tester);
    await tester.tap(find.text('شقة ماما'));
    await settle(tester);
    expect(find.byType(PlanCanvas), findsOneWidget);

    await tester.tap(find.byTooltip('اسم الشقة واتجاهها'));
    await settle(tester);
    await tester.tap(find.text('رقم الشقة واتجاهها'));
    await settle(tester);
    expect(find.text('الدور الأرضي · شقتك زي الرسمة'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '8');
    await settle(tester);
    expect(find.text('الدور الأول · شقتك معكوسة عن الرسمة'), findsOneWidget);
    await tester.tap(find.text('تمام'));
    await settle(tester);
    expect(find.text('الشقة اتقلبت والعفش اتنقل معاها'), findsOneWidget);
    expect(find.byType(PlanCanvas), findsOneWidget);

    var now = (await saved(tester)).single;
    expect(now.unit, 8);
    expect(now.design.flip, const PlanFlip(x: true));
    final plan = planOf('social_90_a');
    expect(now.design.toJson(), before.design.flippedTo(const PlanFlip(x: true), plan).toJson());

    // The new editor saves into the same design.
    await tester.tap(find.byTooltip('رجوع خطوة').hitTestable(), warnIfMissed: false);
    await tester.tap(find.byTooltip('اسم الشقة واتجاهها'));
    await settle(tester);
    await tester.tap(find.text('غيّر الاسم'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'بيت العيلة');
    await tester.tap(find.text('تمام'));
    await settle(tester);
    expect(find.text('بيت العيلة'), findsOneWidget);
    now = (await saved(tester)).single;
    expect(now.name, 'بيت العيلة');
    expect(now.id, before.id);
    expect(now.design.items.length, before.design.items.length);
  });

  SharedDesign shared(String name, {String planId = 'social_75_old', int? unit = 4}) {
    final plan = planOf(planId).flipped(const PlanFlip(x: true));
    final design = furnish(plan, catalog, Design(planId: planId, flip: plan.flip), furnishStyles.first);
    return SharedDesign.of(design, name: name, unit: unit);
  }

  testWidgets('a design from the link that started the app becomes a new design', (tester) async {
    final doc = shared('شقة خالتي');
    await tester.runAsync(() => store.save(project('شقة خالتي')));
    await open(tester, links: IncomingLinks.from(() async => linkFor(doc), const Stream.empty()));
    expect(find.text('تصميم من لينك'), findsOneWidget);
    expect(find.textContaining('٧٥ متر · الشكل القديم'), findsOneWidget);
    await tester.tap(find.text('افتحه'));
    await settle(tester);
    expect(find.byType(PlanCanvas), findsOneWidget);
    // The name was taken.
    expect(find.text('شقة خالتي ٢'), findsOneWidget);
    final all = await saved(tester);
    expect(all.map((p) => p.name), ['شقة خالتي ٢', 'شقة خالتي']);
    expect(all.first.unit, 4);
    expect(all.first.design.flip, const PlanFlip(x: true));
    expect(all.first.design.items.length, doc.build(catalog).items.length);
  });

  testWidgets('links that come later: refused, opened, and not kept twice', (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    await open(tester, links: IncomingLinks.from(() async => null, links.stream));
    final doc = shared('شقة خالتي', unit: null);

    links.add(linkFor(doc, inApp: true));
    await settle(tester);
    expect(find.text('تصميم من لينك'), findsOneWidget);
    await tester.tap(find.text('مش دلوقتي'));
    await settle(tester);
    expect(await saved(tester), isEmpty);

    links.add(linkFor(doc));
    await settle(tester);
    await tester.tap(find.text('افتحه'));
    await settle(tester);
    expect(find.byType(PlanCanvas), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);

    links.add(linkFor(doc));
    await settle(tester);
    expect(find.textContaining('عندك قبل كده'), findsOneWidget);
    await tester.tap(find.text('افتحه'));
    await settle(tester);
    expect(find.byType(PlanCanvas), findsOneWidget);
    expect(await saved(tester), hasLength(1));
  });

  testWidgets('what cannot be opened is explained, not crashed on', (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    final unknown = SharedDesign.of(const Design(planId: 'villa_500'), name: 'فيلا');
    var picked = unknown;
    await open(
      tester,
      links: IncomingLinks.from(() async => linkFor(unknown), links.stream),
      pickFile: () async => picked,
    );
    expect(find.textContaining('مش موجودة عندك'), findsOneWidget);
    expect(find.text('تصميم من لينك'), findsNothing);

    links.add(Uri.parse('$appScheme://d/1AAAA'));
    await settle(tester);
    expect(find.textContaining('اللينك ناقص أو باظ'), findsOneWidget);

    // A file that claims to be a design but is not one inside.
    picked = const SharedDesign(
      name: 'x',
      design: {'plan': 'social_90_a', 'items': <Object>[], 'schema': 'other'},
    );
    await tester.tap(find.text('افتح ملف تصميم'));
    await settle(tester);
    expect(find.textContaining('باظ وهو بيتبعت'), findsOneWidget);

    picked = shared('من ملف');
    await tester.tap(find.text('افتح ملف تصميم'));
    await settle(tester);
    expect(find.text('تصميم من ملف'), findsOneWidget);
    await tester.tap(find.text('افتحه'));
    await settle(tester);
    expect(find.byType(PlanCanvas), findsOneWidget);
    expect((await saved(tester)).single.name, 'من ملف');
  });

  test('the cue at the front door follows the flat as it is mirrored', () {
    for (final id in const ['social_90_a', 'social_90_old', 'social_75_new', 'social_75_old']) {
      final plan = planOf(id);
      final cue = entranceCue(plan)!;
      expect(cue.room.type, RoomType.balcony, reason: id);
      // All four are drawn with the door at the bottom left and the balcony far right.
      expect(cue.onRight, isTrue, reason: id);
      expect(entranceCue(plan.flipped(const PlanFlip(x: true)))!.onRight, isFalse, reason: id);
      expect(entranceCue(plan.flipped(const PlanFlip(y: true)))!.onRight, isFalse, reason: id);
      // Turned round, not mirrored.
      expect(entranceCue(plan.flipped(const PlanFlip(x: true, y: true)))!.onRight, isTrue, reason: id);
    }
  });

  test('words', () {
    expect(arNum(90), '٩٠');
    expect(parseNum(' 12 '), 12);
    expect(parseNum('١٢'), 12);
    expect(parseNum('1٢'), 12);
    expect(parseNum(''), isNull);
    expect(parseNum('12345'), isNull);
    expect(parseNum('x'), isNull);
    expect(floorNameAr(0), 'الدور الأرضي');
    expect(floorNameAr(5), 'الدور الخامس');
    expect(floorNameAr(12), 'الدور رقم ١٢');
    final now = DateTime(2026, 5, 10, 15);
    expect(agoAr(now.subtract(const Duration(seconds: 30)), now), 'دلوقتي');
    expect(agoAr(now.subtract(const Duration(minutes: 20)), now), 'من ٢٠ دقيقة');
    expect(agoAr(now.subtract(const Duration(hours: 3)), now), 'من ٣ ساعة');
    expect(agoAr(now.subtract(const Duration(hours: 20)), now), 'امبارح');
    expect(agoAr(now.subtract(const Duration(days: 6)), now), 'من ٦ يوم');
    expect(agoAr(DateTime(2025, 1, 2), now), '٢/١/٢٠٢٥');
    expect(uniqueName('شقتي', const []), 'شقتي');
    expect(uniqueName('شقتي', const ['شقتي', 'شقتي ٢']), 'شقتي ٣');
  });
}
