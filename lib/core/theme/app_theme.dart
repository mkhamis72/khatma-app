import 'package:material_ui/material_ui.dart';

/// Calm green palette with high contrast and large touch targets,
/// tuned for older users.
abstract final class AppTheme {
  static const Color _seed = Color(0xFF1E6B4E);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
      contrastLevel: 0.5,
    );
    const minTap = Size(64, 64);
    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'NotoNaskhArabic',
      visualDensity: VisualDensity.comfortable,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: const AppBarTheme(centerTitle: true),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 14),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: minTap),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: minTap),
      ),
    );
  }
}
