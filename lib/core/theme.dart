import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Tema aplikasi (terang / gelap) dibangun dari [Palette]. Padanan `Theme.Secondhand` di versi Kotlin.
ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme(
    brightness: b,
    primary: p.ink, onPrimary: p.white,
    primaryContainer: p.mist, onPrimaryContainer: p.ink,
    secondary: p.accent, onSecondary: p.white,
    secondaryContainer: p.volt, onSecondaryContainer: p.ink,
    tertiary: p.accent, onTertiary: p.white,
    error: p.danger, onError: p.white,
    surface: p.white, onSurface: p.ink, onSurfaceVariant: p.steel,
    surfaceContainerLowest: p.white, surfaceContainerLow: p.paper, surfaceContainer: p.paper,
    surfaceContainerHigh: p.white, surfaceContainerHighest: p.mist,
    outline: p.fog, outlineVariant: p.mist,
  );
  return _base(scheme, p, inputFill: p.white, inputStroke: p.fog, inputFocus: p.ink, hint: p.steel);
}

/// Layar pembuka (splash, onboarding, masuk, daftar, minat): selalu gelap, warna tetap `K`.
ThemeData buildStartTheme() {
  final p = Palette.light;
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: K.volt, onPrimary: K.ink, secondary: K.volt, onSecondary: K.ink,
    error: Color(0xFFF87171), onError: K.ink,
    surface: K.ink, onSurface: K.white, onSurfaceVariant: K.fog,
    surfaceContainerHigh: K.graphite, surfaceContainerHighest: K.graphite, surfaceContainer: K.graphite,
    outline: K.slate, outlineVariant: K.slate,
  );
  return _base(scheme, p, inputFill: K.graphite, inputStroke: K.slate, inputFocus: K.white, hint: K.steel,
      scaffold: K.ink, statusLight: false);
}

ThemeData _base(ColorScheme s, Palette p,
    {required Color inputFill, required Color inputStroke, required Color inputFocus, required Color hint,
    Color? scaffold, bool? statusLight}) {
  final dark = s.brightness == Brightness.dark;
  final lightBars = statusLight ?? !dark;
  OutlineInputBorder ob(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(R.input), borderSide: BorderSide(color: c, width: w));
  const pill = StadiumBorder();
  final inter = const TextStyle(fontFamily: 'Inter');

  return ThemeData(
    useMaterial3: true,
    colorScheme: s,
    fontFamily: 'Inter',
    extensions: [p],
    scaffoldBackgroundColor: scaffold ?? p.paper,
    canvasColor: scaffold ?? p.white,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: lightBars ? Brightness.dark : Brightness.light,
        statusBarBrightness: lightBars ? Brightness.light : Brightness.dark,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 50)),
        shape: const WidgetStatePropertyAll(pill),
        elevation: const WidgetStatePropertyAll(0),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 15)),
        backgroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? p.fog : s.primary),
        foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? p.steel : s.onPrimary),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 50)),
        shape: const WidgetStatePropertyAll(pill),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 15)),
        foregroundColor: WidgetStatePropertyAll(s.onSurface),
        side: WidgetStateProperty.resolveWith((st) => BorderSide(color: st.contains(WidgetState.disabled) ? p.mist : s.outline)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 14)),
        foregroundColor: WidgetStatePropertyAll(s.onSurface),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: ob(inputStroke),
      enabledBorder: ob(inputStroke),
      focusedBorder: ob(inputFocus, 2),
      errorBorder: ob(s.error),
      focusedErrorBorder: ob(s.error, 2),
      disabledBorder: ob(inputStroke.withValues(alpha: 0.5)),
      hintStyle: inter.copyWith(color: hint, fontSize: 15),
      labelStyle: inter.copyWith(color: hint, fontSize: 15),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((st) =>
          inter.copyWith(color: st.contains(WidgetState.error) ? s.error : (st.contains(WidgetState.focused) ? inputFocus : hint))),
      helperStyle: inter.copyWith(color: hint, fontSize: 12),
      errorStyle: inter.copyWith(color: s.error, fontSize: 12),
      prefixStyle: inter.copyWith(color: hint, fontSize: 15),
      counterStyle: inter.copyWith(color: hint, fontSize: 12),
    ),
    chipTheme: ChipThemeData(
      shape: StadiumBorder(side: BorderSide(color: s.outline)),
      backgroundColor: dark ? (scaffold != null ? K.graphite : p.white) : p.white,
      selectedColor: s.primary,
      labelStyle: inter.copyWith(fontWeight: FontWeight.w500, fontSize: 13, color: s.onSurface),
      secondaryLabelStyle: inter.copyWith(fontWeight: FontWeight.w500, fontSize: 13, color: s.onPrimary),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.card)),
      titleTextStyle: inter.copyWith(fontWeight: FontWeight.w600, fontSize: 20, color: s.onSurface),
      contentTextStyle: inter.copyWith(fontSize: 15, height: 1.45, color: scaffold != null ? K.fog : p.slate),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.white,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: p.white,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.ink,
      contentTextStyle: inter.copyWith(color: p.white, fontSize: 14),
      actionTextColor: p.volt,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.ink,
      unselectedLabelColor: p.steel,
      indicatorColor: p.ink,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Colors.transparent,
      labelStyle: inter.copyWith(fontWeight: FontWeight.w500, fontSize: 15),
      unselectedLabelStyle: inter.copyWith(fontWeight: FontWeight.w500, fontSize: 15),
      tabAlignment: TabAlignment.start,
      labelPadding: const EdgeInsets.symmetric(horizontal: 16),
      indicator: UnderlineTabIndicator(borderSide: BorderSide(color: p.ink, width: 2)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.white,
      surfaceTintColor: Colors.transparent,
      textStyle: inter.copyWith(fontSize: 15, color: p.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((st) =>
        st.contains(WidgetState.selected) ? (scaffold != null ? K.volt : p.accent) : p.steel)),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? s.primary : Colors.transparent),
      checkColor: WidgetStatePropertyAll(s.onPrimary),
      side: BorderSide(color: scaffold != null ? K.volt : p.steel, width: 2),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.white : p.steel),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? p.ink : p.mist),
      trackOutlineColor: WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.ink, linearTrackColor: p.mist, circularTrackColor: p.mist),
    sliderTheme: SliderThemeData(activeTrackColor: p.ink, inactiveTrackColor: p.mist, thumbColor: p.ink, overlayColor: p.ink.withValues(alpha: 0.1)),
    textSelectionTheme: TextSelectionThemeData(cursorColor: inputFocus, selectionHandleColor: inputFocus),
    dividerTheme: DividerThemeData(color: p.mist, thickness: 1, space: 1),
  );
}
