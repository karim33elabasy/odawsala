import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Ready-made colours, and a last tile for mixing any other.
class SwatchGrid extends StatelessWidget {
  const SwatchGrid({super.key, required this.colors, required this.selected, required this.onPick});

  final List<(String, int)> colors;
  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final mixed = selected != null && colors.every((c) => c.$2 != selected) ? selected : null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (name, argb) in colors) _tile(name, argb, argb == selected, () => onPick(argb)),
        _tile('لون تاني', mixed, mixed != null, () async {
          final picked = await showDialog<int>(
            context: context,
            builder: (_) => _MixDialog(selected ?? colors.first.$2),
          );
          if (picked != null) onPick(picked);
        }),
      ],
    );
  }

  Widget _tile(String name, int? argb, bool chosen, VoidCallback onTap) => Semantics(
    button: true,
    selected: chosen,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 62,
        child: Column(
          children: [
            Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: argb == null ? null : Color(argb),
                gradient: argb == null
                    ? const SweepGradient(
                        colors: [
                          Color(0xFFD9655A),
                          Color(0xFFE0B84E),
                          Color(0xFF6FA86A),
                          Color(0xFF5B8FB9),
                          Color(0xFF9A78B5),
                          Color(0xFFD9655A),
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: chosen ? AppColors.accent : AppColors.line, width: chosen ? 3 : 1),
              ),
            ),
            Text(name, maxLines: 1, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    ),
  );
}

class _MixDialog extends StatefulWidget {
  const _MixDialog(this.initial);

  final int initial;

  @override
  State<_MixDialog> createState() => _MixDialogState();
}

class _MixDialogState extends State<_MixDialog> {
  late HSVColor _c = HSVColor.fromColor(Color(widget.initial));

  Widget _slider(String label, double value, double max, HSVColor Function(double) at) => Row(
    children: [
      SizedBox(width: 58, child: Text(label)),
      Expanded(
        child: Slider(
          value: value,
          max: max,
          activeColor: at(value).toColor(),
          onChanged: (v) => setState(() => _c = at(v)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('اعمل لونك'),
    scrollable: true,
    content: SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 64,
            decoration: BoxDecoration(
              color: _c.toColor(),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
          ),
          const SizedBox(height: 8),
          _slider('اللون', _c.hue, 360, _c.withHue),
          _slider('القوة', _c.saturation, 1, _c.withSaturation),
          _slider('الإضاءة', _c.value, 1, _c.withValue),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
      FilledButton(
        onPressed: () => Navigator.pop(context, _c.toColor().toARGB32()),
        child: const Text('تمام'),
      ),
    ],
  );
}
