import 'package:oda_w_sala/main.dart';
import 'package:oda_w_sala/src/editor/inspector.dart';
import 'package:oda_w_sala/src/editor/plan_canvas.dart';
import 'package:oda_w_sala/src/share/design_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support.dart';

void main() {
  for (final (name, size) in [
    ('small phone', const Size(360, 640)),
    ('iPhone', const Size(393, 852)),
    ('phone on its side', const Size(852, 393)),
    ('iPad', const Size(820, 1180)),
    ('iPad on its side', const Size(1180, 820)),
  ]) {
    testWidgets('furnish and paint on $name', (tester) async {
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          OdaWSalaApp(links: IncomingLinks.from(() async => null, const Stream.empty())),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // The answers a first-time user is offered give the 90 m² flat of the current model.
      await tester.tap(find.text('ابدأ تصميم جديد'));
      await settle(tester);
      final empty = find.text('شقة فاضية');
      await tester.ensureVisible(empty);
      await settle(tester);
      await tester.tap(empty);
      await settle(tester);
      await tester.tap(find.text('افتح الشقة'));
      await settle(tester);
      expect(find.byType(PlanCanvas), findsOneWidget);

      await tester.tap(find.text('كنبة ٣ مقاعد'));
      await settle(tester);
      expect(find.byTooltip('لف'), findsOneWidget);
      await tester.tap(find.byTooltip('لف'));
      await settle(tester);
      await tester.tap(find.byTooltip('الخصائص'));
      await settle(tester);
      expect(find.text('210 سم'), findsOneWidget);
      await tester.tap(find.byTooltip('زوّد الطول'));
      await settle(tester);
      expect(find.text('215 سم'), findsOneWidget);
      await tester.tap(find.text('الشكل'));
      await settle(tester);
      await tester.tap(find.text('مودرن'));
      await settle(tester);
      await tester.tap(find.text('اللون والخامة'));
      await settle(tester);
      await tester.tap(find.text('جلد'));
      await settle(tester);
      final burgundy = find.text('نبيتي', skipOffstage: false);
      await tester.dragUntilVisible(
        burgundy,
        find.descendant(of: find.byType(Inspector), matching: find.byType(ListView)).last,
        const Offset(0, -60),
      );
      await settle(tester);
      await tester.tap(find.text('نبيتي'));
      await settle(tester);
      await tester.tap(find.byTooltip('اقفل الخصائص'));
      await settle(tester);

      await tester.tap(find.byTooltip('دوّر'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'ثلاجة');
      await settle(tester);
      expect(find.text('تلاجة'), findsOneWidget);
      await tester.tap(find.byTooltip('اقفل البحث'));
      await settle(tester);

      await tester.tap(find.text('الأرضيات'));
      await settle(tester);
      await tester.tap(find.text('رخام'));
      await settle(tester);
      await tester.tap(find.text('الحيطان'));
      await settle(tester);
      await tester.tap(find.text('بيج'));
      await settle(tester);
      await tester.tap(find.byTooltip('شيل'));
      await settle(tester);
      expect(find.byTooltip('لف'), findsNothing);

      // No Unity in tests: the 3D tab explains itself instead of crashing.
      await tester.tap(find.text('3D'));
      await settle(tester);
      expect(find.textContaining('ثلاثي الأبعاد'), findsOneWidget);
    });
  }
}
