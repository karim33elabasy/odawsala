import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'share_actions.dart';

/// The sheet behind the editor's share button: link, picture, file and list.
Future<void> showShareSheet(
  BuildContext context,
  ShareSubject subject, {
  ShareActions actions = const ShareActions(),
}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (_) => _ShareSheet(subject, actions, messenger),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet(this.subject, this.actions, this.messenger);

  final ShareSubject subject;
  final ShareActions actions;
  final ScaffoldMessengerState messenger;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  /// Title of the action that is running.
  String? _busy;
  bool _showList = false;

  /// Where the sheet is, for the iPad's popover.
  Rect? get _origin {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  Future<void> _run(String title, Future<String?> Function() action, {bool close = true}) async {
    if (_busy != null) return;
    setState(() => _busy = title);
    String? message;
    try {
      message = await action();
    } on Object catch (e) {
      debugPrint('Sharing failed: $e');
      message = 'حصلت مشكلة والمشاركة ما كملتش. جرّب تاني';
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (close) Navigator.of(context).pop();
    if (message != null) {
      widget.messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
    }
  }

  Widget _choice(IconData icon, String title, String about, VoidCallback onTap) => ListTile(
    leading: _busy == title
        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
        : Icon(icon, color: AppColors.primary),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(about, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
    enabled: _busy == null || _busy == title,
    onTap: onTap,
  );

  Widget _choices() {
    final s = widget.subject, a = widget.actions;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _choice(
          Icons.link,
          'ابعت لينك',
          'اللي يفتحه يلاقي الشقة بعفشها ويعدّل فيها',
          () => _run('ابعت لينك', () => a.link(s, origin: _origin)),
        ),
        _choice(
          Icons.image_outlined,
          'ابعت صورة',
          'المسقط بالعفش، للواتساب وجروبات الفيسبوك',
          () => _run('ابعت صورة', () => a.image(s, origin: _origin)),
        ),
        _choice(
          Icons.save_alt,
          'احفظ ملف',
          'نسخة عندك ترجع تفتحها أو تبعتها في أي وقت',
          () => _run('احفظ ملف', () => a.file(s)),
        ),
        _choice(
          Icons.receipt_long_outlined,
          'قايمة العفش',
          'كل قطعة بمقاسها، تاخدها معاك وإنت بتشتري',
          () => setState(() => _showList = true),
        ),
      ],
    );
  }

  Widget _list() {
    final s = widget.subject, a = widget.actions;
    final text = a.listText(s);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              icon: const BackButtonIcon(),
              tooltip: 'رجوع',
              onPressed: () => setState(() => _showList = false),
            ),
            const Expanded(
              child: Text('قايمة العفش', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: SelectableText(text, style: const TextStyle(height: 1.6)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('انسخ'),
                  onPressed: () => _run('انسخ', () => a.copyText(text, 'القايمة اتنسخت')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.send, size: 18),
                  label: const Text('ابعت'),
                  onPressed: () => _run('ابعت', () => a.list(s, origin: _origin)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _showList
            ? _list()
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsetsDirectional.only(start: 20, end: 20, bottom: 4),
                    child: Text('شارك تصميمك', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  Flexible(child: SingleChildScrollView(child: _choices())),
                ],
              ),
      ),
    ),
  );
}
