import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../unity/unity_view.dart';
import 'editor_controller.dart';
import 'panels.dart';
import 'plan_canvas.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.title, required this.controller});

  final String title;

  /// Owned by this screen from here on.
  final EditorController controller;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  bool _show3D = false;

  /// Share of the height the panel takes on a phone; dragged by its handle.
  double _share = 0.36;

  EditorController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_showNotice);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _showNotice() {
    final text = _c.takeNotice();
    if (text == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
  }

  Widget _handle(double height) => Semantics(
    button: true,
    label: 'كبّر أو صغّر القايمة',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _share = _share > 0.45 ? 0.36 : 0.62),
      onVerticalDragUpdate: (d) => setState(() => _share = (_share - d.delta.dy / height).clamp(0.3, 0.7)),
      child: Container(
        height: 18,
        color: AppColors.card,
        alignment: Alignment.center,
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
        ),
      ),
    ),
  );

  /// Away from what it acts on: over the far half of the plan.
  Alignment _barSpot() {
    final y = _c.selected?.y ?? _c.selectedDoor?.rect.cy;
    final low = !_show3D && y != null && y < _c.plan.bounds.cy;
    return low ? Alignment.topCenter : Alignment.bottomCenter;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        ListenableBuilder(
          listenable: _c,
          builder: (_, _) => Row(
            children: [
              IconButton(
                icon: const Icon(Icons.undo),
                tooltip: 'رجوع خطوة',
                onPressed: _c.canUndo ? _c.undo : null,
              ),
              IconButton(
                icon: const Icon(Icons.redo),
                tooltip: 'إعادة',
                onPressed: _c.canRedo ? _c.redo : null,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: false, label: Text('2D')),
              ButtonSegment(value: true, label: Text('3D')),
            ],
            selected: {_show3D},
            onSelectionChanged: (s) => setState(() => _show3D = s.single),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 720 && box.maxWidth > box.maxHeight * 0.9;
          final stage = Stack(
            children: [
              Positioned.fill(
                child: _show3D ? Apartment3D(controller: _c) : PlanCanvas(controller: _c),
              ),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: _c,
                  builder: (_, bar) => Padding(
                    padding: const EdgeInsets.all(12),
                    child: Align(alignment: _barSpot(), child: bar),
                  ),
                  child: ListenableBuilder(
                    listenable: _c,
                    builder: (_, _) => SelectionBar(controller: _c),
                  ),
                ),
              ),
            ],
          );
          // Same tree in both layouts, so rotating a tablet keeps the 3D view.
          return Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            children: [
              Expanded(child: stage),
              if (wide)
                const VerticalDivider(width: 1, color: AppColors.line)
              else
                const Divider(height: 1, color: AppColors.line),
              if (!wide) _handle(box.maxHeight),
              ListenableBuilder(
                listenable: _c,
                // Properties need a little more room than the lists.
                builder: (_, panel) {
                  final share = _c.inspecting && _c.selected != null ? math.max(_share, 0.44) : _share;
                  return SizedBox(
                    width: wide ? 360 : null,
                    height: wide ? null : math.max(box.maxHeight * share, math.min(210, box.maxHeight * 0.5)),
                    child: panel,
                  );
                },
                child: EditorPanel(controller: _c, wide: wide || box.maxWidth >= 720),
              ),
            ],
          );
        },
      ),
    ),
  );
}
