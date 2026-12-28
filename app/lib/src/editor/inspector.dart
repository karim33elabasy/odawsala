import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/design.dart';
import '../core/shapes.dart';
import '../theme.dart';
import 'color_picker.dart';
import 'editor_controller.dart';
import 'furniture_painter.dart';

/// Everything about the selected piece that can be changed.
class Inspector extends StatefulWidget {
  const Inspector({super.key, required this.controller});

  final EditorController controller;

  @override
  State<Inspector> createState() => _InspectorState();
}

class _InspectorState extends State<Inspector> {
  Finish? _surface;

  EditorController get _c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final item = _c.selected!;
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.type.nameAr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final (icon, label, onTap) in [
                  if (item.customised) (Icons.restart_alt, 'رجّع الأصلي', _c.resetSelected),
                  (Icons.rotate_90_degrees_ccw, 'لف', _c.rotateSelected),
                  (Icons.copy_outlined, 'نسخة', _c.duplicateSelected),
                  (Icons.delete_outline, 'شيل', _c.removeSelected),
                  (Icons.close, 'اقفل الخصائص', () => _c.inspect(false)),
                ])
                  IconButton(
                    icon: Icon(icon, size: 22),
                    tooltip: label,
                    visualDensity: VisualDensity.compact,
                    onPressed: onTap,
                  ),
              ],
            ),
          ),
          const TabBar(
            labelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'المقاس', height: 38),
              Tab(text: 'الشكل', height: 38),
              Tab(text: 'اللون والخامة', height: 38),
            ],
          ),
          Expanded(
            child: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [_sizes(item), _designs(item), _looks(item)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sizes(PlacedItem item) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 6),
    children: [
      for (final m in item.type.measures)
        _MeasureRow(
          key: ValueKey((item.id, m)),
          label: m.nameAr,
          value: item.type.measure(m),
          range: item.type.range(m, _c.plan.ceiling),
          onChanged: (v) => _c.resizeTo(m, v),
          onDone: _c.endResize,
        ),
      for (final o in item.type.optionList.where((o) => o.isLength))
        _MeasureRow(
          key: ValueKey((item.id, o.id)),
          label: o.nameAr,
          value: item.type.options[o.id]!,
          range: (o.lo, o.hi),
          onChanged: (v) => _c.stretchTo(o, v),
          onDone: _c.endResize,
        ),
      if (item.type.onTop)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Text(
            'القطعة دي بتقف لوحدها على أي ترابيزة أو رخامة تحطها فوقها.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ),
    ],
  );

  Widget _designs(PlacedItem item) => CustomScrollView(
    slivers: [
      SliverPadding(padding: const EdgeInsets.all(12), sliver: _designGrid(item)),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        sliver: SliverList.list(
          children: [
            for (final o in item.type.optionList.where((o) => !o.isLength))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _chips(o.nameAr, [
                  for (final (i, name) in o.choices.indexed)
                    (name, item.type.options[o.id] == o.first + i, () => _c.optionSelected(o, o.first + i)),
                ]),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _designGrid(PlacedItem item) => SliverGrid.builder(
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 130,
      mainAxisExtent: 118,
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
    ),
    itemCount: item.type.designs.length,
    itemBuilder: (_, i) {
      final design = item.type.designs[i];
      final chosen = design == item.type.design;
      return Semantics(
        selected: chosen,
        button: true,
        child: Material(
          color: AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: chosen ? AppColors.accent : AppColors.line, width: chosen ? 2.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _c.designSelected(design),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  Expanded(child: FurnitureThumb.of(item.copyWith(type: item.type.designed(design)))),
                  Text(
                    design.nameAr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _looks(PlacedItem item) {
    final type = item.type;
    final surfaces = [if (type.mainFinish != null) null, ...type.accents];
    final surface = surfaces.contains(_surface) ? _surface : surfaces.firstOrNull;
    final current = surface == null ? item.effectiveColor : item.accents[surface] ?? surface.argb;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (type.materials.isNotEmpty) ...[
          _chips('الخامة', [
            for (final f in type.materials)
              (f.nameAr, (item.material ?? type.materials.first) == f, () => _c.materialSelected(f)),
          ]),
          const SizedBox(height: 8),
        ],
        if (surfaces.length > 1) ...[
          _chips('لوّن', [
            for (final f in surfaces)
              (f?.nameAr ?? 'الأساسي', f == surface, () => setState(() => _surface = f)),
          ]),
          const SizedBox(height: 8),
        ],
        SwatchGrid(
          colors: furniturePalette,
          selected: current,
          onPick: (c) => surface == null && type.mainFinish != null
              ? _c.colorSelected(c)
              : _c.accentSelected(surface!, c),
        ),
      ],
    );
  }

  Widget _chips(String label, List<(String, bool, VoidCallback)> options) => Wrap(
    spacing: 6,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      for (final (name, chosen, pick) in options)
        ChoiceChip(
          label: Text(name),
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          selected: chosen,
          onSelected: (_) => pick(),
        ),
    ],
  );
}

/// A slider with step buttons; tapping the number lets the user type it.
class _MeasureRow extends StatelessWidget {
  const _MeasureRow({
    super.key,
    required this.label,
    required this.value,
    required this.range,
    required this.onChanged,
    required this.onDone,
  });

  final String label;
  final double value;
  final (double, double) range;
  final ValueChanged<double> onChanged;
  final VoidCallback onDone;

  double get _step => range.$2 - range.$1 < 40 ? 1 : 5;

  void _set(double v) {
    onChanged(v.clamp(range.$1, range.$2));
    onDone();
  }

  @override
  Widget build(BuildContext context) {
    final (lo, hi) = range;
    final steps = ((hi - lo) / _step).floor();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () async {
                  final typed = await showDialog<double>(
                    context: context,
                    builder: (_) => _TypeSize(label: label, value: value, range: range),
                  );
                  if (typed != null) _set(typed);
                },
                child: Text('${_number(value)} سم'),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                tooltip: 'قلل $label',
                visualDensity: VisualDensity.compact,
                onPressed: value > lo ? () => _set(value - _step) : null,
              ),
              Expanded(
                child: Slider(
                  value: value.clamp(lo, hi),
                  min: lo,
                  max: hi,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  // Steps from the lowest value, without tick marks.
                  onChanged: steps < 1
                      ? null
                      : (v) => onChanged((lo + ((v - lo) / _step).round() * _step).clamp(lo, hi)),
                  onChangeEnd: (_) => onDone(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: 'زوّد $label',
                visualDensity: VisualDensity.compact,
                onPressed: value < hi ? () => _set(value + _step) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _number(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

class _TypeSize extends StatefulWidget {
  const _TypeSize({required this.label, required this.value, required this.range});

  final String label;
  final double value;
  final (double, double) range;

  @override
  State<_TypeSize> createState() => _TypeSizeState();
}

class _TypeSizeState extends State<_TypeSize> {
  late final TextEditingController _text = TextEditingController(text: _number(widget.value));
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final v = double.tryParse(normaliseArabic(_text.text).replaceAll('٫', '.'));
    final (lo, hi) = widget.range;
    if (v == null || v < lo || v > hi) {
      setState(() => _error = 'من ${_number(lo)} لحد ${_number(hi)}');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.label),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        suffixText: 'سم',
        errorText: _error,
        helperText: 'من ${_number(widget.range.$1)} لحد ${_number(widget.range.$2)}',
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
      FilledButton(onPressed: _submit, child: const Text('تمام')),
    ],
  );
}
