import 'package:material_ui/material_ui.dart';

/// The "Chalk" palette: a warm off-white ground, ink text and one orange
/// accent used sparingly (progress, active tab, personal bests).
abstract final class Chalk {
  static const Color ground = Color(0xFFF4F2EE);
  static const Color paper = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF111111);

  /// Secondary text; 6:1 on [ground].
  static const Color muted = Color(0xFF5E5A55);
  static const Color line = Color(0xFFD9D5CE);
  static const Color track = Color(0xFFE3DFD8);
  static const Color accent = Color(0xFFE8471C);

  /// Accent for small text, which needs more contrast than [accent].
  static const Color accentText = Color(0xFFB8360F);

  static const String display = 'BarlowCondensed';
  static const String body = 'Barlow';

  /// Condensed uppercase headings and numbers.
  static TextStyle headline(double size, {Color color = ink}) => TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 0.95,
    color: color,
  );

  /// Big timer and score digits.
  static TextStyle numerals(double size, {Color color = ink}) => TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 0.9,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Small uppercase section label.
  static const TextStyle label = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    letterSpacing: 1.5,
    color: muted,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: body,
    fontSize: 14,
    height: 1.3,
    color: muted,
  );
}

class AppTheme {
  static ThemeData get theme {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Chalk.ink,
      onPrimary: Chalk.paper,
      secondary: Chalk.accent,
      onSecondary: Chalk.paper,
      tertiary: Chalk.accent,
      onTertiary: Chalk.paper,
      error: Color(0xFFB3261E),
      onError: Chalk.paper,
      surface: Chalk.ground,
      onSurface: Chalk.ink,
      onSurfaceVariant: Chalk.muted,
      surfaceContainerLowest: Chalk.paper,
      surfaceContainerLow: Chalk.paper,
      surfaceContainer: Chalk.paper,
      surfaceContainerHigh: Chalk.paper,
      surfaceContainerHighest: Chalk.track,
      outline: Chalk.line,
      outlineVariant: Chalk.line,
      primaryContainer: Chalk.ink,
      onPrimaryContainer: Chalk.paper,
      secondaryContainer: Chalk.track,
      onSecondaryContainer: Chalk.ink,
      inverseSurface: Chalk.ink,
      onInverseSurface: Chalk.paper,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: Chalk.body,
      scaffoldBackgroundColor: Chalk.ground,
      splashFactory: InkRipple.splashFactory,
    );
    final text = base.textTheme.apply(
      bodyColor: Chalk.ink,
      displayColor: Chalk.ink,
    );
    const square = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(4)),
    );
    const buttonText = TextStyle(
      fontFamily: Chalk.body,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(4)),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: text.copyWith(
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 15),
      ),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: Chalk.ground,
        foregroundColor: Chalk.ink,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: Chalk.display,
          fontWeight: FontWeight.w800,
          fontSize: 26,
          color: Chalk.ink,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Chalk.line,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Chalk.ink,
          foregroundColor: Chalk.paper,
          disabledBackgroundColor: Chalk.track,
          minimumSize: const Size.fromHeight(56),
          textStyle: buttonText,
          shape: square,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Chalk.ink,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: Chalk.ink),
          textStyle: buttonText,
          shape: square,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Chalk.ink,
          textStyle: buttonText,
          shape: square,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: Chalk.ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Chalk.paper,
        labelStyle: const TextStyle(color: Chalk.muted),
        floatingLabelStyle: const TextStyle(color: Chalk.ink),
        hintStyle: const TextStyle(color: Chalk.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: inputBorder(Chalk.line),
        enabledBorder: inputBorder(Chalk.line),
        focusedBorder: inputBorder(Chalk.ink, 1.5),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Chalk.paper : Chalk.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Chalk.accent
              : Chalk.track,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Chalk.accent : Chalk.line,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Chalk.ink,
          selectedBackgroundColor: Chalk.ink,
          selectedForegroundColor: Chalk.paper,
          side: const BorderSide(color: Chalk.line),
          textStyle: const TextStyle(
            fontFamily: Chalk.body,
            fontWeight: FontWeight.w600,
          ),
          shape: square,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: Chalk.ink,
        side: const BorderSide(color: Chalk.line),
        labelStyle: const TextStyle(
          fontFamily: Chalk.body,
          fontWeight: FontWeight.w600,
          color: Chalk.ink,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: Chalk.body,
          fontWeight: FontWeight.w600,
          color: Chalk.paper,
        ),
        checkmarkColor: Chalk.paper,
        shape: const StadiumBorder(),
        showCheckmark: false,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: Chalk.ink,
        textColor: Chalk.ink,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Chalk.ground,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: Chalk.line,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Chalk.ground,
        surfaceTintColor: Colors.transparent,
        shape: square,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Chalk.ink,
        contentTextStyle: TextStyle(fontFamily: Chalk.body, color: Chalk.paper),
        behavior: SnackBarBehavior.floating,
        shape: square,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Chalk.accent,
        linearTrackColor: Chalk.track,
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: Chalk.ground,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: Chalk.ink,
        headerForegroundColor: Chalk.paper,
      ),
    );
  }
}
