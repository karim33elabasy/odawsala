import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';
import 'package:oda_w_sala/src/editor/panels.dart';
import 'package:oda_w_sala/src/theme.dart';

import 'support.dart';

void main() {
  for (final (name, size) in [
    ('small phone', const Size(360, 640)),
    ('iPad on its side', const Size(1180, 820)),
  ]) {
    testWidgets('a ready style furnishes the flat or one room on $name', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final plan = loadPlan();
      final c = EditorController(
        plan: plan,
        catalog: loadCatalog(),
        design: Design(planId: plan.id),
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  const Spacer(),
                  SizedBox(
                    height: size.height * 0.4,
                    child: EditorPanel(controller: c, wide: size.width >= 720),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // An empty flat is furnished without a question.
      await tester.tap(find.text('افرشها لي'));
      await tester.pumpAndSettle();
      expect(find.text('فضّي الشقة كلها'), findsOneWidget);
      await tester.tap(find.text('عرسان اقتصادي'));
      await tester.pumpAndSettle();
      expect(find.text('عرسان اقتصادي'), findsNothing);
      final all = c.items.length;
      expect(all, greaterThan(30));

      // One room: asks before replacing, and leaving it be changes nothing.
      await tester.tap(find.text('افرشها لي'));
      await tester.pumpAndSettle();
      final kitchen = plan.roomById('kitchen')!;
      final sheet = find.byType(BottomSheet);
      final chip = find.descendant(of: sheet, matching: find.text(kitchen.nameAr));
      await tester.scrollUntilVisible(
        chip,
        60,
        scrollable: find.descendant(of: sheet, matching: find.byType(Scrollable)).first,
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text('فضّي ${kitchen.nameAr}'), findsOneWidget);
      await tester.tap(find.text('مودرن'));
      await tester.pumpAndSettle();
      expect(find.text('نبدّل العفش الموجود؟'), findsOneWidget);
      await tester.tap(find.text('سيبها زي ما هي'));
      await tester.pumpAndSettle();
      expect(c.presentIn(kitchen), isNot(contains('hood_60')));
      await tester.tap(find.text('مودرن'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('بدّل'));
      await tester.pumpAndSettle();
      expect(c.presentIn(kitchen), contains('hood_60'));
      expect(find.text('مودرن'), findsNothing);

      // Emptying the room is one tap, and undo brings it back.
      await tester.tap(find.text('افرشها لي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('فضّي ${kitchen.nameAr}'));
      await tester.pumpAndSettle();
      expect(c.countIn(kitchen.id), 0);
      c.undo();
      expect(c.presentIn(kitchen), contains('hood_60'));
    });
  }
}
