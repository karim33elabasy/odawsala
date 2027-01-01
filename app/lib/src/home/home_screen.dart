import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design.dart';
import '../core/furnish.dart';
import '../editor/plan_canvas.dart';
import '../projects/project.dart';
import '../projects/project_store.dart';
import '../share/design_import.dart';
import '../share/share_actions.dart';
import '../share/share_doc.dart';
import '../share/share_image.dart';
import '../share/share_sheet.dart';
import '../theme.dart';
import 'library.dart';
import 'open_in_app.dart';
import 'project_screen.dart';
import 'start_screen.dart';
import 'words.dart';

/// Where the app opens: the user's designs, a quick way to start a new one,
/// and the way in for designs that arrive as a file or a link.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.store,
    this.links,
    this.pickFile = pickDesignFile,
    this.shareActions = const ShareActions(),
  });

  /// One for the whole app; made here when the app gives none.
  final ProjectStore? store;

  /// Null to listen to the platform.
  final IncomingLinks? links;
  final Future<SharedDesign?> Function() pickFile;
  final ShareActions shareActions;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ProjectStore _store = widget.store ?? ProjectStore();
  late final IncomingLinks _links = widget.links ?? IncomingLinks();
  late final Future<Library> _loading = Library.load();
  final List<StreamSubscription<void>> _listening = [];
  Library? _lib;
  List<Project>? _projects;

  @override
  void initState() {
    super.initState();
    _loading.then((lib) async {
      _lib = lib;
      await _reload();
      if (!mounted) return;
      _listening
        ..add(_links.problems.listen(_say))
        ..add(_links.later.listen((d) => _incoming(d, 'لينك')));
      final first = await _links.initial();
      if (first != null) _incoming(first, 'لينك');
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    for (final s in _listening) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final lib = _lib;
    if (lib == null) return;
    final all = await _store.list(lib.catalog, planNames: lib.planNames);
    if (mounted) setState(() => _projects = all);
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 5)));
  }

  Iterable<String> get _names => [for (final p in _projects ?? const <Project>[]) p.name];

  Future<void> _open(Project p) async {
    final lib = _lib!;
    if (!lib.has(p.design.planId)) {
      return _say('التصميم ده معمول على شقة مش موجودة في النسخة دي من التطبيق');
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ProjectScreen(library: lib, store: _store, project: p, shareActions: widget.shareActions),
      ),
    );
    await _reload();
  }

  // A new design ------------------------------------------------------------

  Future<void> _start() async {
    final lib = _lib!;
    final initial = await StartChoice.remembered(lib);
    if (!mounted) return;
    final choice = await Navigator.of(context).push(
      MaterialPageRoute<StartChoice>(
        builder: (_) => StartScreen(library: lib, initial: initial),
      ),
    );
    if (choice == null || !mounted) return;
    unawaited(choice.remember());
    final plan = choice.plan, flat = choice.orientation, style = choice.style;
    var design = Design(planId: plan.id, flip: flat.flip);
    if (style != null) {
      // Furnishing takes a moment; say so before the frame freezes.
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const PopScope(
            canPop: false,
            child: AlertDialog(
              content: Row(
                children: [
                  SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3)),
                  SizedBox(width: 20),
                  Expanded(child: Text('بنفرش الشقة…', style: TextStyle(fontSize: 16))),
                ],
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      try {
        design = furnish(lib.plan(plan.id, flat.flip), lib.catalog, design, style);
      } on Object catch (e) {
        // An empty flat is still a start.
        debugPrint('Furnishing failed: $e');
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    }
    final project = Project(
      id: _store.newId(),
      name: uniqueName('شقتي ${arNum(plan.areaM2)} متر', _names),
      unit: flat.unit,
      design: design,
      updatedAt: DateTime.now(),
    );
    await _store.save(project);
    if (mounted) await _open(project);
  }

  // Designs from outside ------------------------------------------------------

  Future<void> _pick() async {
    try {
      final doc = await widget.pickFile();
      if (doc != null) await _incoming(doc, 'ملف');
    } on FormatException catch (e) {
      _say(e.message);
    } on Object catch (e) {
      debugPrint('Picking a file failed: $e');
      _say('الملف مش راضي يتفتح. جرّب تاني');
    }
  }

  /// Shows what arrived and, if the user wants it, keeps it as a new design.
  Future<void> _incoming(SharedDesign doc, String from) async {
    final lib = _lib;
    if (lib == null || !mounted) return;
    if (!lib.has(doc.planId)) {
      return _say('التصميم ده معمول على شقة مش موجودة عندك. حدّث «$appNameAr» وجرّب تاني');
    }
    final Design design;
    try {
      design = doc.build(lib.catalog);
    } on FormatException catch (e) {
      debugPrint('Unreadable design: $e');
      return _say('التصميم ده باظ وهو بيتبعت. اطلب من صاحبه يبعته تاني');
    }
    final plan = lib.summary(design.planId);
    final name = doc.name.isEmpty ? 'تصميم ${plan.nameAr}' : doc.name;
    // Opening the same link twice must not make two of it.
    final same = jsonEncode(design.toJson());
    final have = (_projects ?? const <Project>[])
        .where((p) => p.name == name && p.unit == doc.unit && jsonEncode(p.design.toJson()) == same)
        .firstOrNull;
    final go = await showDialog<_Incoming>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تصميم من $from'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 170,
              width: 170,
              child: PlanThumb(lib.scene(design.planId, design.flip), design: design),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              [plan.nameAr, designCaption(design, unit: doc.unit)].where((s) => s.isNotEmpty).join(' · '),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            Text(
              have == null ? 'تفتحه وتعدّل فيه؟ هيتحفظ عندك نسخة.' : 'التصميم ده عندك قبل كده. تفتحه؟',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_Incoming.here),
                child: const Text('افتحه'),
              ),
            ),
            // A browser cannot tell whether the app is installed, so it only offers.
            if (kIsWeb)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(_Incoming.app),
                  child: const Text('افتح في التطبيق'),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('مش دلوقتي')),
            ),
          ],
        ),
        scrollable: true,
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      ),
    );
    if (go == null || !mounted) return;
    if (go == _Incoming.app) return openInApp(linkFor(doc, inApp: true));
    if (have != null) return _open(have);
    final project = Project(
      id: _store.newId(),
      name: uniqueName(name, _names),
      unit: doc.unit,
      design: design,
      updatedAt: DateTime.now(),
    );
    await _store.save(project);
    if (mounted) await _open(project);
  }

  // What can be done to a saved design --------------------------------------

  Future<void> _rename(Project p) async {
    final name = await askName(context, p.name);
    if (name == null || name == p.name) return;
    await _store.save(p.copyWith(name: name));
    await _reload();
  }

  Future<void> _duplicate(Project p) async {
    await _store.save(
      p.copyWith(id: _store.newId(), name: uniqueName('${p.name} (نسخة)', _names), updatedAt: DateTime.now()),
    );
    await _reload();
  }

  Future<void> _delete(Project p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تمسح التصميم؟'),
        content: Text('«${p.name}» هيتمسح من عندك ومش هيرجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('سيبه')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await _store.delete(p.id);
    await _reload();
  }

  void _share(Project p) {
    final lib = _lib!;
    if (!lib.has(p.design.planId)) return;
    showShareSheet(
      context,
      ShareSubject(
        plan: lib.plan(p.design.planId, p.design.flip),
        design: p.design,
        name: p.name,
        unit: p.unit,
        areaM2: lib.summary(p.design.planId).areaM2,
      ),
      actions: widget.shareActions,
    );
  }

  // The page ------------------------------------------------------------------

  Widget _card(Library lib, Project p, DateTime now) {
    final known = lib.has(p.design.planId);
    final about = [
      known ? lib.summary(p.design.planId).nameAr : 'شقة مش موجودة في النسخة دي',
      if (p.unit != null) 'شقة ${arNum(p.unit!)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(p),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 0, 10),
            child: Row(
              children: [
                Container(
                  width: 76,
                  height: 92,
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: known
                      ? PlanThumb(lib.scene(p.design.planId, p.design.flip), design: p.design)
                      : const Icon(Icons.help_outline, color: AppColors.muted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        about,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted, fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          p.design.items.isEmpty ? 'فاضية' : '${arNum(p.design.items.length)} قطعة',
                          agoAr(p.updatedAt, now),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<void Function(Project)>(
                  tooltip: 'اختيارات التصميم',
                  onSelected: (act) => act(p),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: _rename, child: const Text('غيّر الاسم')),
                    PopupMenuItem(value: _duplicate, child: const Text('اعمل نسخة')),
                    if (known) PopupMenuItem(value: _share, child: const Text('شارك')),
                    PopupMenuItem(
                      value: _delete,
                      child: const Text('امسح', style: TextStyle(color: AppColors.error)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty() => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16)),
    child: Column(
      children: [
        const Icon(Icons.chair_outlined, size: 44, color: AppColors.primary),
        const SizedBox(height: 8),
        const Text('لسه ما عملتش تصميم', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text(
          'اختار مساحة شقتك وشكلها، وفي دقيقة تلاقيها مفروشة قدامك تعدّل فيها براحتك.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, height: 1.5),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _start, child: const Text('يلا نبدأ')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder(
        future: _loading,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'ملفات الشقق مش راضية تفتح. اقفل التطبيق وافتحه تاني.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final lib = snap.data, projects = _projects;
          if (lib == null || projects == null) return const Center(child: CircularProgressIndicator());
          final now = DateTime.now();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                children: [
                  const Text(
                    appNameAr,
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  const Text(
                    'افرش شقتك في الإسكان الاجتماعي قبل ما تشتري حاجة',
                    style: TextStyle(fontSize: 15.5, color: AppColors.muted, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: _start,
                      icon: const Icon(Icons.add),
                      label: const Text(
                        'ابدأ تصميم جديد',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.folder_open, size: 20),
                    label: const Text('افتح ملف تصميم'),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 12, bottom: 10),
                    child: Text('تصميماتي', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  ),
                  if (projects.isEmpty) _empty(),
                  for (final p in projects) _card(lib, p, now),
                  const SizedBox(height: 20),
                  const Text(
                    'المقاسات تقريبية ومش رسم رسمي، فقيس شقتك قبل ما تشتري. '
                    'التطبيق غير تابع لصندوق الإسكان الاجتماعي.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.6),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

enum _Incoming { here, app }
