import "package:flutter/material.dart";

import "../api.dart";
import "../tema.dart";
import "../yerler.dart";

/// Yeni uyelik: e-posta -> kod -> profil bilgileri (gun/ay/yil, il/ilce, sifre).
class KayitEkrani extends StatefulWidget {
  final VoidCallback kayitTamamlandi;
  const KayitEkrani({super.key, required this.kayitTamamlandi});

  @override
  State<KayitEkrani> createState() => _KayitEkraniDurum();
}

class _KayitEkraniDurum extends State<KayitEkrani> {
  int _adim = 0;
  bool _mesgul = false;
  bool _sifreGorunsun = false;

  final _eposta = TextEditingController();
  final _kod = TextEditingController();
  final _ad = TextEditingController();
  final _sifre = TextEditingController();

  String _cinsiyet = "";
  String _aranan = "";
  int? _gun;
  int? _ay;
  int? _yil;
  String? _il;
  String? _ilce;

  @override
  void dispose() {
    _eposta.dispose();
    _kod.dispose();
    _ad.dispose();
    _sifre.dispose();
    super.dispose();
  }

  Future<void> _calistir(Future<void> Function() is_) async {
    if (_mesgul) return;
    setState(() => _mesgul = true);
    try {
      await is_();
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Baglanti kurulamadi. Tekrar deneyin.", hata: true);
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  void _kodIste() => _calistir(() async {
        final e = _eposta.text.trim();
        if (!e.contains("@") || !e.contains(".")) {
          blvBildir(context, "Gecerli bir e-posta yazin.", hata: true);
          return;
        }
        await Api.kayitKodIste(e);
        if (mounted) setState(() => _adim = 1);
      });

  void _kodOnayla() {
    if (_kod.text.trim().length != 6) {
      blvBildir(context, "E-postana gelen 6 haneli kodu yaz.", hata: true);
      return;
    }
    setState(() => _adim = 2);
  }

  void _tamamla() => _calistir(() async {
        if (_ad.text.trim().length < 2) {
          blvBildir(context, "Adini yaz.", hata: true);
          return;
        }
        if (_gun == null || _ay == null || _yil == null) {
          blvBildir(context, "Dogum tarihini gun, ay ve yil olarak sec.", hata: true);
          return;
        }
        if (_sifre.text.length < 6) {
          blvBildir(context, "En az 6 karakterli bir sifre belirle.", hata: true);
          return;
        }
        if (_cinsiyet.isEmpty || _aranan.isEmpty) {
          blvBildir(context, "Cinsiyet ve kimi aradigini sec.", hata: true);
          return;
        }
        if (_il == null) {
          blvBildir(context, "Il sec (ya da konumunu bul).", hata: true);
          return;
        }

        String ikiHane(int n) => n.toString().padLeft(2, "0");
        await Api.kayitTamamla(
          eposta: _eposta.text.trim(),
          kod: _kod.text.trim(),
          ad: _ad.text.trim(),
          dogumYili: _yil!,
          cinsiyet: _cinsiyet,
          aranan: _aranan,
          sehir: _il!,
          ilce: _ilce,
          sifre: _sifre.text,
          dogumTarihi: "$_yil-${ikiHane(_ay!)}-${ikiHane(_gun!)}",
        );

        if (!mounted) return;
        Navigator.of(context).pop();
        widget.kayitTamamlandi();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        title: const Text("Hesap olustur"),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_adim == 0) {
              Navigator.of(context).pop();
            } else {
              setState(() => _adim -= 1);
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ilerleme(),
              const SizedBox(height: 26),
              if (_adim == 0) ..._epostaAdimi(),
              if (_adim == 1) ..._kodAdimi(),
              if (_adim == 2) ..._profilAdimi(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ilerleme() => Row(
        children: List.generate(3, (i) {
          final aktif = i <= _adim;
          return Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
              decoration: BoxDecoration(
                color: aktif ? blvPembe : blvCizgi,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      );

  List<Widget> _epostaAdimi() => [
        const Text("E-posta adresin",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text("Hesabini dogrulamak icin bir kod gonderecegiz.",
            style: TextStyle(color: blvGri)),
        const SizedBox(height: 22),
        TextField(
          controller: _eposta,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: "E-posta",
            prefixIcon: Icon(Icons.alternate_email, color: blvSolukGri),
          ),
        ),
        const SizedBox(height: 20),
        BlvGecisButon(
          metin: "Kod gonder",
          mesgul: _mesgul,
          basinca: _mesgul ? null : _kodIste,
        ),
      ];

  List<Widget> _kodAdimi() => [
        const Text("Dogrulama kodu",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text("${_eposta.text.trim()} adresine gonderdik.",
            style: const TextStyle(color: blvGri)),
        const SizedBox(height: 22),
        TextField(
          controller: _kod,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, letterSpacing: 12, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(counterText: "", hintText: "------"),
        ),
        const SizedBox(height: 14),
        BlvGecisButon(metin: "Devam et", basinca: _kodOnayla),
        TextButton(
          onPressed: _mesgul ? null : _kodIste,
          child: const Text("Kodu tekrar gonder"),
        ),
      ];

  List<Widget> _profilAdimi() => [
        const Text("Seni taniyalim",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        TextField(
          controller: _ad,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: "Adin",
            prefixIcon: Icon(Icons.badge_outlined, color: blvSolukGri),
          ),
        ),
        const SizedBox(height: 16),
        const Text("Dogum tarihin", style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        DogumTarihiSecici(
          gun: _gun,
          ay: _ay,
          yil: _yil,
          degisti: (g, a, y) {
            _gun = g;
            _ay = a;
            _yil = y;
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _sifre,
          obscureText: !_sifreGorunsun,
          decoration: InputDecoration(
            labelText: "Sifre (en az 6 karakter)",
            prefixIcon: const Icon(Icons.lock_outline, color: blvSolukGri),
            suffixIcon: IconButton(
              icon: Icon(_sifreGorunsun ? Icons.visibility_off : Icons.visibility,
                  color: blvSolukGri, size: 20),
              onPressed: () => setState(() => _sifreGorunsun = !_sifreGorunsun),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text("Cinsiyetin", style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        _secimSatiri(
          secili: _cinsiyet,
          secenekler: const {"kadin": "Kadin", "erkek": "Erkek", "diger": "Diger"},
          sec: (v) => setState(() => _cinsiyet = v),
        ),
        const SizedBox(height: 18),
        const Text("Kimi ariyorsun", style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        _secimSatiri(
          secili: _aranan,
          secenekler: const {"kadin": "Kadin", "erkek": "Erkek", "herkes": "Herkes"},
          sec: (v) => setState(() => _aranan = v),
        ),
        const SizedBox(height: 20),
        const Text("Nerede yasiyorsun", style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        IlIlceSecici(
          il: _il,
          ilce: _ilce,
          degisti: (il, ilce) {
            _il = il;
            _ilce = ilce;
          },
        ),
        const SizedBox(height: 26),
        BlvGecisButon(
          metin: "Hesabi olustur",
          mesgul: _mesgul,
          basinca: _mesgul ? null : _tamamla,
        ),
        const SizedBox(height: 12),
        const Text(
          "Hesap olusturarak kullanim kosullarini ve gizlilik politikasini kabul etmis olursun. "
          "Buluvo yalnizca 18 yas ve uzeri icindir.",
          style: TextStyle(fontSize: 12, color: blvGri),
          textAlign: TextAlign.center,
        ),
      ];

  Widget _secimSatiri({
    required String secili,
    required Map<String, String> secenekler,
    required void Function(String) sec,
  }) =>
      Wrap(
        spacing: 8,
        children: secenekler.entries
            .map((e) => ChoiceChip(
                  label: Text(e.value),
                  selected: secili == e.key,
                  backgroundColor: blvYuzey,
                  selectedColor: blvPembe,
                  labelStyle: TextStyle(
                    color: secili == e.key ? Colors.white : blvGri,
                    fontWeight: FontWeight.w600,
                  ),
                  side: const BorderSide(color: blvCizgi),
                  onSelected: (_) => sec(e.key),
                ))
            .toList(),
      );
}
