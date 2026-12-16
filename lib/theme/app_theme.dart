import 'package:flutter/material.dart';

class AppTheme {
  static const primaryColor = Color(0xFF0F766E);
  static const secondaryColor = Color(0xFF14B8A6);
  static const darkBackground = Color(0xFF0E172A);
  static const lightBackground = Color(0xFFF5F8FC);
  static final lightTheme = build(false);
  static final darkTheme = build(true);

  static ThemeData build(bool dark) {
    final bg = dark ? darkBackground : lightBackground;
    final panel = dark ? const Color(0xFF1B2940) : Colors.white;
    final line = dark ? const Color(0xFF34465F) : const Color(0xFFDCE5EF);
    final colors = ColorScheme.fromSeed(seedColor: primaryColor,
      brightness: dark ? Brightness.dark : Brightness.light).copyWith(
      primary: dark ? const Color(0xFF71E3D0) : primaryColor,
      primaryContainer: dark ? const Color(0xFF124E50) : const Color(0xFFCCF6ED),
      onPrimaryContainer: dark ? const Color(0xFFD4FFF7) : const Color(0xFF084D46),
      surface: panel, surfaceContainerLow: panel, surfaceContainer: panel,
      surfaceContainerHighest: dark ? const Color(0xFF30415B) : const Color(0xFFE4ECF6),
      onSurfaceVariant: dark ? const Color(0xFFC0CEE3) : const Color(0xFF46576D),
      outlineVariant: line);
    final base = ThemeData(useMaterial3: true, colorScheme: colors);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarThemeData(backgroundColor: bg, foregroundColor: colors.onSurface,
        elevation: 0, scrolledUnderElevation: 0, centerTitle: false),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: panel,
        elevation: 0, indicatorColor: colors.primaryContainer),
      cardTheme: CardThemeData(color: panel, elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: line))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        minimumSize: const Size(48,48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 20)),
    );
  }
}

Color levelInk(BuildContext context, String level) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  switch (level) {
    case 'A1': return Color(dark ? 0xFF65E7B5 : 0xFF006346);
    case 'A2': return Color(dark ? 0xFF97C8FF : 0xFF154DAD);
    case 'B1': return Color(dark ? 0xFFFFBD75 : 0xFF924000);
    case 'B2': return Color(dark ? 0xFFD2B0FF : 0xFF6B28AD);
    default: return Theme.of(context).colorScheme.primary;
  }
}

Widget levelBadge(BuildContext context, String level) {
  final ink = levelInk(context,level);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(color: ink.withAlpha(30), borderRadius: BorderRadius.circular(11)),
    child: Text(level, style: TextStyle(color: ink, fontWeight: FontWeight.w800)));
}

Widget levelChip(BuildContext context, String label, bool selected, ValueChanged<bool> onSelected) {
  final ink = levelInk(context,label);
  return ChoiceChip(label: Text(label), selected: selected, onSelected: onSelected,
    showCheckmark: false, selectedColor: ink.withAlpha(38),
    backgroundColor: Theme.of(context).colorScheme.surface,
    labelStyle: TextStyle(color: ink,fontWeight: FontWeight.w700),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    side: BorderSide(color: selected ? ink : ink.withAlpha(70), width: selected ? 1.6 : 1));
}
