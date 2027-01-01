import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oda_w_sala/src/core/design.dart';
import 'package:oda_w_sala/src/core/plan.dart';
import 'package:oda_w_sala/src/projects/project.dart';
import 'package:oda_w_sala/src/projects/project_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support.dart';

void main() {
  final catalog = loadCatalog();
  late SharedPreferencesAsync prefs;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    prefs = SharedPreferencesAsync();
  });

  Design design([double x = 100]) => Design(
    planId: 'social_90_a',
    flip: const PlanFlip(x: true),
    items: [PlacedItem(id: 'a', type: catalog.all.first, x: x, y: 100)],
  );

  Project project(String id, int day, {String name = 'شقتي'}) =>
      Project(id: id, name: name, unit: 7, design: design(), updatedAt: DateTime.utc(2026, 1, day, 10, 30));

  test('a project survives being written down', () {
    final p = project('p1', 3);
    final back = Project.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>, catalog);
    expect((back.id, back.name, back.unit, back.updatedAt), ('p1', 'شقتي', 7, p.updatedAt));
    expect(back.design.flip, const PlanFlip(x: true));
    expect(jsonEncode(back.toJson()), jsonEncode(p.toJson()));
    expect(p.toJson()['schema'], 'oda-w-sala-project/1');
    expect((p.toJson()['design'] as Map)['schema'], 'oda-w-sala-design/1');
    final renamed = p.copyWith(name: 'شقة ماما');
    expect((renamed.name, renamed.unit, renamed.id), ('شقة ماما', 7, 'p1'));
    expect(() => Project.fromJson({...p.toJson(), 'schema': 'x'}, catalog), throwsFormatException);
    expect(() => Project.fromJson({...p.toJson(), 'name': 3}, catalog), throwsFormatException);
  });

  test('designs are listed latest first, each under its own key', () async {
    final store = ProjectStore();
    expect(await store.list(catalog), isEmpty);
    await store.save(project('old', 1));
    await store.save(project('new', 9));
    await store.save(project('mid', 5));
    expect([for (final p in await store.list(catalog)) p.id], ['new', 'mid', 'old']);
    expect(await prefs.getStringList(ProjectStore.indexKey), ['old', 'new', 'mid']);
    expect(await prefs.getString(ProjectStore.keyOf('mid')), isNotNull);

    await store.save(project('old', 20, name: 'الجديد'));
    final listed = await ProjectStore().list(catalog);
    expect([for (final p in listed) p.id], ['old', 'new', 'mid']);
    expect(listed.first.name, 'الجديد');
    expect(await prefs.getStringList(ProjectStore.indexKey), hasLength(3));
  });

  test('saves fired one after another without waiting list a design once', () async {
    final store = ProjectStore();
    await Future.wait([for (var i = 1; i <= 5; i++) store.save(project('p', i))]);
    expect(await prefs.getStringList(ProjectStore.indexKey), ['p']);
    expect((await store.list(catalog)).single.updatedAt.day, 5);
  });

  test('a deleted design is gone for good', () async {
    final store = ProjectStore();
    await store.save(project('a', 1));
    await store.save(project('b', 2));
    await store.delete('a');
    await store.delete('never there');
    expect([for (final p in await ProjectStore().list(catalog)) p.id], ['b']);
    expect(await prefs.getString(ProjectStore.keyOf('a')), isNull);
  });

  test('what cannot be read is left out, and left alone', () async {
    final store = ProjectStore();
    await store.save(project('good', 1));
    await store.save(project('bad', 2));
    await prefs.setString(ProjectStore.keyOf('bad'), '{"schema": "oda-w-sala-project/9"}');
    await store.save(project('torn', 3));
    await prefs.setString(ProjectStore.keyOf('torn'), '{not json');
    expect([for (final p in await store.list(catalog)) p.id], ['good']);
    expect(await prefs.getString(ProjectStore.keyOf('torn')), '{not json');
    expect(await prefs.getStringList(ProjectStore.indexKey), ['good', 'bad', 'torn']);
  });

  test('ids do not repeat', () {
    final store = ProjectStore();
    expect({for (var i = 0; i < 500; i++) store.newId()}, hasLength(500));
  });

  test('the one design per plan of before becomes a project, once', () async {
    final old = jsonEncode(Design(planId: 'social_90_a', items: design(250).items).toJson());
    await prefs.setString('design.social_90_a', old);
    await prefs.setString('design.social_90_a.unreadable', 'junk');
    await prefs.setString('design.gone', 'junk');

    final store = ProjectStore();
    final listed = await store.list(catalog, planNames: {'social_90_a': 'نموذج أ'});
    expect(listed, hasLength(1));
    expect((listed.single.name, listed.single.unit), ('نموذج أ', null));
    expect(listed.single.design.flip, PlanFlip.none);
    expect(listed.single.design.items.single.x, 250);
    expect(await prefs.getString('design.social_90_a'), old);
    expect(await prefs.getBool(ProjectStore.migratedKey), isTrue);

    // Deleted by the user: the old key must not bring it back.
    await store.delete(listed.single.id);
    expect(await store.list(catalog), isEmpty);
    expect(await ProjectStore().list(catalog), isEmpty);
  });
}
