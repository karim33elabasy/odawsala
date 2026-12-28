import 'dart:convert';
import 'dart:io';

import 'package:farsh/src/core/catalog.dart';
import 'package:farsh/src/core/plan.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

const planPath = 'assets/plans/social_90_a.json';
ApartmentPlan loadPlan() => ApartmentPlan.fromJson('social_90_a', readJson(planPath));
Catalog loadCatalog() => Catalog.fromJson(readJson('assets/catalog/catalog.json'));
