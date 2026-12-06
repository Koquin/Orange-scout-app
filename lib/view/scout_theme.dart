import 'package:flutter/material.dart';

class ScoutColors {
  static const background = Color(0xFF302A36);
  static const surface = Color(0xFF443A4A);
  static const recessed = Color(0xFF242029);
  static const border = Color(0xFF62576A);
  static const muted = Color(0xFFD9CBDC);
  static const accent = Color(0xFFFF963F);
  static const onAccent = Color(0xFF2A1C16);
  static const selected = Color(0xFF594336);
  static const text = Color(0xFFF7EFF8);
}

ThemeData scoutTheme() {
  const fieldShape = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
    borderSide: BorderSide(color: ScoutColors.border),
  );
  final buttonStyle = FilledButton.styleFrom(
    backgroundColor: ScoutColors.accent,
    foregroundColor: ScoutColors.onAccent,
    disabledBackgroundColor: ScoutColors.surface,
    disabledForegroundColor: ScoutColors.muted.withValues(alpha: 0.6),
    minimumSize: const Size(0, 48),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
    ),
  );
  return ThemeData(
    fontFamily: 'Inter',
    colorScheme: const ColorScheme.dark(
      primary: ScoutColors.accent,
      onPrimary: ScoutColors.onAccent,
      surface: ScoutColors.surface,
      onSurface: ScoutColors.text,
      onSurfaceVariant: ScoutColors.muted,
      outline: ScoutColors.border,
      error: Color(0xFFFFB4AB),
    ),
    scaffoldBackgroundColor: ScoutColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: ScoutColors.background,
      foregroundColor: ScoutColors.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: ScoutColors.surface,
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
    inputDecorationTheme: const InputDecorationThemeData(
      filled: true,
      fillColor: ScoutColors.recessed,
      border: fieldShape,
      enabledBorder: fieldShape,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: ScoutColors.accent, width: 2),
      ),
    ),
  );
}

class JerseyBadge extends StatelessWidget {
  const JerseyBadge(this.number, {super.key});
  final String number;

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.center,
    width: 42,
    height: 42,
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: ScoutColors.accent,
      borderRadius: BorderRadius.circular(9),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        number,
        style: const TextStyle(
          color: ScoutColors.onAccent,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}
