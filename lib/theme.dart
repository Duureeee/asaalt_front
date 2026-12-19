import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Colours from the Figma style guide ("00 Style guide", UI kit v1).
class AppColors {
  /// Ignition #FF8A2A: the main action colour.
  static const accent = Color(0xFFFF8A2A);

  /// Text and icons drawn on top of [accent].
  static const onAccent = Color(0xFF160A02);
  static const accentSoft = Color(0xFF33210F);

  /// Raised controls on a card: secondary buttons, chips, keys.
  static const dark = Color(0xFF1C232C);
  static const darkSurface = Color(0xFF262E38);

  /// Night #0A0D12: the page background.
  static const background = Color(0xFF0A0D12);

  /// Surface #141A21: cards.
  static const card = Color(0xFF141A21);

  /// Thin outline around cards and controls.
  static const stroke = Color(0x14FFFFFF);
  static const text = Color(0xFFF3F6FA);

  /// Muted #8A96A6: secondary text.
  static const muted = Color(0xFF8A96A6);
  static const divider = Color(0xFF1F2731);

  /// Alarm #FF4D5E.
  static const red = Color(0xFFFF4D5E);
  static const redSoft = Color(0xFF3A161C);

  /// Warning #FFC24B.
  static const amber = Color(0xFFFFC24B);
  static const amberSoft = Color(0xFF3A2D12);

  /// Frost #7CC8FF: cold, temperature.
  static const blue = Color(0xFF7CC8FF);
  static const blueSoft = Color(0xFF15283A);

  /// Success #37D39A.
  static const green = Color(0xFF37D39A);
  static const greenSoft = Color(0xFF12302A);

  /// Avatar purple ("Б" in the design).
  static const violet = Color(0xFF7C5CFF);
}

/// The orange gradient of the primary buttons and the power button.
const kAccentGradient = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [Color(0xFFFF7A1F), Color(0xFFFFA24D)],
);

const kRadius = 18.0;
const kFast = Duration(milliseconds: 220);

/// Type scale from the style guide (Inter).
class AppText {
  static const display = TextStyle(
    fontSize: 36,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -0.5,
  );
  static const h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: -0.3,
  );
  static const h2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const h3 = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);
  static const body = TextStyle(fontSize: 15, fontWeight: FontWeight.w500);
  static const caption = TextStyle(fontSize: 13, color: AppColors.muted);

  /// Uppercase group label ("ДОЛОО ХОНОГИЙН ХУВААРЬ").
  static const label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
    color: AppColors.muted,
  );
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: Brightness.dark,
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      surface: AppColors.card,
      onSurface: AppColors.text,
      error: AppColors.red,
    ),
    scaffoldBackgroundColor: AppColors.background,
  );
  final textTheme = GoogleFonts.interTextTheme(base.textTheme)
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);
  return base.copyWith(
    textTheme: textTheme,
    primaryTextTheme: GoogleFonts.interTextTheme(base.primaryTextTheme),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    // Round dark back button, as on the sign-in and sharing screens.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const _RoundIcon(LucideIcons.chevronLeft),
      closeButtonIconBuilder: (_) => const _RoundIcon(LucideIcons.x),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: GoogleFonts.inter(
        color: AppColors.text,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.accent
            : AppColors.darkSurface,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.blue,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
      thumbColor: Colors.white,
      overlayColor: AppColors.blue.withValues(alpha: 0.16),
      trackHeight: 4,
      tickMarkShape: SliderTickMarkShape.noTickMark,
      showValueIndicator: ShowValueIndicator.never,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.35),
        disabledForegroundColor: AppColors.onAccent.withValues(alpha: 0.6),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.text,
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.dark,
        foregroundColor: AppColors.text,
        selectedBackgroundColor: AppColors.accentSoft,
        selectedForegroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.stroke),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.accent : null,
      ),
      checkColor: WidgetStateProperty.all(AppColors.onAccent),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.darkSurface,
      contentTextStyle: GoogleFonts.inter(color: AppColors.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.card,
      showDragHandle: true,
      dragHandleColor: AppColors.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.stroke),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.dark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      isDense: true,
      border: InputBorder.none,
    ),
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.card,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.stroke),
      ),
      child: Icon(icon, size: 18, color: AppColors.text),
    );
  }
}
