import 'dart:convert';

import 'package:oda_w_sala/src/core/design.dart';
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
    expect(types(), ['load', 'paint', 'put', 'select', 'camera']);
    expect(sent.first['scene']['solids'], isNotEmpty);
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

  test('stops after dispose', () {
    link.onMessage('{"type":"ready"}');
    sent.clear();
    link.dispose();
    c.add(catalog.find('nightstand')!);
    expect(sent, isEmpty);
  });
}
