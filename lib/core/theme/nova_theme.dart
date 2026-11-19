import 'package:material_ui/material_ui.dart';

import 'nova_colors.dart';
import 'nova_typography.dart';

abstract final class NovaTheme {
  static ThemeData get light {
    const ColorScheme colorScheme = ColorScheme.light(
      primary: NovaColors.primary,
      onPrimary: Colors.white,
      primaryContainer: NovaColors.mist,
      onPrimaryContainer: NovaColors.ink,
      secondary: NovaColors.secondary,
      onSecondary: Colors.white,
      secondaryContainer: NovaColors.secondaryContainer,
      onSecondaryContainer: NovaColors.onSecondaryContainer,
      surface: NovaColors.surface,
      onSurface: NovaColors.ink,
      surfaceTint: NovaColors.primary,
      surfaceContainerHighest: NovaColors.mist,
      onSurfaceVariant: NovaColors.muted,
      outline: NovaColors.border,
      outlineVariant: NovaColors.border,
      error: NovaColors.error,
      onError: Colors.white,
      errorContainer: NovaColors.errorContainer,
      onErrorContainer: NovaColors.onErrorContainer,
      inverseSurface: NovaColors.inverseSurface,
      onInverseSurface: NovaColors.inverseOnSurface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: NovaTypography.family,
      textTheme: NovaTypography.textTheme,
      scaffoldBackgroundColor: NovaColors.background,
      splashFactory: InkRipple.splashFactory,
      dialogTheme: const DialogThemeData(backgroundColor: NovaColors.surface),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: NovaColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
