import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const primary = Color(0xFF14524F);
  static const accent = Color(0xFFC2603A);
  static const background = Color(0xFFEDEFEA);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF1E2A2A);
  static const muted = Color(0xFF5C6A69);
  static const line = Color(0xFFD5DAD4);
  static const wall = Color(0xFF39403F);
  static const column = Color(0xFF7E5148);
  static const error = Color(0xFFC0342B);
}

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    secondary: AppColors.accent,
    surface: AppColors.card,
    error: AppColors.error,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
    ),
  );
}

/// Popular wall paint shades.
const List<(String, int)> wallPalette = [
  ('أوف وايت', 0xFFF2EDE3),
  ('أبيض', 0xFFFAFAF7),
  ('بيج', 0xFFE3D3B8),
  ('كافيه', 0xFFB79B7D),
  ('رمادي فاتح', 0xFFD3D6D6),
  ('رمادي', 0xFF9AA0A1),
  ('سيمون', 0xFFEDB99E),
  ('روز', 0xFFE7C3C5),
  ('موف', 0xFFC5B5D3),
  ('سماوي', 0xFFB3D2DE),
  ('بترولي', 0xFF2F6B72),
  ('زيتي', 0xFF7D8761),
  ('مينت', 0xFFBBD8C6),
  ('ليموني', 0xFFF1E2A0),
  ('مستردة', 0xFFD9A441),
  ('طوبي', 0xFFB4583C),
];

const List<(String, int)> furniturePalette = [
  ('أبيض', 0xFFF6F6F3),
  ('كريمي', 0xFFE3D8C7),
  ('بيج', 0xFFCDB899),
  ('رمادي', 0xFF8C9093),
  ('أسود', 0xFF2B2D30),
  ('بني فاتح', 0xFFA9794F),
  ('بني', 0xFF6E4A30),
  ('بني غامق', 0xFF46301F),
  ('نبيتي', 0xFF8E2F3C),
  ('طوبي', 0xFFB5613F),
  ('مستردة', 0xFFD09B36),
  ('زيتي', 0xFF6E7B5A),
  ('أخضر', 0xFF2F6650),
  ('بترولي', 0xFF2F6B72),
  ('أزرق', 0xFF3E5F8A),
  ('موف', 0xFF8472A0),
];

const List<(String, int)> floorPalette = [
  ('كريمي', 0xFFEDE3D1),
  ('بيج', 0xFFDDD2BF),
  ('أبيض', 0xFFF1EFEA),
  ('رمادي فاتح', 0xFFCBD0CF),
  ('رمادي', 0xFF9A9D9C),
  ('فحمي', 0xFF55585A),
  ('أرو فاتح', 0xFFD9BC93),
  ('أرو', 0xFFC79F72),
  ('جوز', 0xFF8E6340),
  ('ونجي', 0xFF5B3F2C),
  ('طوبي', 0xFFB4694C),
  ('زيتي', 0xFF8B9273),
  ('أزرق', 0xFF6F8DA3),
];
