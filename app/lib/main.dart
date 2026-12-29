import "dart:async";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "api.dart";
import "bildirim.dart";
import "odeme.dart";
import "olcum.dart";
import "tema.dart";
import "ekranlar/acilis.dart";
import "ekranlar/giris.dart";
import "ekranlar/jeton.dart";
import "ekranlar/kabuk.dart";

/// Uygulamanin kok gezgini: ekranlarin disindan pencere acmak icin.
final GlobalKey<NavigatorState> blvGezgin = GlobalKey<NavigatorState>();

/// Ayni anda birden cok "jetonun bitti" penceresi acilmasin.
bool _jetonPenceresiAcik = false;

/// 402 gelen ve ekraninda ozel olarak karsilanmayan her istek burada biter:
/// kullaniciya jeton alma penceresi gosterilir.
Future<void> _jetonBittiGoster(String mesaj) async {
  if (_jetonPenceresiAcik) return;
  final b = blvGezgin.currentContext;
  if (b == null) return;
  _jetonPenceresiAcik = true;
  try {
    await blvJetonGerekli(b, mesaj.isEmpty ? "Bu islem icin jetonun yetmiyor." : mesaj);
  } catch (_) {
  } finally {
    _jetonPenceresiAcik = false;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 15 (SDK 35) uctan uca ekrani zorunlu kiliyor. Modu acikca
  // bildirmezsek sistem cubuklarinin altinda siyah seritler kaliyor ve
  // Play Console "Uctan uca ekran tum kullanicilara gosterilmeyebilir"
  // uyarisi veriyor.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Jeton yetmedigi her yerde (mesaj, begeni, fotograf, begenenleri gorme)
  // satin alma penceresi acilsin.
  Api.jetonBitti = (mesaj) => unawaited(_jetonBittiGoster(mesaj));
  runApp(const BuluvoUygulama());
}

class BuluvoUygulama extends StatefulWidget {
  const BuluvoUygulama({super.key});

  @override
  State<BuluvoUygulama> createState() => _BuluvoUygulamaDurum();
}

class _BuluvoUygulamaDurum extends State<BuluvoUygulama> {
  bool _hazir = false;
  bool _oturum = false;

  @override
  void initState() {
    super.initState();
    _baslat();
  }

  /// Acilis: kayitli oturum okunur, bildirim ve odeme altyapisi kurulur.
  Future<void> _baslat() async {
    await Api.baslat();
    await BlvTema.baslat();
    unawaited(Bildirim.baslat());
    unawaited(Olcum.baslat());
    unawaited(Odeme.baslat());
    // Buluvo karsilamasi bir an gorunsun
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _oturum = Api.oturumVar;
      _hazir = true;
    });
    if (_oturum) unawaited(Bildirim.oturumAcildi());
  }

  void _oturumDegisti(bool acik) {
    if (acik) unawaited(Bildirim.oturumAcildi());
    if (mounted) setState(() => _oturum = acik);
  }

  @override
  Widget build(BuildContext baglam) {
    // Tema secimi degisince (veya telefon koyu/acik moda gecince)
    // tum agac yeniden kurulur; renk getterlari yeni paleti okur.
    return ValueListenableBuilder<BlvTemaKipi>(
      valueListenable: BlvTema.kip,
      builder: (b, kip, _) {
        final sistem = MediaQuery.platformBrightnessOf(b);
        blvAcikTema = BlvTema.acikMi(sistem);
        // Uctan uca ekranda sistem cubuklari saydam kalir; simgelerinin
        // rengini biz soyleriz, yoksa acik temada beyaz-uzerine-beyaz olur.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: blvSistemCubugu(),
          child: MaterialApp(
            navigatorKey: blvGezgin,
            title: "Buluvo",
            debugShowCheckedModeBanner: false,
            theme: blvTema(),
            home: !_hazir
                ? const AcilisEkrani()
                : _oturum
                    ? Kabuk(cikisYapildi: () => _oturumDegisti(false))
                    : GirisEkrani(girisYapildi: () => _oturumDegisti(true)),
          ),
        );
      },
    );
  }
}
