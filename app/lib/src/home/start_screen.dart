import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/furnish_styles.dart';
import '../core/plan.dart';
import '../editor/plan_canvas.dart';
import '../theme.dart';
import 'library.dart';
import 'orientation_picker.dart';
import 'words.dart';

/// What the user chose for a new design.
class StartChoice {
  const StartChoice({required this.plan, required this.orientation, this.style});

  final PlanSummary plan;
  final FlatOrientation orientation;

  /// Null for an empty flat.
  final FurnishStyle? style;

  static const _area = 'start.area', _old = 'start.old', _unit = 'start.unit', _style = 'start.style';

  /// What was chosen last time, as far as [library] still has it; otherwise
  /// the biggest flat of the current model, furnished in the simplest style.
  static Future<StartChoice> remembered(Library library) async {
    final prefs = SharedPreferencesAsync();
    final area = await prefs.getInt(_area), old = await prefs.getBool(_old) ?? false;
    final unit = await prefs.getInt(_unit), style = await prefs.getString(_style);
    final plans = library.ofArea(library.areas.contains(area) ? area! : library.areas.last);
    final plan = plans.where((p) => p.isOld == old).firstOrNull ?? plans.first;
    return StartChoice(
      plan: plan,
      orientation: const FlatOrientation().numbered(unit, plan),
      style: style == '' ? null : FurnishStyle.byId(style ?? '') ?? furnishStyles.first,
    );
  }

  Future<void> remember() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setInt(_area, plan.areaM2);
    await prefs.setBool(_old, plan.isOld);
    orientation.unit == null ? await prefs.remove(_unit) : await prefs.setInt(_unit, orientation.unit!);
    await prefs.setString(_style, style?.id ?? '');
  }
}

/// One page that asks everything a new design needs: area, model, which flat
/// on the floor, and how to begin. Pops with a [StartChoice].
class StartScreen extends StatefulWidget {
  const StartScreen({super.key, required this.library, required this.initial});

  final Library library;
  final StartChoice initial;

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late PlanSummary _plan = widget.initial.plan;
  late FlatOrientation _flat = widget.initial.orientation;
  late FurnishStyle? _style = widget.initial.style;

  Library get _lib => widget.library;

  void _pick(PlanSummary plan) => setState(() {
    _plan = plan;
    // Every model may number its flats its own way.
    _flat = _flat.numbered(_flat.unit, plan);
  });

  void _area(int area) {
    final plans = _lib.ofArea(area);
    _pick(plans.where((p) => p.isOld == _plan.isOld).firstOrNull ?? plans.first);
  }

  static String _shape(PlanSummary p) => p.isOld ? 'الشكل القديم' : 'الشكل الجديد';

  /// How the reception of [p] looks, which is what tells the models apart.
  String? _reception(PlanSummary p) {
    final room = _lib.plan(p.id).rooms.where((r) => r.type == RoomType.reception).firstOrNull;
    if (room == null) return null;
    return room.outline.points.length > 4 ? 'على شكل حرف L' : 'مستطيل';
  }

  String? _tell(List<PlanSummary> plans) {
    if (plans.length != 2) return null;
    final a = _reception(plans[0]), b = _reception(plans[1]);
    if (a == null || b == null || a == b) return null;
    return 'مش عارف شقتك أنهي؟ بص على الرسبشن: في ${_shape(plans[0])} $a، وفي ${_shape(plans[1])} $b.';
  }

  Widget _title(int n, String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: AppColors.primary,
          child: Text(
            arNum(n),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );

  Widget _planCard(PlanSummary p) {
    final on = p.id == _plan.id;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: on ? AppColors.primary : AppColors.line, width: on ? 2.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _pick(p),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Column(
                children: [
                  SizedBox(
                    height: 124,
                    width: double.infinity,
                    child: PlanThumb(_lib.scene(p.id, _flat.flip)),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        on ? Icons.radio_button_checked : Icons.radio_button_off,
                        size: 18,
                        color: on ? AppColors.primary : AppColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _shape(p),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (p.approx)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBE9D9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'تقريبي',
                        style: TextStyle(fontSize: 12, color: Color(0xFF8A3F1D), fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _begin(FurnishStyle? style) {
    final on = style?.id == _style?.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: on ? AppColors.primary : AppColors.line, width: on ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          selected: on,
          onTap: () => setState(() => _style = style),
          leading: Icon(
            on ? Icons.radio_button_checked : Icons.radio_button_off,
            color: on ? AppColors.primary : AppColors.muted,
          ),
          title: Text(
            style?.nameAr ?? 'شقة فاضية',
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          subtitle: Text(
            style?.descriptionAr ?? 'أفرشها بنفسي قطعة قطعة',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plans = _lib.ofArea(_plan.areaM2);
    final tell = _tell(plans);
    return Scaffold(
      appBar: AppBar(title: const Text('تصميم جديد')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            // Not a lazy list: it is short, and everything on it is always there.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _title(1, 'مساحة الشقة'),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (final a in _lib.areas)
                        ButtonSegment(
                          value: a,
                          label: Text('${arNum(a)} متر', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                    ],
                    selected: {_plan.areaM2},
                    onSelectionChanged: (s) => _area(s.single),
                  ),
                  _title(2, 'شكل الشقة'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (n, p) in plans.indexed) ...[
                        if (n > 0) const SizedBox(width: 12),
                        _planCard(p),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(_plan.summaryAr, style: const TextStyle(fontSize: 13.5, height: 1.5)),
                  if (tell != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        tell,
                        style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
                      ),
                    ),
                  if (_plan.approx)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'النموذج ده تقريبي: مقاسات الأوض من المنشور عنها، لكن توزيعها مش من رسمة رسمية. '
                        'راجع المقاسات على شقتك.',
                        style: TextStyle(fontSize: 13, color: Color(0xFF8A3F1D), height: 1.5),
                      ),
                    ),
                  _title(3, 'شقتك أنهي واحدة في الدور؟'),
                  OrientationPicker(
                    library: _lib,
                    plan: _plan,
                    value: _flat,
                    onChanged: (v) => setState(() => _flat = v),
                  ),
                  _title(4, 'تبدأ إزاي؟'),
                  for (final s in furnishStyles) _begin(s),
                  _begin(null),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () =>
                      Navigator.of(context).pop(StartChoice(plan: _plan, orientation: _flat, style: _style)),
                  child: Text(
                    _style == null ? 'افتح الشقة' : 'افرشها وافتحها',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
