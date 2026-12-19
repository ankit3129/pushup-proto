import 'package:material_ui/material_ui.dart';

/// Palette for the player-card flow: cool chalk, ink, varsity cobalt, and a
/// single gold accent for Elo. The counter stays dark so the camera feed reads
/// clearly; the profile and update screens carry this identity.
const Color kChalk = Color(0xFFE9EFE6);
const Color kInk = Color(0xFF10201A);
const Color kInkSoft = Color(0xFF4C5F56);
const Color kCobalt = Color(0xFF1F44D6);
const Color kGold = Color(0xFFF2B233);
const Color kAlert = Color(0xFFC8372D);
const Color kRule = Color(0xFFB9C7BC);

/// Display face for headlines, usernames, and big numerals.
const String kDisplayFont = 'BarlowCondensed';

/// Body and UI face for labels, fields, and copy.
const String kBodyFont = 'Barlow';

/// Theme for the light "weigh-in" screens: sign-in, player card setup, edit,
/// and the update dialog.
ThemeData chalkTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: kCobalt,
        brightness: Brightness.light,
      ).copyWith(
        primary: kCobalt,
        onPrimary: Colors.white,
        surface: kChalk,
        onSurface: kInk,
        error: kAlert,
      );
  const rounded = BorderRadius.all(Radius.circular(14));
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: kChalk,
    fontFamily: kBodyFont,
    splashFactory: InkRipple.splashFactory,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: kCobalt,
      selectionColor: Color(0x331F44D6),
      selectionHandleColor: kCobalt,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xB8FFFFFF),
      labelStyle: const TextStyle(color: kInkSoft, fontWeight: FontWeight.w500),
      floatingLabelStyle: const TextStyle(
        color: kCobalt,
        fontWeight: FontWeight.w600,
      ),
      helperStyle: const TextStyle(
        color: kInkSoft,
        fontSize: 12.5,
        height: 1.3,
      ),
      errorStyle: const TextStyle(
        color: kAlert,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      prefixIconColor: kInkSoft,
      suffixStyle: const TextStyle(
        color: kInkSoft,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: const OutlineInputBorder(
        borderRadius: rounded,
        borderSide: BorderSide(color: kRule, width: 1.2),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: rounded,
        borderSide: BorderSide(color: kCobalt, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: rounded,
        borderSide: BorderSide(color: kAlert, width: 1.5),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: rounded,
        borderSide: BorderSide(color: kAlert, width: 2),
      ),
      disabledBorder: const OutlineInputBorder(
        borderRadius: rounded,
        borderSide: BorderSide(color: kRule, width: 1),
      ),
    ),
  );
}

/// Full-width primary button used on the chalk screens.
ButtonStyle chalkPrimaryButtonStyle() {
  return FilledButton.styleFrom(
    backgroundColor: kCobalt,
    foregroundColor: Colors.white,
    disabledBackgroundColor: kRule,
    disabledForegroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
    textStyle: const TextStyle(
      fontFamily: kBodyFont,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}
