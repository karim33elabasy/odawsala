import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/catalog.dart';
import '../core/design.dart';

/// Keeps one design per plan on the device.
class DesignStore {
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  String _key(String planId) => 'design.$planId';

  Future<Design> load(String planId, Catalog catalog) async {
    final text = await _prefs.getString(_key(planId));
    if (text == null) return Design(planId: planId);
    try {
      return Design.fromJson(jsonDecode(text) as Map<String, dynamic>, catalog);
    } on Object catch (e) {
      // Keep the unreadable copy so it can be recovered instead of overwritten.
      debugPrint('Saved design for $planId is unreadable: $e');
      await _prefs.setString('${_key(planId)}.unreadable', text);
      return Design(planId: planId);
    }
  }

  Future<void> save(Design d) => _prefs.setString(_key(d.planId), jsonEncode(d.toJson()));
}
