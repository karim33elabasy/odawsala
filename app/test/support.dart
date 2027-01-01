import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/catalog.dart';
import 'package:oda_w_sala/src/core/plan.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

const planPath = 'assets/plans/social_90_a.json';
ApartmentPlan loadPlan() => ApartmentPlan.fromJson('social_90_a', readJson(planPath));
Catalog loadCatalog() => Catalog.fromJson(readJson('assets/catalog/catalog.json'));

/// Like `pumpAndSettle`, but also lets pass what waits on futures made outside
/// the test's fake clock, as the store's first read is.
Future<void> settle(WidgetTester tester) async {
  for (var n = 0; n < 4; n++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }
}
