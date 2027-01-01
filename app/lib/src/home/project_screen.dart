import 'package:material_ui/material_ui.dart';

import '../core/plan.dart';
import '../editor/editor_controller.dart';
import '../editor/editor_screen.dart';
import '../projects/project.dart';
import '../projects/project_store.dart';
import '../share/share_actions.dart';
import '../theme.dart';
import 'library.dart';
import 'orientation_picker.dart';

/// Asks for a design's name. Null when the user backs out or clears it.
Future<String?> askName(BuildContext context, String current, {String title = 'اسم التصميم'}) async {
  final name = await showDialog<String>(context: context, builder: (context) => _NameDialog(current, title));
  final trimmed = name?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.current, this.title);
  final String current, title;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.current)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.current.length);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 40,
      textInputAction: TextInputAction.done,
      onSubmitted: (v) => Navigator.of(context).pop(v),
      decoration: const InputDecoration(hintText: 'مثلًا: شقة العروسة'),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
      FilledButton(onPressed: () => Navigator.of(context).pop(_text.text), child: const Text('تمام')),
    ],
  );
}

/// The editor on one saved design. Every change is saved as it is made; the
/// flat's name, number and orientation can be changed from the title.
class ProjectScreen extends StatefulWidget {
  const ProjectScreen({
    super.key,
    required this.library,
    required this.store,
    required this.project,
    this.shareActions = const ShareActions(),
  });

  final Library library;
  final ProjectStore store;
  final Project project;
  final ShareActions shareActions;

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  late Project _project = widget.project;
  late EditorController _controller = _edit();

  /// Counts the times the flat was turned; each needs an editor of its own.
  int _turn = 0;

  PlanSummary get _summary => widget.library.summary(_project.design.planId);

  EditorController _edit() => EditorController(
    plan: widget.library.plan(_project.design.planId, _project.design.flip),
    catalog: widget.library.catalog,
    design: _project.design,
    onSave: (d) => _save(_project.copyWith(design: d)),
  );

  void _save(Project p) {
    _project = p.copyWith(updatedAt: DateTime.now());
    widget.store.save(_project);
  }

  Future<void> _rename() async {
    final name = await askName(context, _project.name);
    if (name == null || !mounted) return;
    setState(() => _save(_project.copyWith(name: name)));
  }

  Future<void> _orient() async {
    final before = FlatOrientation(unit: _project.unit, flip: _project.design.flip);
    final after = await showDialog<FlatOrientation>(
      context: context,
      builder: (context) {
        var value = before;
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('رقم الشقة واتجاهها'),
            scrollable: true,
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            content: SizedBox(
              width: 420,
              child: OrientationPicker(
                library: widget.library,
                plan: _summary,
                value: value,
                design: _controller.design,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.of(context).pop(value), child: const Text('تمام')),
            ],
          ),
        );
      },
    );
    if (after == null || !mounted) return;
    final design = _controller.design.flippedTo(after.flip, _controller.plan);
    // Not copyWith: the number may have been cleared.
    _save(
      Project(
        id: _project.id,
        name: _project.name,
        unit: after.unit,
        design: design,
        updatedAt: DateTime.now(),
      ),
    );
    if (after.flip == before.flip) return setState(() {});
    setState(() {
      // The old editor lets go of its controller when it leaves the tree.
      _controller = _edit();
      _turn++;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('الشقة اتقلبت والعفش اتنقل معاها')));
  }

  void _menu() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined, color: AppColors.primary),
            title: const Text('غيّر الاسم', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_project.name),
            onTap: () {
              Navigator.of(sheet).pop();
              _rename();
            },
          ),
          ListTile(
            leading: const Icon(Icons.flip, color: AppColors.primary),
            title: const Text('رقم الشقة واتجاهها', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('لو الرسمة معكوسة عن شقتك اقلبها من هنا'),
            onTap: () {
              Navigator.of(sheet).pop();
              _orient();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => EditorScreen(
    key: ValueKey(_turn),
    title: _project.name,
    designName: _project.name,
    unit: _project.unit,
    areaM2: _summary.areaM2,
    controller: _controller,
    onTitleTap: _menu,
    shareActions: widget.shareActions,
  );
}
