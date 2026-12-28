import 'package:oda_w_sala/main.dart';
import 'package:oda_w_sala/src/editor/plan_canvas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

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
        await tester.pumpWidget(const OdaWSalaApp());
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('ابدأ الفرش'));
      await tester.pumpAndSettle();
      expect(find.byType(PlanCanvas), findsOneWidget);

      await tester.tap(find.text('كنبة ٣ مقاعد'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('لف'), findsOneWidget);
      await tester.tap(find.byTooltip('لف'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('اللون'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('نبيتي'));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ألوان الحيطان'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('بيج'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('شيل'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('لف'), findsNothing);

      // No Unity in tests: the 3D tab explains itself instead of crashing.
      await tester.tap(find.text('3D'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ثلاثي الأبعاد'), findsOneWidget);
    });
  }
}
