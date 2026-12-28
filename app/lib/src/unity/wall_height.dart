import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A button that opens a slider for how high the walls stand in the view from
/// above: low to see over them, full to hang things on them.
class WallHeightControl extends StatefulWidget {
  const WallHeightControl({super.key, required this.value, required this.ceiling, required this.onChanged});

  final double value, ceiling;
  final ValueChanged<double> onChanged;

  @override
  State<WallHeightControl> createState() => _WallHeightControlState();
}

class _WallHeightControlState extends State<WallHeightControl> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final presets = [
      ('واطية', 30.0),
      ('نص', (widget.ceiling / 2).roundToDouble()),
      ('تلات تربع', (widget.ceiling * 0.75).roundToDouble()),
      ('كاملة', widget.ceiling),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: _open ? AppColors.primary : AppColors.card,
          shape: const StadiumBorder(side: BorderSide(color: AppColors.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.height, size: 20, color: _open ? Colors.white : AppColors.primary),
                  const SizedBox(width: 4),
                  Text('الحيطان', style: TextStyle(color: _open ? Colors.white : null)),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          Card(
            margin: const EdgeInsets.only(top: 6),
            color: AppColors.card,
            child: SizedBox(
              width: 292,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ارتفاع الحيطان: ${widget.value.round()} سم',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Slider(
                      value: widget.value.clamp(5, widget.ceiling),
                      min: 5,
                      max: widget.ceiling,
                      onChanged: (v) => widget.onChanged((v / 5).round() * 5),
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final (name, cm) in presets)
                          ChoiceChip(
                            label: Text(name, style: const TextStyle(fontSize: 12)),
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                            selected: (widget.value - cm).abs() < 1,
                            onSelected: (_) => widget.onChanged(cm),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
