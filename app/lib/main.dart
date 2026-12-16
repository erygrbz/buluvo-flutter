import "dart:async";
import "package:flutter/material.dart";
import "api.dart";
import "bildirim.dart";
import "odeme.dart";
import "tema.dart";
import "ekranlar/giris.dart";
import "ekranlar/kabuk.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.baslat();
  unawaited(Bildirim.baslat());
  unawaited(Odeme.baslat());
  runApp(const BuluvoUygulama());
}

class BuluvoUygulama extends StatefulWidget {
  const BuluvoUygulama({super.key});

  @override
  State<BuluvoUygulama> createState() => _BuluvoUygulamaDurum();
}

class _BuluvoUygulamaDurum extends State<BuluvoUygulama> {
  bool _oturum = Api.oturumVar;

  void _oturumDegisti(bool acik) {
    if (acik) unawaited(Bildirim.oturumAcildi());
    if (mounted) setState(() => _oturum = acik);
  }

  @override
  Widget build(BuildContext baglam) {
    return MaterialApp(
      title: "Buluvo",
      debugShowCheckedModeBanner: false,
      theme: blvTema(),
      home: _oturum
          ? Kabuk(cikisYapildi: () => _oturumDegisti(false))
          : GirisEkrani(girisYapildi: () => _oturumDegisti(true)),
    );
  }
}
