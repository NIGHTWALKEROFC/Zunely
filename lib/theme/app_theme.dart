import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const accents = <String, Color>{
  'Ember': Color(0xFFFF6B35),
  'Mint': Color(0xFF1FD6A4),
  'Violet': Color(0xFF8B5CF6),
  'Rose': Color(0xFFF43F5E),
  'Sky': Color(0xFF38BDF8),
  'Gold': Color(0xFFF5B301),
};

ThemeData buildTheme(bool dark, Color primary) {
  final bg = dark ? const Color(0xFF09090B) : const Color(0xFFF6F6F8);
  final fg = dark ? const Color(0xFFF5F5F7) : const Color(0xFF111114);
  final card = dark ? const Color(0xFF141417) : const Color(0xFFFFFFFF);
  final secondary = dark ? const Color(0xFF1C1C21) : const Color(0xFFECECF1);
  final muted = dark ? const Color(0xFF9A9AA6) : const Color(0xFF64646E);
  final accent = dark ? const Color(0xFF26262D) : const Color(0xFFE2E2E9);
  final border = dark ? const Color(0x14FFFFFF) : const Color(0x14000000);
  final borderStrong = dark ? const Color(0x29FFFFFF) : const Color(0x26000000);
  final bar = dark ? const Color(0xFF0D0D10) : const Color(0xFFFFFFFF);
  final onPrimary = primary.computeLuminance() > 0.45 ? const Color(0xFF111114) : const Color(0xFFFFFFFF);

  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: primary,
    onPrimary: onPrimary,
    secondary: secondary,
    onSecondary: fg,
    error: const Color(0xFFEF4444),
    onError: const Color(0xFFFFFFFF),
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
  final radius = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: text,
    dividerColor: border,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: fg, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bar,
      indicatorColor: primary.withOpacity(0.16),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected) ? fg : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? primary : muted),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: borderStrong),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: primary, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: secondary,
      selectedColor: primary,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 13),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: secondary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: primary, width: 1.4)),
      hintStyle: TextStyle(color: muted),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: primary,
      inactiveTrackColor: accent,
      thumbColor: primary,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? onPrimary : muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : accent),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? const Color(0xFF2A2A31) : const Color(0xFF1C1C21),
      contentTextStyle: const TextStyle(color: Color(0xFFF5F5F7), fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : secondary),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? onPrimary : fg),
        side: const WidgetStatePropertyAll(BorderSide.none),
      ),
    ),
  );
}

class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final i = ThemeController._();

  ThemeMode mode = ThemeMode.dark;
  int accentIndex = 0;

  Color get accent => accents.values.elementAt(accentIndex);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    mode = ThemeMode.values[p.getInt('theme') ?? 2];
    accentIndex = (p.getInt('accent') ?? 0).clamp(0, accents.length - 1);
  }

  Future<void> set(ThemeMode m) async {
    mode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('theme', m.index);
  }

  Future<void> setAccent(int i) async {
    accentIndex = i;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('accent', i);
  }
}
