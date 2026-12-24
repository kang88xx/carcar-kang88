import 'package:flutter/material.dart';

/// The parking pillar of the launcher icon, as a palette: pillar-cream canvas,
/// white cards, navy ink, the pillar's blue for actions and the hazard stripe's
/// yellow as the one signal colour. The last parking location sits on a navy
/// sign so it reads first, like the lettering painted on a garage pillar.
/// Only Regular (400) and Bold (700) NotoSansKR ship, so styles use those two.
abstract final class Palette {
  static const canvas = Color(0xFFF5F3EC),
      ink = Color(0xFF142D50),
      accent = Color(0xFF2457CE),
      accentDeep = Color(0xFF173D9B),
      muted = Color(0xFF56627A),
      line = Color(0xFFE5E1D6),
      highlight = Color(0xFFDCE6FB),
      soft = Color(0xFFEFECE4),
      tint = Color(0xFFE7EEFC),
      tintDeep = Color(0xFFC9D9F8),
      info = Color(0xFFEEF3FD),
      signal = Color(0xFFFFCB47),
      // Supporting text on the navy sign: 8.3:1 on ink.
      onInkMuted = Color(
        0xFFC3CEE2,
      ),
      rose = Color(0xFFFFEDE7),
      roseInk = Color(0xFF95452D);
}

/// Width from which the shell shows the sidebar and dialogs open centered.
const wideLayoutBreakpoint = 760.0;

/// Headlines and tab labels keep scaling for accessibility but stop here so
/// Korean words do not break syllable by syllable on narrow phones.
const headlineMaxTextScale = 1.3;

const _pill = StadiumBorder();
const _button = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(18)),
);
const _chip = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(14)),
);
const _font = 'NotoSansKR';

/// A filled, rounded field. Its label floats inside the fill: with no outline
/// there is no line for a label to sit on, and one drawn across the edge of
/// the fill reads as a rendering fault.
class _FilledFieldBorder extends OutlineInputBorder {
  const _FilledFieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _FilledFieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => _FilledFieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  _FilledFieldBorder scale(double t) => _FilledFieldBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
  );

  // The focus animation moves between two of these. Left to the outline
  // border it would pass through a border that opens a gap for the label.
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is OutlineInputBorder
      ? _FilledFieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is OutlineInputBorder
      ? _FilledFieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        )
      : super.lerpTo(b, t);

  /// Always the whole outline: the label is inside the field.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}

/// Padding of a field that has no label, so it stands as tall as one with.
const labellessFieldPadding = EdgeInsets.symmetric(
  horizontal: 18,
  vertical: 17,
);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.accent,
    brightness: Brightness.light,
    primary: Palette.accent,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: Palette.ink,
    outline: Palette.line,
  );
  _FilledFieldBorder field([Color? color, double width = 1]) =>
      _FilledFieldBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: color == null
            ? BorderSide.none
            : BorderSide(color: color, width: width),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.canvas,
    fontFamily: _font,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.4,
        height: 1.25,
        color: Palette.ink,
      ),
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -.9,
        height: 1.3,
        color: Palette.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -.5,
        color: Palette.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -.3,
        color: Palette.ink,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.6, letterSpacing: -.3),
      bodyMedium: TextStyle(fontSize: 14, height: 1.6, letterSpacing: -.2),
      bodySmall: TextStyle(fontSize: 12, height: 1.5, color: Palette.muted),
      labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    dividerTheme: const DividerThemeData(color: Palette.line, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Palette.soft,
        disabledForegroundColor: Palette.muted,
        minimumSize: const Size(48, 56),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: _button,
        textStyle: const TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Palette.soft,
        foregroundColor: Palette.ink,
        disabledForegroundColor: Palette.muted,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: BorderSide.none,
        shape: _button,
        textStyle: const TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size(48, 44),
        shape: _button,
        textStyle: const TextStyle(
          fontFamily: _font,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: Palette.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.canvas,
      contentPadding: const EdgeInsets.fromLTRB(18, 9, 18, 11),
      hintStyle: const TextStyle(color: Palette.muted),
      labelStyle: const TextStyle(color: Palette.muted),
      floatingLabelStyle: const TextStyle(color: Palette.muted),
      border: field(),
      enabledBorder: field(),
      disabledBorder: field(),
      focusedBorder: field(Palette.accent, 2),
      errorBorder: field(Palette.roseInk),
      focusedErrorBorder: field(Palette.roseInk, 1.5),
    ),
    chipTheme: ChipThemeData(
      shape: _chip,
      side: BorderSide.none,
      color: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? Palette.ink : Palette.soft,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      labelStyle: const TextStyle(
        fontFamily: _font,
        color: Palette.ink,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: _font,
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Palette.highlight,
      indicatorShape: _pill,
      height: 72,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? Palette.accentDeep
              : Palette.muted,
          size: 22,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: _font,
          fontSize: 11,
          height: 1.2,
          letterSpacing: -.1,
          color: states.contains(WidgetState.selected)
              ? Palette.accentDeep
              : Palette.muted,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w400,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : Palette.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Palette.accent
            : Palette.soft,
      ),
      // An off switch stays visible on a white card.
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : const Color(0xFFCDC8BA),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: Palette.ink,
      textColor: Palette.ink,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: const TextStyle(
        fontFamily: _font,
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
        color: Palette.ink,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: _font,
        fontSize: 14,
        height: 1.65,
        color: Palette.ink,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Palette.accent,
      linearTrackColor: Palette.soft,
    ),
  );
}
