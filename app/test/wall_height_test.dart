import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oda_w_sala/src/unity/wall_height.dart';

void main() {
  testWidgets('walls can be raised to the ceiling', (tester) async {
    var height = 120.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, set) =>
                WallHeightControl(value: height, ceiling: 270, onChanged: (v) => set(() => height = v)),
          ),
        ),
      ),
    );
    expect(find.byType(Slider), findsNothing);
    await tester.tap(find.text('الحيطان'));
    await tester.pump();
    await tester.tap(find.text('كاملة'));
    await tester.pump();
    expect(height, 270);
    expect(find.text('ارتفاع الحيطان: 270 سم'), findsOneWidget);
  });
}
