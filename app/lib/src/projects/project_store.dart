import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import 'project.dart';

/// Keeps the user's designs on the device. Each has a key of its own, so
/// saving one, which happens at every change, never rewrites the others.
class ProjectStore {
  static const String indexKey = 'projects.index';
  static const String migratedKey = 'projects.migrated';
  static const String _legacy = 'design.';

  static String keyOf(String id) => 'project.$id';

  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final math.Random _random = math.Random();

  /// The ids in storage, read once. Changed in place, then written.
  Future<List<String>>? _index;

  Future<List<String>> _ids() => _index ??= _prefs.getStringList(indexKey).then((l) => [...?l]);

  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${_random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0')}';

  /// All readable designs, the latest first. Ones that cannot be read are left
  /// out but stay in storage, so they can be recovered.
  ///
  /// The first call also takes over what was saved when there was one design
  /// per plan; [planNames] (plan id to name) names those.
  Future<List<Project>> list(Catalog catalog, {Map<String, String> planNames = const {}}) async {
    await _migrate(catalog, planNames);
    final out = <Project>[];
    for (final id in [...await _ids()]) {
      final text = await _prefs.getString(keyOf(id));
      if (text == null) continue;
      try {
        out.add(Project.fromJson(jsonDecode(text) as Map<String, dynamic>, catalog));
      } on Object catch (e) {
        debugPrint('Saved design $id is unreadable: $e');
      }
    }
    return out..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> save(Project p) async {
    final ids = await _ids();
    // Listed before the first wait after this, so two saves in a row list it once.
    final added = !ids.contains(p.id);
    if (added) ids.add(p.id);
    await _prefs.setString(keyOf(p.id), jsonEncode(p.toJson()));
    if (added) await _prefs.setStringList(indexKey, [...ids]);
  }

  Future<void> delete(String id) async {
    final ids = await _ids();
    if (ids.remove(id)) await _prefs.setStringList(indexKey, [...ids]);
    await _prefs.remove(keyOf(id));
  }

  /// The old keys are left as they are.
  Future<void> _migrate(Catalog catalog, Map<String, String> planNames) async {
    if (await _prefs.getBool(migratedKey) ?? false) return;
    for (final key in (await _prefs.getKeys()).toList()..sort()) {
      if (!key.startsWith(_legacy) || key.endsWith('.unreadable')) continue;
      final planId = key.substring(_legacy.length);
      // The same id every time, in case this is interrupted and runs again.
      final id = 'plan-$planId';
      if ((await _ids()).contains(id)) continue;
      try {
        final design = Design.fromJson(
          jsonDecode((await _prefs.getString(key))!) as Map<String, dynamic>,
          catalog,
        );
        await save(
          Project(id: id, name: planNames[planId] ?? 'تصميمي', design: design, updatedAt: DateTime.now()),
        );
      } on Object catch (e) {
        debugPrint('Old design for $planId is unreadable: $e');
      }
    }
    await _prefs.setBool(migratedKey, true);
  }
}
