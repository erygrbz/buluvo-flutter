import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

/// Buluvo tasarim dili — koyu tema (uygulamanin kendi gorunumu).
const Color blvMor = Color(0xFFA855F7);      // mesaj dugmesi gecisi (ekrandaki gibi)
const Color blvOrta = Color(0xFFD83E9E);     // gecisin ortasi
const Color blvPembe = Color(0xFFF2549D);    // vurgu / aktif sekme
const Color blvLacivert = Color(0xFFFFFFFF); // ana metin (koyu zeminde beyaz)
const Color blvGri = Color(0xFFB5AEC6);      // ikincil metin
const Color blvSolukGri = Color(0xFF7E7794); // pasif ikon
const Color blvZemin = Color(0xFF0E0B16);    // sayfa arka plani
const Color blvYuzey = Color(0xFF1A1626);    // kart / alan yuzeyi
const Color blvCizgi = Color(0xFF2A2438);    // kenarlik
const Color blvKabuk = Color(0xFF1C1828);    // alt menu seridi

/// Ana marka gecisi (mesaj dugmesi)
const LinearGradient blvGecis = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [blvMor, blvOrta],
);

/// Yumusak ikincil gecis (kalp butonu gibi)
const LinearGradient blvGecisYumusak = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFF6BA8), Color(0xFFE03E9B)],
);

/// Koyu zeminde kullanilan golge
List<BoxShadow> blvGolge({double y = 10, double bulanik = 30}) => [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.45),
        offset: Offset(0, y),
        blurRadius: bulanik,
      ),
    ];

ThemeData blvTema() {
  final taban = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: blvPembe,
      primary: blvPembe,
      secondary: blvPembe,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: blvZemin,
  );

  return taban.copyWith(
    textTheme: GoogleFonts.plusJakartaSansTextTheme(taban.textTheme)
        .apply(bodyColor: blvLacivert, displayColor: blvLacivert),
    appBarTheme: AppBarTheme(
      backgroundColor: blvZemin,
      foregroundColor: blvLacivert,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.plusJakartaSans(
        color: blvLacivert,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: blvPembe,
        minimumSize: const Size.fromHeight(52),
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: blvLacivert,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: blvCizgi, width: 1.5),
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: blvGri,
        textStyle: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    cardTheme: CardThemeData(
      color: blvYuzey,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: blvCizgi),
      ),
    ),
    // Alt sayfalar ve diyaloglar her zaman koyu kalsin (M3 yuzey tonunu kapat).
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: blvYuzey,
      modalBackgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
          color: blvLacivert, fontSize: 18, fontWeight: FontWeight.w700),
      contentTextStyle: TextStyle(color: blvGri, fontSize: 14.5, height: 1.4),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: blvYuzey,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(color: blvLacivert),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: blvPembe,
      inactiveTrackColor: blvCizgi,
      thumbColor: blvPembe,
      overlayColor: blvPembe.withValues(alpha: 0.14),
      valueIndicatorColor: blvPembe,
      valueIndicatorTextStyle:
          const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      trackHeight: 4,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: blvYuzey,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      hintStyle: GoogleFonts.plusJakartaSans(color: blvSolukGri),
      labelStyle: GoogleFonts.plusJakartaSans(color: blvGri),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: blvCizgi),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: blvCizgi),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: blvPembe, width: 1.6),
      ),
    ),
  );
}

/// Marka isareti: gecisli kare icinde kalp + BULU/VO yazisi.
class BlvLogo extends StatelessWidget {
  final double boyut;
  final bool yaziVar;
  const BlvLogo({super.key, this.boyut = 34, this.yaziVar = true});

  @override
  Widget build(BuildContext baglam) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: boyut,
          height: boyut,
          decoration: BoxDecoration(
            gradient: blvGecisYumusak,
            borderRadius: BorderRadius.circular(boyut * 0.33),
          ),
          child: Icon(Icons.favorite, color: Colors.white, size: boyut * 0.55),
        ),
        if (yaziVar) ...[
          SizedBox(width: boyut * 0.3),
          Text.rich(
            TextSpan(children: [
              TextSpan(
                text: "BULU",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: boyut * 0.62,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
              TextSpan(
                text: "VO",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: boyut * 0.62,
                  fontWeight: FontWeight.w800,
                  color: blvPembe,
                  letterSpacing: 0.5,
                ),
              ),
            ]),
          ),
        ],
      ],
    );
  }
}

/// Gecisli ana buton — birincil eylem dugmesi.
class BlvGecisButon extends StatelessWidget {
  final String metin;
  final VoidCallback? basinca;
  final bool mesgul;
  final double yukseklik;
  const BlvGecisButon({
    super.key,
    required this.metin,
    this.basinca,
    this.mesgul = false,
    this.yukseklik = 54,
  });

  @override
  Widget build(BuildContext baglam) {
    final pasif = basinca == null || mesgul;
    return Opacity(
      opacity: pasif ? 0.6 : 1,
      child: Container(
        height: yukseklik,
        decoration: BoxDecoration(
          gradient: blvGecisYumusak,
          borderRadius: BorderRadius.circular(16),
          boxShadow: pasif ? null : blvGolge(y: 6, bulanik: 18),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: pasif ? null : basinca,
            child: Center(
              child: mesgul
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                    )
                  : Text(
                      metin,
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Yuvarlak eylem dugmesi (deste: gec / begen / mesaj).
class BlvYuvarlakButon extends StatelessWidget {
  final IconData simge;
  final VoidCallback? basinca;
  final double cap;
  final Gradient? gecis;
  final Color? zemin;
  final Color simgeRengi;
  const BlvYuvarlakButon({
    super.key,
    required this.simge,
    this.basinca,
    this.cap = 58,
    this.gecis,
    this.zemin,
    this.simgeRengi = Colors.white,
  });

  @override
  Widget build(BuildContext baglam) {
    return Container(
      width: cap,
      height: cap,
      decoration: BoxDecoration(
        gradient: gecis,
        color: gecis == null ? (zemin ?? blvYuzey) : null,
        shape: BoxShape.circle,
        boxShadow: blvGolge(y: 5, bulanik: 14),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: basinca,
          child: Icon(simge, color: simgeRengi, size: cap * 0.42),
        ),
      ),
    );
  }
}

/// Hata ve bilgi mesajlari icin tek bicim.
void blvBildir(BuildContext baglam, String mesaj, {bool hata = false}) {
  if (!baglam.mounted) return;
  ScaffoldMessenger.of(baglam).showSnackBar(
    SnackBar(
      content: Text(mesaj, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600)),
      backgroundColor: hata ? const Color(0xFFC02626) : blvYuzey,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
