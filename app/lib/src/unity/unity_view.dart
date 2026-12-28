import 'package:flutter/foundation.dart';
import 'package:flutter_embed_unity/flutter_embed_unity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../editor/editor_controller.dart';
import '../theme.dart';
import 'unity_link.dart';
import 'wall_height.dart';

/// Whether this build contains the exported Unity project. Set with
/// `--dart-define=UNITY=true`; without it the native player is missing and
/// creating the view would crash.
const bool unityBundled = bool.fromEnvironment('UNITY');

bool get unityAvailable =>
    unityBundled &&
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

class Apartment3D extends StatefulWidget {
  const Apartment3D({super.key, required this.controller});

  final EditorController controller;

  @override
  State<Apartment3D> createState() => _Apartment3DState();
}

class _Apartment3DState extends State<Apartment3D> {
  UnityLink? _link;
  CameraMode _mode = CameraMode.orbit;
  double _wallCm = UnityLink.defaultWallCm;

  /// A way of looking, so it is kept for the app and not with the design.
  static const _wallKey = 'view.wall_cm';
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  void _setWalls(double cm) {
    setState(() => _wallCm = cm);
    _link?.setWallHeight(cm);
  }

  @override
  void initState() {
    super.initState();
    if (unityAvailable) {
      _link = UnityLink(widget.controller, (json) => sendToUnity('FlatBridge', 'Receive', json));
      _prefs.getDouble(_wallKey).then((cm) {
        if (cm != null && mounted) _setWalls(cm);
      });
    }
  }

  @override
  void dispose() {
    _link?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = _link;
    if (link == null) return const _Unity3DMissing();
    return Stack(
      children: [
        Positioned.fill(child: EmbedUnity(onMessageFromUnity: link.onMessage)),
        PositionedDirectional(
          top: 12,
          start: 12,
          child: SegmentedButton<CameraMode>(
            style: SegmentedButton.styleFrom(backgroundColor: AppColors.card),
            segments: const [
              ButtonSegment(value: CameraMode.orbit, label: Text('من فوق')),
              ButtonSegment(value: CameraMode.walk, label: Text('اتمشى جوه')),
            ],
            selected: {_mode},
            onSelectionChanged: (s) {
              setState(() => _mode = s.single);
              link.setCamera(_mode);
            },
          ),
        ),
        if (_mode == CameraMode.orbit)
          PositionedDirectional(
            top: 12,
            end: 12,
            child: WallHeightControl(
              value: _wallCm,
              ceiling: widget.controller.plan.ceiling,
              onChanged: (cm) {
                _setWalls(cm);
                _prefs.setDouble(_wallKey, cm);
              },
            ),
          ),
        if (_mode == CameraMode.walk)
          Positioned(left: 20, bottom: 76, child: _Joystick(onChanged: link.walk)),
      ],
    );
  }
}

class _Unity3DMissing extends StatelessWidget {
  const _Unity3DMissing();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.view_in_ar_outlined, size: 56, color: AppColors.primary),
          SizedBox(height: 16),
          Text(
            'العرض ثلاثي الأبعاد مش موجود في النسخة دي',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          SizedBox(height: 8),
          Text('كمّل الفرش على المسقط، وكل حاجة هتظهر زي ما هي في الـ 3D.', textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _Joystick extends StatefulWidget {
  const _Joystick({required this.onChanged});

  final void Function(double right, double forward) onChanged;

  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  static const double _size = 120, _knob = 48, _reach = (_size - _knob) / 2;
  Offset _at = Offset.zero;

  void _update(Offset local) {
    var v = local - const Offset(_size / 2, _size / 2);
    if (v.distance > _reach) v = v / v.distance * _reach;
    setState(() => _at = v);
    widget.onChanged(v.dx / _reach, -v.dy / _reach);
  }

  void _release() {
    setState(() => _at = Offset.zero);
    widget.onChanged(0, 0);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'عصاية المشي',
    child: GestureDetector(
      onPanStart: (d) => _update(d.localPosition),
      onPanUpdate: (d) => _update(d.localPosition),
      onPanEnd: (_) => _release(),
      onPanCancel: _release,
      child: Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: Color(0x66FFFFFF), shape: BoxShape.circle),
        child: Transform.translate(
          offset: _at,
          child: const SizedBox.square(
            dimension: _knob,
            child: DecoratedBox(
              decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    ),
  );
}
