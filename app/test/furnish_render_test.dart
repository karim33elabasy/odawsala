// Draws every style on every plan variant, to look at rather than assert on:
//   FURNISH_PNG_DIR=/tmp/furnish flutter test test/furnish_render_test.dart
// Without the variable nothing is written and the test is skipped.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/furnish.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';
import 'package:oda_w_sala/src/editor/plan_canvas.dart';

import 'furnish_support.dart';
import 'support.dart';

void main() {
  final dir = Platform.environment['FURNISH_PNG_DIR'];
  final only = Platform.environment['FURNISH_ONLY'];

  testWidgets('pictures of every style', skip: dir == null, (tester) async {
    final font = FontLoader('Cairo')
      ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/Cairo.ttf').readAsBytesSync())));
    await tester.runAsync(font.load);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 1500);
    addTearDown(tester.view.reset);
    final catalog = loadCatalog();
    final key = GlobalKey();
    for (final plan in {
      ...planVariants(),
      ...indexedPlans(flips: const [PlanFlip.none]),
    }.entries) {
      for (final style in furnishStyles) {
        final name = '${style.id}_${plan.key.replaceAll(' ', '_')}';
        if (only != null && !name.contains(only)) continue;
        final design = furnish(plan.value, catalog, Design(planId: plan.value.id), style);
        final controller = EditorController(plan: plan.value, catalog: catalog, design: design);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(fontFamily: 'Cairo'),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: const Color(0xFFEDEFEA),
                  child: PlanCanvas(key: ValueKey(name), controller: controller),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        controller.dispose();
      }
    }
  });
}
