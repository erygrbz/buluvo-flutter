import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:google_fonts/google_fonts.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Buluvo tasarim dili — koyu ve acik olmak uzere iki palet.
/// Renkler sabit degil, *getter*: tema degisince tum ekranlar yeni degeri okur.

// --- koyu palet (varsayilan) ---
const Color _kMor = Color(0xFFA855F7);
const Color _kOrta = Color(0xFFD83E9E);
const Color _kPembe = Color(0xFFF2549D);
const Color _kMetin = Color(0xFFFFFFFF);
const Color _kGri = Color(0xFFB5AEC6);
const Color _kSolukGri = Color(0xFF7E7794);
const Color _kZemin = Color(0xFF0E0B16);
const Color _kYuzey = Color(0xFF1A1626);
const Color _kCizgi = Color(0xFF2A2438);
const Color _kKabuk = Color(0xFF1C1828);

// --- acik palet (ayni marka pembesi, beyaz zemin) ---
const Color _aMor = Color(0xFF9333EA);
const Color _aOrta = Color(0xFFD83E9E);
const Color _aPembe = Color(0xFFE23F8E);
const Color _aMetin = Color(0xFF17121F);
const Color _aGri = Color(0xFF615A72);
const Color _aSolukGri = Color(0xFF938BA6);
const Color _aZemin = Color(0xFFFFFFFF);
const Color _aYuzey = Color(0xFFF5F2F9);
const Color _aCizgi = Color(0xFFE4DEEE);
const Color _aKabuk = Color(0xFFFFFFFF);

/// Uygulamanin o anki gorunumu acik mi? BlvTema tarafindan ayarlanir.
bool blvAcikTema = false;

Color get blvMor => blvAcikTema ? _aMor : _kMor;
Color get blvOrta => blvAcikTema ? _aOrta : _kOrta;
Color get blvPembe => blvAcikTema ? _aPembe : _kPembe;
Color get blvLacivert => blvAcikTema ? _aMetin : _kMetin;
Color get blvGri => blvAcikTema ? _aGri : _kGri;
Color get blvSolukGri => blvAcikTema ? _aSolukGri : _kSolukGri;
Color get blvZemin => blvAcikTema ? _aZemin : _kZemin;
Color get blvYuzey => blvAcikTema ? _aYuzey : _kYuzey;
Color get blvCizgi => blvAcikTema ? _aCizgi : _kCizgi;
Color get blvKabuk => blvAcikTema ? _aKabuk : _kKabuk;

/// Ana marka gecisi (mesaj dugmesi)
LinearGradient get blvGecis => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [blvMor, blvOrta],
    );

/// Yumusak ikincil gecis (kalp butonu gibi)
LinearGradient get blvGecisYumusak => const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF6BA8), Color(0xFFE03E9B)],
    );

/// Zemine uygun golge
List<BoxShadow> blvGolge({double y = 10, double bulanik = 30}) => [
      BoxShadow(
        color: Colors.black.withValues(alpha: blvAcikTema ? 0.10 : 0.45),
        offset: Offset(0, y),
        blurRadius: bulanik,
      ),
    ];

/// Uctan uca ekranda sistem cubuklarinin stili.
/// Cubuklar saydam; simge rengini zemine gore secmezsek acik temada
/// beyaz simgeler beyaz zeminde kayboluyor.
SystemUiOverlayStyle blvSistemCubugu() => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          blvAcikTema ? Brightness.dark : Brightness.light,
      // iOS tarafi ters mantikla calisir: burasi cubugun zemini.
      statusBarBrightness: blvAcikTema ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          blvAcikTema ? Brightness.dark : Brightness.light,
    );

