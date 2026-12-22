import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class C {
  static const ink = Color(0xFF2B2B3A);
  static const mute = Color(0xFF9A9AAE);
  static const indigo = Color(0xFF4B4FC4);
  static const orange = Color(0xFFF5921E);
  static const pink = Color(0xFFFF5D7A);
  static const green = Color(0xFF22A559);
  static const blue = Color(0xFF19B5F0);
  static const lav = Color(0xFFF1F0F8);
  static const field = Color(0xFFF6F5FB);
  static const purpleTop = Color(0xFF8D7BE8);
  static const purpleMid = Color(0xFFB9A9F2);
}

const softShadow = [
  BoxShadow(color: Color(0x24645AB4), blurRadius: 18, offset: Offset(0, 6)),
];

TextStyle t(double size, {FontWeight w = FontWeight.w600, Color color = C.ink}) =>
    GoogleFonts.nunito(fontSize: size, fontWeight: w, color: color);

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: C.indigo),
      scaffoldBackgroundColor: Colors.white,
      textTheme: GoogleFonts.nunitoTextTheme(),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: t(17, w: FontWeight.w800),
        contentTextStyle: t(13, color: C.ink),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: C.ink,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentTextStyle: t(13, w: FontWeight.w700, color: Colors.white),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: C.indigo,
          textStyle: t(13, w: FontWeight.w800),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: C.field,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFA89CF0), width: 1.5)),
      ),
    );
