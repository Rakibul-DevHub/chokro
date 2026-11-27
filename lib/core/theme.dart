import 'package:flutter/material.dart';

class CBColors {
  static const green = Color(0xFF00C853);
  static const greenDark = Color(0xFF00A844);
  static const blue = Color(0xFF2979FF);
  static const blueDark = Color(0xFF1565C0);
  static const blueDeep = Color(0xFF0D47A1);
  static const pink = Color(0xFFE91E63);
  static const orange = Color(0xFFFF9100);
  static const red = Color(0xFFFF5252);
  static const bg = Color(0xFFF7F9FC);
  static const ink = Color(0xFF1A1A2E);
  static const muted = Color(0xFF888888);
  static const line = Color(0xFFF1F5F9);
  static const slate = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);

  static const greenGrad = LinearGradient(
    colors: [green, greenDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const blueGrad = LinearGradient(
    colors: [blue, blueDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const blueDeepGrad = LinearGradient(
    colors: [blueDeep, blueDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const splashGrad = LinearGradient(
    colors: [green, Color(0xFF00897B), blueDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class AppTheme {
  static ThemeData light = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: CBColors.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: CBColors.green),
  );
}