import 'package:material_ui/material_ui.dart';

import 'src/home/home_screen.dart';
import 'src/theme.dart';

void main() => runApp(const OdaWSalaApp());

class OdaWSalaApp extends StatelessWidget {
  const OdaWSalaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'أوضة وصالة',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const HomeScreen(),
  );
}
