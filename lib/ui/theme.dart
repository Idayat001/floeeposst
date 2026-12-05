import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: C.survey,
    brightness: Brightness.light,
  ).copyWith(
    primary: C.surveyDeep,
    onPrimary: C.surveyInk,
    surface: C.paper,
    onSurface: C.ink,
    secondary: C.ink,
    error: C.dusk,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: C.paper,
    fontFamily: T.family,
    textTheme: const TextTheme(
      displayLarge: T.display,
      titleLarge: T.title,
      titleMedium: T.heading,
      bodyLarge: T.body,
      bodyMedium: T.body,
      labelLarge: T.button,
      labelMedium: T.label,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: C.survey,
      selectionColor: Color(0x55E0662F),
      selectionHandleColor: C.survey,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(C.inkSoft.withValues(alpha: 0.5)),
      radius: const Radius.circular(4),
      thickness: WidgetStateProperty.all(4),
    ),
    focusColor: C.survey.withValues(alpha: 0.25),
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
