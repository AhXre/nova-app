import 'package:material_ui/material_ui.dart';

abstract final class NovaColors {
  static const Color background = Color(0xFFF6F7FF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color mist = Color(0xFFE6E9FF);
  static const Color ink = Color(0xFF1B1F3B);
  static const Color muted = Color(0xFF5A6088);
  static const Color border = Color(0xFFDDE1FA);

  static const Color primary = Color(0xFF3F55D6);
  static const Color primaryPressed = Color(0xFF3244B0);
  static const Color secondary = Color(0xFF613ED3);
  static const Color secondaryContainer = Color(0xFFE7DEFF);
  static const Color onSecondaryContainer = Color(0xFF4B20BE);
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);
  static const Color inverseSurface = Color(0xFF2A2E4B);
  static const Color inverseOnSurface = Color(0xFFF0EFFF);

  static const Color stateIdle = Color(0xFF8A93B8);
  static const Color stateListening = Color(0xFF3B82F6);
  static const Color stateProcessing = Color(0xFF8B5CF6);
  static const Color stateExecuting = Color(0xFF4F46E5);
  static const Color stateResponding = Color(0xFF22A7D8);
  static const Color stateNotification = Color(0xFFF2994A);
  static const Color stateError = Color(0xFFEF5B7A);

  static const Color headerShadow = Color(0x0A000000);
  static const Color cardShadow = Color(0x143F55D6);
  static const Color buttonShadow = Color(0x2E3F55D6);

  static Color tint(Color color, [double opacity = 0.12]) {
    return color.withValues(alpha: opacity);
  }
}
