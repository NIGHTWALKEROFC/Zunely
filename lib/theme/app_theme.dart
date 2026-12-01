import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

ThemeData buildTheme(bool dark) {
  final bg = dark ? const Color(0xFF141210) : const Color(0xFFF5F0E6);
  final fg = dark ? const Color(0xFFF4EFE6) : const Color(0xFF1C1917);
  final card = dark ? const Color(0xFF1E1B18) : const Color(0xFFEBE4D5);
  final primary = dark ? const Color(0xFFE05A2B) : const Color(0xFFD1491D);
  final secondary = dark ? const Color(0xFF2A2520) : const Color(0xFFE2D9C8);
  final muted = dark ? const Color(0xFFA39B8F) : const Color(0xFF6B6359);
  final accent = dark ? const Color(0xFF302A24) : const Color(0xFFDCD2BE);
  final border = dark ? const Color(0x1AF4EFE6) : const Color(0x1F1C1917);
  final borderStrong = dark ? const Color(0x2EF4EFE6) : const Color(0x381C1917);
  final sidebar = dark ? const Color(0xFF110F0D) : const Color(0xFFEDE6D8);
  const onPrimary = Color(0xFFFFFAF5);

  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: primary,
    onPrimary: onPrimary,
    secondary: secondary,
    onSecondary: fg,
    error: const Color(0xFFC93B2B),
    onError: onPrimary,
    surface: card,
    onSurface: fg,
    onSurfaceVariant: muted,
    outline: borderStrong,
    outlineVariant: border,
    surfaceContainerHighest: accent,
    surfaceContainerHigh: secondary,
  );

  final base = ThemeData(brightness: scheme.brightness);
  final text = base.textTheme.apply(bodyColor: fg, displayColor: fg);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: text,
    dividerColor: border,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: sidebar,
      indicatorColor: accent,
      elevation: 0,
      height: 62,
      labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: secondary,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: primary)),
      hintStyle: TextStyle(color: muted),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: accent,
      contentTextStyle: TextStyle(color: fg),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final i = ThemeController._();

  ThemeMode mode = ThemeMode.dark;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    mode = ThemeMode.values[p.getInt('theme') ?? 2];
  }

  Future<void> set(ThemeMode m) async {
    mode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('theme', m.index);
  }
}
