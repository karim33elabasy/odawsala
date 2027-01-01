import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design.dart';
import '../core/orientation.dart';
import '../core/plan.dart';
import '../editor/plan_canvas.dart';
import '../theme.dart';
import 'library.dart';
import 'words.dart';

/// Which of the flats on a floor the user's is: its number if they gave one,
/// and how it is turned compared with the plan file.
class FlatOrientation {
  const FlatOrientation({this.unit, this.flip = PlanFlip.none});

  final int? unit;
  final PlanFlip flip;

  /// With the number [unit], turned the way [plan] says that flat is.
  FlatOrientation numbered(int? unit, PlanSummary plan) =>
      FlatOrientation(unit: unit, flip: unit == null ? flip : plan.flipForUnit(unit));

  FlatOrientation get mirrored => FlatOrientation(
    unit: unit,
    flip: PlanFlip(x: !flip.x, y: flip.y),
  );
}

/// Asks for the flat's number, shows what it means, and lets the user mirror
/// the flat by hand, because not every building is numbered the same way.
class OrientationPicker extends StatefulWidget {
  const OrientationPicker({
    super.key,
    required this.library,
    required this.plan,
    required this.value,
    required this.onChanged,
    this.design,
  });

  final Library library;
  final PlanSummary plan;
  final FlatOrientation value;
  final ValueChanged<FlatOrientation> onChanged;

  /// Shown in the little plan, mirrored along with it.
  final Design? design;

  @override
  State<OrientationPicker> createState() => _OrientationPickerState();
}

class _OrientationPickerState extends State<OrientationPicker> {
  late final TextEditingController _number = TextEditingController(
    text: widget.value.unit == null ? '' : '${widget.value.unit}',
  );
  bool _bad = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final n = parseNum(text);
    final unit = n != null && n >= 1 ? n : null;
    setState(() => _bad = text.trim().isNotEmpty && unit == null);
    widget.onChanged(widget.value.numbered(unit, widget.plan));
  }

  String? get _meaning {
    final unit = widget.value.unit;
    if (unit == null) return null;
    final like = widget.value.flip == widget.plan.flipForUnit(unit)
        ? (widget.value.flip.isNone ? 'شقتك زي الرسمة' : 'شقتك معكوسة عن الرسمة')
        : 'اتقلبت بإيدك';
    return '${floorNameAr(widget.plan.floorOfUnit(unit))} · $like';
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    final scene = widget.library.scene(widget.plan.id, v.flip);
    final cue = entranceCue(scene.plan);
    final design = widget.design?.flippedTo(v.flip, scene.plan);
    final meaning = _meaning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _number,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')),
            LengthLimitingTextInputFormatter(4),
          ],
          onChanged: _typed,
          decoration: InputDecoration(
            labelText: 'رقم الشقة (لو عارفه)',
            hintText: 'مثلًا 12',
            border: const OutlineInputBorder(),
            errorText: _bad ? 'اكتب الرقم من 1 وطالع' : null,
            helperText: meaning,
            helperMaxLines: 2,
            helperStyle: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 112,
              height: 140,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: PlanThumb(scene, design: design, entrance: true),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cue == null
                        ? 'قارن الرسمة بشقتك. لو معكوسة دوس «اقلب الشقة».'
                        : 'وإنت داخل من باب الشقة (البرتقالي في الرسمة) ${cue.room.nameAr} على إيدك '
                              '${cue.onRight ? 'اليمين' : 'الشمال'}. '
                              'لو عندك على ${cue.onRight ? 'الشمال' : 'اليمين'} دوس «اقلب الشقة».',
                    style: const TextStyle(fontSize: 13.5, height: 1.5),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'الترقيم بيختلف من عمارة للتانية، فاتأكد بعينك.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.flip, size: 18),
                    label: const Text('اقلب الشقة'),
                    onPressed: () => widget.onChanged(v.mirrored),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
