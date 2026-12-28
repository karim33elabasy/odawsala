import 'package:material_ui/material_ui.dart';

import 'src/home/home_screen.dart';
import 'src/theme.dart';

void main() => runApp(const FarshApp());

class FarshApp extends StatelessWidget {
  const FarshApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'فرش',
    debugShowCheckedModeBanner: false,
    theme: farshTheme(),
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const HomeScreen(),
  );
}
