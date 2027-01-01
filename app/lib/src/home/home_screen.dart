import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import '../core/plan.dart';
import '../core/scene_builder.dart';
import '../editor/editor_controller.dart';
import '../editor/editor_screen.dart';
import '../editor/plan_canvas.dart';
import '../projects/project.dart';
import '../projects/project_store.dart';
import '../theme.dart';

Future<Map<String, dynamic>> _json(String asset) async =>
    jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>;

class _Library {
  _Library(this.categories, this.plans, this.catalog);

  final List<PlanCategory> categories;
  final Map<String, ApartmentPlan> plans;
  final Catalog catalog;

  static Future<_Library> load() async {
    final categories = parsePlanIndex(await _json('assets/plans/index.json'));
    return _Library(categories, {
      for (final c in categories)
        for (final p in c.plans) p.id: ApartmentPlan.fromJson(p.id, await _json(p.asset)),
    }, Catalog.fromJson(await _json('assets/catalog/catalog.json')));
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Future<_Library> _library = _Library.load();
  final ProjectStore _store = ProjectStore();

  /// Opens the latest design made of [p], or starts one.
  Future<void> _open(_Library lib, PlanSummary p, String title) async {
    final saved = await _store.list(
      lib.catalog,
      planNames: {
        for (final c in lib.categories)
          for (final s in c.plans) s.id: s.nameAr,
      },
    );
    var project =
        saved.where((s) => s.design.planId == p.id).firstOrNull ??
        Project(
          id: _store.newId(),
          name: p.nameAr,
          design: Design(planId: p.id),
          updatedAt: DateTime.now(),
        );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          title: title,
          controller: EditorController(
            plan: lib.plans[p.id]!.flipped(project.design.flip),
            catalog: lib.catalog,
            design: project.design,
            onSave: (d) => _store.save(project = project.copyWith(design: d, updatedAt: DateTime.now())),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder(
        future: _library,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('ملفات الشقق مش راضية تفتح\n${snap.error}'));
          final lib = snap.data;
          if (lib == null) return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'أوضة وصالة',
                style: TextStyle(
                  fontSize: 34,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const Text(
                'اختار شكل شقتك وابدأ الفرش',
                style: TextStyle(fontSize: 16, color: AppColors.muted),
              ),
              for (final c in lib.categories) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 10),
                  child: Text(c.nameAr, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (final p in c.plans)
                      _PlanCard(plan: lib.plans[p.id]!, summary: p, onTap: () => _open(lib, p, p.nameAr)),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              const Text(
                'المقاسات تقريبية ومش رسم رسمي. قيس شقتك قبل ما تشتري.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.summary, required this.onTap});

  final ApartmentPlan plan;
  final PlanSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(width: 104, height: 160, child: PlanThumb(ApartmentScene.build(plan))),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${summary.nameAr} · ${summary.areaM2} م²',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(summary.summaryAr, style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 10),
                    FilledButton(onPressed: onTap, child: const Text('ابدأ الفرش')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
