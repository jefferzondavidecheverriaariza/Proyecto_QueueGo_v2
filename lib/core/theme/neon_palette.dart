import 'package:flutter/material.dart';

/// Paleta neón de QueueGo.
class Neon {
  Neon._();

  static const Color violet = Color(0xFF7B5CFF);
  static const Color cyan = Color(0xFF22E4FF);
  static const Color pink = Color(0xFFFF4FD8);
  static const Color lime = Color(0xFFB6FF3B);
  static const Color amber = Color(0xFFFFB02E);

  static const Color bgDark = Color(0xFF07061A);
  static const Color bgDark2 = Color(0xFF0F0A2C);
  static const Color surfaceDark = Color(0xFF15122B);
  static const Color bgLight = Color(0xFFF3F0FF);
  static const Color bgLight2 = Color(0xFFE4F6FF);

  /// Colores del aro que aparece al presionar.
  static const List<Color> ring = [violet, cyan, pink, violet];

  /// Degradado principal (azul violeta -> magenta), como el botón del login.
  static const LinearGradient brand = LinearGradient(
    colors: [Color(0xFF5A4BFF), Color(0xFFD94BFF)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const Color glowPink = Color(0xFFC04BFF);
  static const Color fieldDark = Color(0xFF14102E);
  static const Color fieldBorderDark = Color(0xFF2B2653);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
}
