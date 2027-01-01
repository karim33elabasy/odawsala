import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/catalog.dart';
import '../core/plan.dart';
import '../core/scene_builder.dart';

/// Everything the app ships with: the plans, what the index says of them, and
/// the furniture catalogue.
class Library {
  Library(this.summaries, Map<String, ApartmentPlan> plans, this.catalog) : _plans = plans;

  static Future<Map<String, dynamic>> _json(String asset) async =>
      jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>;

  static Future<Library> load() async {
    final summaries = [for (final c in parsePlanIndex(await _json('assets/plans/index.json'))) ...c.plans];
    return Library(summaries, {
      for (final p in summaries) p.id: ApartmentPlan.fromJson(p.id, await _json(p.asset)),
    }, Catalog.fromJson(await _json('assets/catalog/catalog.json')));
  }

  final List<PlanSummary> summaries;
  final Map<String, ApartmentPlan> _plans;
  final Catalog catalog;
  final Map<(String, PlanFlip), ApartmentScene> _scenes = {};

  late final Map<String, String> planNames = {for (final s in summaries) s.id: s.nameAr};

  /// The areas on offer, smallest first.
  late final List<int> areas = {for (final s in summaries) s.areaM2}.toList()..sort();

  bool has(String? planId) => _plans.containsKey(planId);
  PlanSummary summary(String planId) => summaries.firstWhere((s) => s.id == planId);

  /// The plans of [areaM2], the current model first.
  List<PlanSummary> ofArea(int areaM2) => [
    for (final old in const [false, true])
      for (final s in summaries)
        if (s.areaM2 == areaM2 && s.isOld == old) s,
  ];

  ApartmentPlan plan(String planId, [PlanFlip flip = PlanFlip.none]) => scene(planId, flip).plan;

  /// Built once for each orientation that is asked for.
  ApartmentScene scene(String planId, [PlanFlip flip = PlanFlip.none]) =>
      _scenes[(planId, flip)] ??= ApartmentScene.build(_plans[planId]!.flipped(flip));
}
