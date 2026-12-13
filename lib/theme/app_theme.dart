import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const accents = <String, Color>{
  'Ember': Color(0xFFFF4D1C),
  'Mint': Color(0xFF1FD6A4),
  'Violet': Color(0xFF8B5CF6),
  'Rose': Color(0xFFF43F5E),
  'Sky': Color(0xFF38BDF8),
  'Gold': Color(0xFFF5B301),
};

class Sonic extends ThemeExtension<Sonic> {
  final Color hover;
  final Color dock;
  final Color like;
  final Color eq;
  final Color keycapEdge;
  final List<BoxShadow> deck;
  final List<BoxShadow> keycapRest;
  final List<BoxShadow> keycapPress;

  const Sonic({
    required this.hover,
    required this.dock,
    required this.like,
    required this.eq,
    required this.keycapEdge,
    required this.deck,
    required this.keycapRest,
    required this.keycapPress,
  });

  static Sonic of(BuildContext c) => Theme.of(c).extension<Sonic>()!;

  static const light = Sonic(
    hover: Color(0xFFECEAE3),
    dock: Color(0xD9FFFFFF),
    like: Color(0xFFFF2E63),
    eq: Color(0xFF10B981),
    keycapEdge: Color(0xFFD3D0C8),
    deck: [
      BoxShadow(color: Color(0x14141413), blurRadius: 32, offset: Offset(0, 12)),
      BoxShadow(color: Color(0x0A141413), blurRadius: 6, offset: Offset(0, 2)),
    ],
    keycapRest: [
      BoxShadow(color: Color(0xFFD3D0C8), offset: Offset(0, 3)),
      BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 5)),
    ],
    keycapPress: [
      BoxShadow(color: Color(0xFFD3D0C8), offset: Offset(0, 0)),
      BoxShadow(color: Color(0x1F000000), blurRadius: 2, offset: Offset(0, 1)),
    ],
  );

  static const dark = Sonic(
    hover: Color(0xFF202025),
    dock: Color(0xD9161619),
    like: Color(0xFFFF3366),
    eq: Color(0xFF34D399),
    keycapEdge: Color(0xFF050506),
    deck: [
      BoxShadow(color: Color(0x8C000000), blurRadius: 40, offset: Offset(0, 16)),
    ],
    keycapRest: [
      BoxShadow(color: Color(0xFF050506), offset: Offset(0, 3)),
      BoxShadow(color: Color(0x80000000), blurRadius: 16, offset: Offset(0, 6)),
    ],
    keycapPress: [
      BoxShadow(color: Color(0xFF050506), offset: Offset(0, 0)),
      BoxShadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1)),
    ],
  );

  @override
  Sonic copyWith() => this;

  @override
  Sonic lerp(ThemeExtension<Sonic>? other, double t) => t < 0.5 ? this : (other as Sonic? ?? this);
}

TextStyle monoStyle({double size = 12, Color? color, FontWeight weight = FontWeight.w500}) =>
    GoogleFonts.jetBrainsMono(
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

ThemeData buildTheme(bool dark, Color primary) {
  final bg = dark ? const Color(0xFF0D0D0F) : const Color(0xFFF5F4F0);
  final fg = dark ? const Color(0xFFF5F5F2) : const Color(0xFF141413);
  final card = dark ? const Color(0xFF161619) : const Color(0xFFFFFFFF);
  final secondary = dark ? const Color(0xFF1E1E22) : const Color(0xFFEBE9E2);
  final muted = dark ? const Color(0xFF9D9D96) : const Color(0xFF5E5D59);
  final accent = dark ? const Color(0xFF2A2A30) : const Color(0xFFDDDAD1);
  final border = dark ? const Color(0x14FFFFFF) : const Color(0x17141413);
  final borderStrong = dark ? const Color(0x29FFFFFF) : const Color(0x33141413);
  final onPrimary = primary.computeLuminance() > 0.45 ? const Color(0xFF141413) : const Color(0xFFFFFFFF);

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
  final jakarta = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(bodyColor: fg, displayColor: fg);
  final text = jakarta.copyWith(
    headlineLarge: jakarta.headlineLarge?.copyWith(letterSpacing: -0.9, fontWeight: FontWeight.w800),
    headlineMedium: jakarta.headlineMedium?.copyWith(letterSpacing: -0.9, fontWeight: FontWeight.w800),
    titleLarge: jakarta.titleLarge?.copyWith(letterSpacing: -0.6, fontWeight: FontWeight.w800),
    titleMedium: jakarta.titleMedium?.copyWith(letterSpacing: -0.3, fontWeight: FontWeight.w700),
  );
  final radius = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: text,
    extensions: [dark ? Sonic.dark : Sonic.light],
    dividerColor: border,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.plusJakartaSans(color: fg, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF111114) : const Color(0xFFFBFAF7),
      indicatorColor: primary.withOpacity(0.16),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => GoogleFonts.plusJakartaSans(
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        textStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: secondary,
      selectedColor: primary,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: GoogleFonts.plusJakartaSans(color: fg, fontWeight: FontWeight.w600, fontSize: 13),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: secondary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: primary, width: 1.4)),
      hintStyle: TextStyle(color: muted),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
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
      backgroundColor: dark ? const Color(0xFF2A2A31) : const Color(0xFF141413),
      contentTextStyle: GoogleFonts.plusJakartaSans(color: const Color(0xFFF5F5F2), fontWeight: FontWeight.w600),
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