ThemeData blvTema() {
  final taban = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: blvPembe,
      primary: blvPembe,
      secondary: blvPembe,
      brightness: blvAcikTema ? Brightness.light : Brightness.dark,
    ),
    scaffoldBackgroundColor: blvZemin,
  );

  return taban.copyWith(
    textTheme: GoogleFonts.plusJakartaSansTextTheme(taban.textTheme)
        .apply(bodyColor: blvLacivert, displayColor: blvLacivert),
    appBarTheme: AppBarTheme(
      backgroundColor: blvZemin,
      foregroundColor: blvLacivert,
      // AppBar varsayilan olarak kendi cubuk stilini dayatir; koktekiyle
      // ayni yapmazsak sayfalar arasi gecerken simge rengi titriyor.
      systemOverlayStyle: blvSistemCubugu(),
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
        side: BorderSide(color: blvCizgi, width: 1.5),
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
        side: BorderSide(color: blvCizgi),
      ),
    ),
    // Alt sayfalar ve diyaloglar her zaman koyu kalsin (M3 yuzey tonunu kapat).
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: blvYuzey,
      modalBackgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
          color: blvLacivert, fontSize: 18, fontWeight: FontWeight.w700),
      contentTextStyle: TextStyle(color: blvGri, fontSize: 14.5, height: 1.4),
    ),
    popupMenuTheme: PopupMenuThemeData(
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
        borderSide: BorderSide(color: blvCizgi),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: blvCizgi),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: blvPembe, width: 1.6),
      ),
    ),
  );
}

/// Veritabanindaki enum degerlerini okunur Turkce etikete cevirir.
const _blvEtiketler = {
  "evlilik": "Evlilik",
  "ciddi_iliski": "Ciddi ilişki",
  "arkadaslik": "Arkadaşlık",
  "kisa_sureli": "Kısa süreli",
  "emin_degil": "Emin değilim",
  "bekar": "Bekâr",
  "bosanmis": "Boşanmış",
  "dul": "Dul",
  "kadin": "Kadın",
  "erkek": "Erkek",
  "diger": "Diğer",
  "herkes": "Herkes",
  "lise": "Lise",
  "universite": "Üniversite",
  "yuksek_lisans": "Yüksek lisans",
  "doktora": "Doktora",
  "genc": "Genç",
  "olgun": "Olgun",
};

String blvEtiket(Object? deger) {
  final d = deger?.toString().trim() ?? "";
  if (d.isEmpty) return "";
  final hazir = _blvEtiketler[d];
  if (hazir != null) return hazir;
  final s = d.replaceAll("_", " ");
  return s[0].toUpperCase() + s.substring(1);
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
                  color: blvLacivert,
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
  // Acik temada yuzey neredeyse beyazdi; yazi da acik renk gelince bildirim
  // bembeyaz bir serit gibi gorunuyordu. Artik iki temada da kontrast var.
  final zemin = hata
      ? const Color(0xFFC02626)
      : (blvAcikTema ? const Color(0xFF241D33) : _kYuzey);
  ScaffoldMessenger.of(baglam)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(mesaj,
            style: GoogleFonts.plusJakartaSans(
                color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: zemin,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        duration: Duration(seconds: hata ? 4 : 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
}

/// Tema secimi: koyu / acik / telefonla ayni. Secim telefonda saklanir.
enum BlvTemaKipi { koyu, acik, sistem }

class BlvTema {
  static const _anahtar = "blv_tema_kipi";

  /// Ekranlarin dinledigi secim. Degisince MaterialApp yeniden kurulur.
  static final ValueNotifier<BlvTemaKipi> kip =
      ValueNotifier<BlvTemaKipi>(BlvTemaKipi.acik);

  static Future<void> baslat() async {
    try {
      final p = await SharedPreferences.getInstance();
      switch (p.getString(_anahtar)) {
        case "koyu":
          kip.value = BlvTemaKipi.koyu;
          break;
        case "sistem":
          kip.value = BlvTemaKipi.sistem;
          break;
        default:
          // Secim yapilmamissa uygulama acik modda acilir.
          kip.value = BlvTemaKipi.acik;
      }
    } catch (_) {
      kip.value = BlvTemaKipi.acik;
    }
  }

  static Future<void> ayarla(BlvTemaKipi k) async {
    kip.value = k;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_anahtar, k.name);
    } catch (_) {
      // Kayit olmazsa secim yalnizca bu acilista gecerli olur.
    }
  }

  /// Secim + telefonun gorunumunden o anki gercek modu hesaplar.
  static bool acikMi(Brightness sistem) {
    switch (kip.value) {
      case BlvTemaKipi.acik:
        return true;
      case BlvTemaKipi.koyu:
        return false;
      case BlvTemaKipi.sistem:
        return sistem == Brightness.light;
    }
  }

  static String etiket(BlvTemaKipi k) {
    switch (k) {
      case BlvTemaKipi.koyu:
        return "Koyu";
      case BlvTemaKipi.acik:
        return "Açık";
      case BlvTemaKipi.sistem:
        return "Telefonla aynı";
    }
  }
}
