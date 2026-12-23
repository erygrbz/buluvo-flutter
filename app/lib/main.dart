import "dart:async";
import "package:flutter/material.dart";
import "api.dart";
import "bildirim.dart";
import "odeme.dart";
import "olcum.dart";
import "tema.dart";
import "ekranlar/acilis.dart";
import "ekranlar/giris.dart";
import "ekranlar/kabuk.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
        return MaterialApp(
          title: "Buluvo",
          debugShowCheckedModeBanner: false,
          theme: blvTema(),
          home: !_hazir
              ? const AcilisEkrani()
              : _oturum
                  ? Kabuk(cikisYapildi: () => _oturumDegisti(false))
                  : GirisEkrani(girisYapildi: () => _oturumDegisti(true)),
        );
      },
    );
  }
}
