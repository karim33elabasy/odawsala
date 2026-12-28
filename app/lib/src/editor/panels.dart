import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../theme.dart';
import 'editor_controller.dart';
import 'furniture_painter.dart';

/// Furniture and wall colours, shown below the plan on phones and beside it on
/// tablets.
class EditorPanel extends StatelessWidget {
  const EditorPanel({super.key, required this.controller, required this.wide});

  final EditorController controller;
  final bool wide;

  @override
  Widget build(BuildContext context) => Material(
    color: FarshColors.card,
    child: DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            labelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'العفش', height: 42),
              Tab(text: 'ألوان الحيطان', height: 42),
            ],
          ),
          Expanded(
            child: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _FurnitureTab(controller: controller, wide: wide),
                _WallsTab(controller: controller),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _FurnitureTab extends StatefulWidget {
  const _FurnitureTab({required this.controller, required this.wide});

  final EditorController controller;
  final bool wide;

  @override
  State<_FurnitureTab> createState() => _FurnitureTabState();
}

class _FurnitureTabState extends State<_FurnitureTab> with AutomaticKeepAliveClientMixin {
  late String _category = widget.controller.catalog.categories.first.id;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final catalog = widget.controller.catalog;
    final types = catalog.inCategory(_category);
    Widget card(FurnitureType t) => _FurnitureCard(type: t, onTap: () => widget.controller.add(t));
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: catalog.categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final c = catalog.categories[i];
              return ChoiceChip(
                label: Text(c.nameAr),
                showCheckmark: false,
                selected: c.id == _category,
                onSelected: (_) => setState(() => _category = c.id),
              );
            },
          ),
        ),
        Expanded(
          child: widget.wide
              ? GridView.builder(
                  key: ValueKey(_category),
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 170,
                    mainAxisExtent: 158,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: types.length,
                  itemBuilder: (_, i) => card(types[i]),
                )
              : ListView.separated(
                  key: ValueKey(_category),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: types.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => SizedBox(width: 128, child: card(types[i])),
                ),
        ),
      ],
    );
  }
}

class _FurnitureCard extends StatelessWidget {
  const _FurnitureCard({required this.type, required this.onTap});

  final FurnitureType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: FarshColors.background,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(child: FurnitureThumb(type)),
            const SizedBox(height: 4),
            Text(
              type.nameAr,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w600),
            ),
            Text(
              // Isolated left-to-right, or Arabic layout would swap the two numbers.
              '\u2066${type.w.round()}×${type.d.round()}\u2069 سم',
              style: const TextStyle(fontSize: 11.5, height: 1.3, color: FarshColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WallsTab extends StatelessWidget {
  const _WallsTab({required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final selected = controller.selectedRoomId;
      final rooms = controller.plan.rooms.where((r) => r.furnishable).toList();
      return Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: [
                ChoiceChip(
                  label: const Text('الشقة كلها'),
                  showCheckmark: false,
                  selected: selected == null,
                  onSelected: (_) => controller.selectRoom(null),
                ),
                for (final r in rooms)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 6),
                    child: ChoiceChip(
                      label: Text(r.nameAr),
                      showCheckmark: false,
                      selected: selected == r.id,
                      onSelected: (_) => controller.selectRoom(r.id),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: SwatchGrid(
                colors: wallPalette,
                selected: selected == null ? null : controller.design.wallColor(selected),
                onPick: (c) =>
                    selected == null ? controller.paintAllRooms(c) : controller.paintRoom(selected, c),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class SwatchGrid extends StatelessWidget {
  const SwatchGrid({super.key, required this.colors, required this.selected, required this.onPick});

  final List<(String, int)> colors;
  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (name, argb) in colors)
        Semantics(
          button: true,
          selected: argb == selected,
          child: InkWell(
            onTap: () => onPick(argb),
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 68,
              child: Column(
                children: [
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: Color(argb),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: argb == selected ? FarshColors.accent : FarshColors.line,
                        width: argb == selected ? 3 : 1,
                      ),
                    ),
                  ),
                  Text(name, maxLines: 1, style: const TextStyle(fontSize: 11.5)),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Actions for the selected piece, floating over the plan or the 3D view.
class SelectionBar extends StatelessWidget {
  const SelectionBar({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final item = controller.selected;
    if (item == null || controller.dragging) return const SizedBox.shrink();
    return Material(
      color: FarshColors.primary,
      borderRadius: BorderRadius.circular(14),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                item.type.nameAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 6),
            _action(Icons.rotate_90_degrees_ccw, 'لف', controller.rotateSelected),
            _action(Icons.palette_outlined, 'اللون', () => _pickColor(context)),
            _action(Icons.copy_outlined, 'نسخة', controller.duplicateSelected),
            _action(Icons.delete_outline, 'شيل', controller.removeSelected),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) => IconButton(
    icon: Icon(icon, color: Colors.white),
    tooltip: label,
    onPressed: onTap,
  );

  void _pickColor(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ListenableBuilder(
          listenable: controller,
          builder: (_, _) => SwatchGrid(
            colors: furniturePalette,
            selected: controller.selected?.effectiveColor,
            onPick: controller.colorSelected,
          ),
        ),
      ),
    ),
  );
}
