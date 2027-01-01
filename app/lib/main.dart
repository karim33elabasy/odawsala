import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'src/home/home_screen.dart';
import 'src/projects/project_store.dart';
import 'src/share/design_import.dart';
import 'src/share/share_doc.dart';
import 'src/theme.dart';

void main() => runApp(const OdaWSalaApp());

class OdaWSalaApp extends StatefulWidget {
  const OdaWSalaApp({super.key, this.links});

  /// Where links to designs come from; the platform when null.
  final IncomingLinks? links;

  @override
  State<OdaWSalaApp> createState() => _OdaWSalaAppState();
}

class _OdaWSalaAppState extends State<OdaWSalaApp> {
  /// Links the browser hands over as routes while the page is open.
  final StreamController<Uri> _routed = StreamController();
  final ProjectStore _store = ProjectStore();
  late final IncomingLinks _links = widget.links ?? IncomingLinks(also: _routed.stream);

  @override
  void dispose() {
    _routed.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'أوضة وصالة',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    // Always the home screen: a page opened at `#/d/<payload>` is a design to
    // import, which the home screen gets from [IncomingLinks], not a route.
    onGenerateInitialRoutes: (_) => [
      MaterialPageRoute<void>(
        builder: (_) => HomeScreen(store: _store, links: _links),
      ),
    ],
    // The address changed while the page is open: hand the link over and
    // show nothing for it.
    onGenerateRoute: (settings) {
      _routed.add(Uri.parse('$shareBase/#${settings.name ?? ''}'));
      return PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const _Passing(),
      );
    },
  );
}

/// A route that leaves as soon as it has come.
class _Passing extends StatefulWidget {
  const _Passing();

  @override
  State<_Passing> createState() => _PassingState();
}

class _PassingState extends State<_Passing> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final route = ModalRoute.of(context);
      if (mounted && route != null) Navigator.of(context).removeRoute(route);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
