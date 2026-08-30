import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color pureBlack = Color(0xFF000000);
  static const Color accentRed = Color(0xFFFF073A); // Nothing OS red dot style
  static const Color glassWhite = Color(0x1AFFFFFF); // Frosted overlay
  static const Color glassBorder = Color(0x2BFFFFFF); // Frosted border
  static const Color surfaceDark = Color(0xFF121212);

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: accentRed,
      scaffoldBackgroundColor: pureBlack,
      cardColor: surfaceDark,
      colorScheme: const ColorScheme.dark(
        primary: accentRed,
        secondary: Color(0xFF00F0FF), // Neon cyan accent
        background: pureBlack,
        surface: surfaceDark,
        onBackground: Colors.white,
        onSurface: Colors.white,
      ),
      textTheme: GoogleFonts.outfitTextTheme(
        ThemeData.dark().textTheme.copyWith(
          titleLarge: GoogleFonts.outfit(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
          bodyLarge: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.normal,
            letterSpacing: 0.25,
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: pureBlack,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: accentRed,
        unselectedItemColor: Colors.grey,
        elevation: 0,
      ),
    );
  }
}
