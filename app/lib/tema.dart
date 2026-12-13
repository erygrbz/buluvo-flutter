import "package:flutter/material.dart";

/// Buluvo renkleri — simgedeki mor-pembe gecise gore.
const Color blvMor = Color(0xFF9B51E0);
const Color blvPembe = Color(0xFFE052A0);
const Color blvLacivert = Color(0xFF2B1B4D);

const LinearGradient blvGecis = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [blvMor, blvPembe],
);

ThemeData blvTema() {
  final renk = ColorScheme.fromSeed(
    seedColor: blvMor,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: renk,
    scaffoldBackgroundColor: const Color(0xFFFAF7FC),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: blvLacivert,
      elevation: 0,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE6DDF2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE6DDF2)),
      ),
    ),
  );
}

/// Hata ve bilgi mesajlari icin tek bicim.
void blvBildir(BuildContext baglam, String mesaj, {bool hata = false}) {
  if (!baglam.mounted) return;
  ScaffoldMessenger.of(baglam).showSnackBar(
    SnackBar(
      content: Text(mesaj),
      backgroundColor: hata ? const Color(0xFFB3261E) : blvLacivert,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
