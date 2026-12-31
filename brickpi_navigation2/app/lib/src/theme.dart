import 'package:material_ui/material_ui.dart';

/// The look of the app: large, clearly labelled controls for use on a phone.
///
/// The font family is "Roboto", which in this app is Noto Sans JP (see
/// pubspec.yaml). Only the weights 400 and 700 are bundled, so titles and
/// buttons, which Material draws in 500, are set to 700 here.
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0));
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Roboto',
    // Desktop browsers would otherwise get smaller controls.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
  final text = base.textTheme;
  TextStyle? bold(TextStyle? s) => s?.copyWith(fontWeight: FontWeight.w700);
  final textTheme = text.copyWith(
    titleLarge: bold(text.titleLarge),
    titleMedium: bold(text.titleMedium),
    titleSmall: bold(text.titleSmall),
    labelLarge: bold(text.labelLarge),
    labelMedium: bold(text.labelMedium),
    bodyMedium: text.bodyMedium?.copyWith(fontSize: 14.5),
  );

  const buttonText = TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w700);
  const minButton = Size(64, 48);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 16);

  return base.copyWith(
    textTheme: textTheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      toolbarHeight: 52,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 20, color: scheme.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: minButton, padding: buttonPadding, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: minButton, padding: buttonPadding, textStyle: buttonText),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: minButton,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: buttonText,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(48, 48))),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dialogTheme: DialogThemeData(
      titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 19, color: scheme.onSurface),
      contentTextStyle: textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: buttonText,
      unselectedLabelStyle: buttonText.copyWith(fontWeight: FontWeight.w400),
    ),
    chipTheme: ChipThemeData(labelStyle: textTheme.bodyMedium),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
  );
}
