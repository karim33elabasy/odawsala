import 'dart:convert';

import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/floors.dart';
import 'package:oda_w_sala/src/editor/editor_controller.dart';
import 'package:oda_w_sala/src/unity/unity_link.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final plan = loadPlan();
  final catalog = loadCatalog();
  late List<Map<String, dynamic>> sent;
  late EditorController c;
  late UnityLink link;

  Iterable<Object?> types() => sent.map((m) => m['type']);

  setUp(() {
    sent = [];
    c = EditorController(
      plan: plan,
      catalog: catalog,
      design: Design(planId: plan.id),
    );
    link = UnityLink(c, (s) => sent.add(jsonDecode(s) as Map<String, dynamic>));
  });

  test('sends nothing but a ping until Unity is ready', () {
    c.add(catalog.find('sofa_3')!);
    expect(types(), ['ping']);
    sent.clear();
    link.onMessage('{"type":"ready"}');
    expect(types(), ['load', 'paint', 'floor', 'doors', 'put', 'select', 'walls', 'camera']);
    expect(sent.first['scene']['solids'], isNotEmpty);
    // The way out through the entrance is shut to walkers.
    final out = plan.openings.firstWhere((o) => o.id == 'D01').rect;
    expect(
      (sent.first['scene']['barriers'] as List).any((b) => b['x'] == out.cx && b['y'] == out.cy),
      isTrue,
    );
  });

  test('changes are sent as small updates', () {
    link.onMessage('{"type":"ready"}');
    c.add(catalog.find('nightstand')!);
    final id = c.selectedId!;
    sent.clear();

    link.onMessage(jsonEncode({'type': 'drag', 'id': id, 'x': 500, 'y': 1100}));
    expect(types(), ['move']);
    expect(sent.single['ok'], isTrue);

    sent.clear();
    link.onMessage(jsonEncode({'type': 'drag', 'id': id, 'x': 224, 'y': 730}));
    expect(sent.single['ok'], isFalse);

    sent.clear();
    link.onMessage('{"type":"drop"}');
    expect(sent.single['ok'], isTrue);
    expect(sent.single['y'], isNot(730));

    sent.clear();
    c.colorSelected(0xFF000000);
    expect(types(), ['put']);
    sent.clear();
    c.paintRoom('kitchen', 0xFF000000);
    expect(sent.single['rooms'], hasLength(1));
    sent.clear();
    c.removeSelected();
    expect(types(), ['remove', 'select']);
  });

  test('doors and floors follow, and standing at a door offers it', () {
    link.onMessage('{"type":"ready"}');
    sent.clear();
    link.onMessage('{"type":"near","id":"D05"}');
    expect(c.selectedDoor?.id, 'D05');
    expect(c.isOpen('D05'), isFalse);
    c.toggleDoor('D05');
    expect(types(), ['doors']);
    expect(sent.single['doors'], hasLength(1));
    expect(sent.single['doors'][0]['open'], isTrue);
    link.onMessage('{"type":"near","id":""}');
    expect(c.selectedDoor, isNull);

    sent.clear();
    c.layFloor('kitchen', const Floor(FloorKind.checker, 0xFFFFFFFF));
    expect(sent.single['rooms'], [
      {'room': 'kitchen', 'color': '#FFFFFF', 'finish': 'checker'},
    ]);
  });

  test('tapping a floor picks its room, and walking follows the walker', () {
    link.onMessage('{"type":"ready"}');
    link.onMessage('{"type":"tap","id":"","hit":true,"x":520,"y":1100}');
    expect(c.selectedRoomId, plan.roomAt(520, 1100)!.id);
    // Late news from a walk that has ended is ignored.
    link.onMessage('{"type":"at","x":150,"y":480,"lookX":150,"lookY":560}');
    expect(c.selectedRoomId, plan.roomAt(520, 1100)!.id);
    link.setCamera(CameraMode.walk);
    link.onMessage('{"type":"at","x":150,"y":480,"lookX":150,"lookY":560}');
    expect(c.selectedRoomId, 'kitchen');
    sent.clear();
    link.setWallHeight(200);
    expect(sent.single, {'type': 'walls', 'h': 200.0});
  });

  test('stops after dispose', () {
    link.onMessage('{"type":"ready"}');
    sent.clear();
    link.dispose();
    c.add(catalog.find('nightstand')!);
    expect(sent, isEmpty);
  });
}
