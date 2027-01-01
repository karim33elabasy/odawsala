import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/floors.dart';
import '../core/furnish.dart';
import '../theme.dart';
import 'color_picker.dart';
import 'editor_controller.dart';
import 'floor_painter.dart';
import 'furniture_painter.dart';
import 'inspector.dart';

/// Furniture, walls and floors, or the properties of the selected piece. Below
/// the plan on phones and beside it on tablets.
class EditorPanel extends StatelessWidget {
  const EditorPanel({super.key, required this.controller, required this.wide});

  final EditorController controller;
  final bool wide;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    child: ListenableBuilder(
      listenable: controller,
      // The lists stay alive underneath, so closing the properties returns to
      // the same place in them.
      builder: (context, lists) {
        final inspecting = controller.inspecting && controller.selected != null;
        return Stack(
          children: [
            Positioned.fill(
              child: Offstage(offstage: inspecting, child: lists),
            ),
            if (inspecting) Positioned.fill(child: Inspector(controller: controller)),
          ],
        );
      },
      child: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            const TabBar(
              labelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
              tabs: [
                Tab(text: 'العفش', height: 40),
                Tab(text: 'الحيطان', height: 40),
                Tab(text: 'الأرضيات', height: 40),
              ],
            ),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _FurnitureTab(controller: controller, wide: wide),
                  _WallsTab(controller: controller),
                  _FloorsTab(controller: controller),
                ],
              ),
            ),
          ],
        ),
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
  static const _suggested = 'suggested', _recent = 'recent';

  static const _icons = {
    _suggested: Icons.auto_awesome_outlined,
    _recent: Icons.history,
    'living': Icons.weekend_outlined,
    'tables': Icons.table_bar_outlined,
    'dining': Icons.table_restaurant_outlined,
    'bedroom': Icons.bed_outlined,
    'kids': Icons.child_care_outlined,
    'kitchen': Icons.countertops_outlined,
    'appliances': Icons.kitchen_outlined,
    'small': Icons.blender_outlined,
    'bathroom': Icons.bathtub_outlined,
    'rugs': Icons.grid_on_outlined,
    'decor': Icons.light_outlined,
  };

  final TextEditingController _query = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _category = _suggested;
  bool _searching = false;

  EditorController get _c => widget.controller;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(bool on) => setState(() {
    _searching = on;
    _query.clear();
    if (on) _focus.requestFocus();
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(listenable: _c, builder: (context, _) => _content());
  }

  Widget _content() {
    final catalog = _c.catalog;
    final roomId = _c.selectedRoomId;
    final room = roomId == null ? null : _c.plan.roomById(roomId);
    final typed = _searching && _query.text.trim().isNotEmpty;
    final types = typed
        ? catalog.search(_query.text)
        : switch (_category) {
            _suggested => catalog.suggest(room?.type, _c.presentIn(room)),
            _recent => _c.recent,
            _ => catalog.inCategory(_category),
          };
    final listKey = PageStorageKey('${typed ? 'search' : _category}/${room?.id}');
    return Column(
      children: [
        SizedBox(height: 48, child: _searching ? _searchField() : _categories(room?.nameAr)),
        Expanded(
          child: types.isEmpty
              ? const Center(
                  child: Text('مفيش حاجة بالاسم ده', style: TextStyle(color: AppColors.muted)),
                )
              : widget.wide
              ? GridView.builder(
                  key: listKey,
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 170,
                    mainAxisExtent: 158,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: types.length,
                  itemBuilder: (_, i) => _FurnitureCard(type: types[i], controller: _c),
                )
              : LayoutBuilder(
                  // One row scrolling sideways, or a grid once the panel is pulled up.
                  builder: (_, box) => GridView.builder(
                    key: listKey,
                    scrollDirection: box.maxHeight > 270 ? Axis.vertical : Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    gridDelegate: box.maxHeight > 270
                        ? const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 140,
                            mainAxisExtent: 146,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          )
                        : const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 1,
                            mainAxisExtent: 128,
                            mainAxisSpacing: 8,
                          ),
                    itemCount: types.length,
                    itemBuilder: (_, i) => _FurnitureCard(type: types[i], controller: _c),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _searchField() => Padding(
    padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _query,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'دوّر: كنبة، تلاجة، سجاد…',
              isDense: true,
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        IconButton(icon: const Icon(Icons.close), tooltip: 'اقفل البحث', onPressed: () => _search(false)),
      ],
    ),
  );

  Widget _categories(String? roomName) {
    final chips = [
      (_suggested, roomName == null ? 'مقترح ليك' : 'مناسب لـ $roomName'),
      if (_c.recent.isNotEmpty) (_recent, 'آخر حاجات'),
      for (final c in _c.catalog.categories) (c.id, c.nameAr),
    ];
    return Row(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 10),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            icon: const Icon(Icons.auto_fix_high, size: 18),
            label: const Text('افرشها لي', style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: () => showFurnishSheet(context, _c),
          ),
        ),
        IconButton(icon: const Icon(Icons.search), tooltip: 'دوّر', onPressed: () => _search(true)),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.only(end: 12, top: 4, bottom: 4),
            itemCount: chips.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final (id, name) = chips[i];
              return ChoiceChip(
                avatar: Icon(_icons[id], size: 18),
                label: Text(name),
                showCheckmark: false,
                selected: id == _category,
                onSelected: (_) => setState(() => _category = id),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Tap to have the piece placed, or hold and drag it to a spot on the plan.
class _FurnitureCard extends StatelessWidget {
  const _FurnitureCard({required this.type, required this.controller});

  final FurnitureType type;
  final EditorController controller;

  @override
  Widget build(BuildContext context) => LongPressDraggable<FurnitureType>(
    data: type,
    delay: const Duration(milliseconds: 250),
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: FractionalTranslation(
      translation: const Offset(-0.5, -0.8),
      child: SizedBox(width: 96, height: 84, child: Opacity(opacity: 0.9, child: FurnitureThumb(type))),
    ),
    child: Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => controller.add(type),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(child: FurnitureThumb(type)),
              const SizedBox(height: 2),
              Text(
                type.nameAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w600),
              ),
              Text(
                // Isolated left-to-right, or Arabic layout would swap the two numbers.
                '\u2066${type.w.round()}×${type.d.round()}\u2069 سم · ${type.designs.length} أشكال',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, height: 1.3, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Lets the user pick a ready style for the whole flat or the chosen room,
/// or empty it.
Future<void> showFurnishSheet(BuildContext context, EditorController controller) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      builder: (_) => _FurnishSheet(controller: controller),
    );

class _FurnishSheet extends StatelessWidget {
  const _FurnishSheet({required this.controller});

  final EditorController controller;

  static const _icons = {
    'newlyweds': Icons.favorite_outline,
    'modern': Icons.weekend_outlined,
    'classic': Icons.chair_outlined,
    'family': Icons.family_restroom_outlined,
  };

  /// Replacing what the user put there is worth one question; undo does the rest.
  Future<void> _apply(BuildContext context, FurnishStyle style) async {
    final roomId = controller.selectedRoomId;
    final room = roomId == null ? null : controller.plan.roomById(roomId);
    final count = controller.countIn(roomId);
    if (count > 0) {
      final where = room?.nameAr ?? 'الشقة';
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('نبدّل العفش الموجود؟'),
          content: Text(
            '$where فيها $count قطعة، هيتشالوا ويتحط مكانهم فرش «${style.nameAr}». '
            'لو غيّرت رأيك دوس رجوع.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('سيبها زي ما هي')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('بدّل')),
          ],
        ),
      );
      if (go != true) return;
    }
    if (!context.mounted) return;
    Navigator.pop(context);
    roomId == null ? controller.furnishAll(style) : controller.furnishRoom(roomId, style);
  }

  void _empty(BuildContext context) {
    final roomId = controller.selectedRoomId;
    Navigator.pop(context);
    roomId == null ? controller.clearAll() : controller.clearRoom(roomId);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final roomId = controller.selectedRoomId;
          final room = roomId == null ? null : controller.plan.roomById(roomId);
          final count = controller.countIn(roomId);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('افرشها لي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 2, 16, 6),
                child: Text(
                  'اختار ستايل وإحنا نرصّ العفش، وبعدها حرّك وغيّر اللي يعجبك',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
              _RoomChips(controller: controller),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  children: [
                    for (final style in furnishStyles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: Icon(_icons[style.id] ?? Icons.auto_fix_high, color: AppColors.primary),
                            title: Text(style.nameAr, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(style.descriptionAr),
                            trailing: const Icon(Icons.chevron_left),
                            onTap: () => _apply(context, style),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: TextButton.icon(
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(room == null ? 'فضّي الشقة كلها' : 'فضّي ${room.nameAr}'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  onPressed: count == 0 ? null : () => _empty(context),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// The room being painted or floored; none means the whole flat.
class _RoomChips extends StatelessWidget {
  const _RoomChips({required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      children: [
        for (final (id, name) in [
          (null, 'الشقة كلها'),
          for (final r in controller.plan.rooms)
            if (r.furnishable) (r.id, r.nameAr),
        ])
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: ChoiceChip(
              label: Text(name),
              showCheckmark: false,
              selected: controller.selectedRoomId == id,
              onSelected: (_) => controller.selectRoom(id),
            ),
          ),
      ],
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
      return Column(
        children: [
          _RoomChips(controller: controller),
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

class _FloorsTab extends StatelessWidget {
  const _FloorsTab({required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final roomId = controller.selectedRoomId;
      final room = roomId == null ? null : controller.plan.roomById(roomId);
      final rooms = controller.plan.rooms.where((r) => r.furnishable);
      final floors = {for (final r in rooms) controller.design.floorOf(r)};
      // For the whole flat only when every room has the same one.
      final current = room != null
          ? controller.design.floorOf(room)
          : (floors.length == 1 ? floors.single : null);
      return Column(
        children: [
          _RoomChips(controller: controller),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final kind in FloorKind.values)
                      _FloorTile(
                        kind: kind,
                        color: current?.kind == kind ? current!.color : kind.color,
                        chosen: current?.kind == kind,
                        onTap: () => controller.layFloor(roomId, Floor(kind, kind.color)),
                      ),
                  ],
                ),
                if (current != null) ...[
                  const Padding(
                    padding: EdgeInsets.only(top: 14, bottom: 8),
                    child: Text('لون الأرضية', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  SwatchGrid(
                    colors: floorPalette,
                    selected: current.color,
                    onPick: (c) => controller.layFloor(roomId, Floor(current.kind, c)),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _FloorTile extends StatelessWidget {
  const _FloorTile({required this.kind, required this.color, required this.chosen, required this.onTap});

  final FloorKind kind;
  final int color;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: chosen,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 96,
        child: Column(
          children: [
            Container(
              height: 56,
              width: 96,
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: chosen ? AppColors.accent : AppColors.line, width: chosen ? 3 : 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CustomPaint(painter: _FloorSample(kind, color)),
              ),
            ),
            Text(kind.nameAr, maxLines: 1, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    ),
  );
}

class _FloorSample extends CustomPainter {
  const _FloorSample(this.kind, this.color);

  final FloorKind kind;
  final int color;

  @override
  void paint(Canvas canvas, Size size) {
    const cm = 1.9; // Centimetres shown per pixel.
    canvas.scale(1 / cm);
    paintFloor(canvas, Offset.zero & size * cm, Floor(kind, color));
  }

  @override
  bool shouldRepaint(_FloorSample old) => old.kind != kind || old.color != color;
}

/// Actions for the selected piece or door, floating over the plan or the 3D view.
class SelectionBar extends StatelessWidget {
  const SelectionBar({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final item = controller.selected, door = controller.selectedDoor;
    if (controller.dragging) return const SizedBox.shrink();
    if (item != null) {
      // The properties panel carries the same actions.
      if (controller.inspecting) return const SizedBox.shrink();
      return _bar(item.type.nameAr, [
        (Icons.tune, 'الخصائص', () => controller.inspect(true)),
        (Icons.rotate_90_degrees_ccw, 'لف', controller.rotateSelected),
        (Icons.copy_outlined, 'نسخة', controller.duplicateSelected),
        (Icons.delete_outline, 'شيل', controller.removeSelected),
      ]);
    }
    if (door != null) {
      final open = controller.isOpen(door.id);
      return _bar(controller.doorName(door), [
        (
          open ? Icons.door_front_door_outlined : Icons.meeting_room_outlined,
          open ? 'اقفل الباب' : 'افتح الباب',
          () => controller.toggleDoor(door.id),
        ),
        if (!door.sliding) ...[
          (Icons.flip, 'انقل المفصلة الناحية التانية', controller.flipHinge),
          (Icons.swap_vert, 'خليه يفتح للناحية التانية', controller.flipSide),
        ],
      ]);
    }
    return const SizedBox.shrink();
  }

  Widget _bar(String title, List<(IconData, String, VoidCallback)> actions) => Material(
    color: AppColors.primary,
    borderRadius: BorderRadius.circular(14),
    elevation: 3,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 6),
          for (final (icon, label, onTap) in actions)
            IconButton(
              icon: Icon(icon, color: Colors.white),
              tooltip: label,
              onPressed: onTap,
            ),
        ],
      ),
    ),
  );
}
