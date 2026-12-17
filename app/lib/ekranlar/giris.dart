import "package:flutter/material.dart";

import "../api.dart";
import "../google_giris.dart";
import "../tema.dart";
import "kayit.dart";
import "profil_tamamla.dart";
import "sifre_sifirla.dart";

/// Giris: once e-posta, sonra 6 haneli kod. Sifreyle giris ikinci secenek.
/// Gorunum buluvo.com ile ayni: acik mor zemin, gecisli marka, yuvarlak alanlar.
class GirisEkrani extends StatefulWidget {
  final VoidCallback girisYapildi;
  const GirisEkrani({super.key, required this.girisYapildi});

  @override
  State<GirisEkrani> createState() => _GirisEkraniDurum();
}

class _GirisEkraniDurum extends State<GirisEkrani> {
  final _eposta = TextEditingController();
  final _kod = TextEditingController();
  final _sifre = TextEditingController();

  bool _kodAsamasi = false;
  bool _sifreModu = false;
  bool _calisiyor = false;
  String? _hata;
  int _geriSayim = 0;

  @override
  void dispose() {
    _eposta.dispose();
    _kod.dispose();
    _sifre.dispose();
    super.dispose();
  }

  Future<void> _sar(Future<void> Function() is_) async {
    setState(() {
      _calisiyor = true;
      _hata = null;
    });
    try {
      await is_();
    } on ApiHata catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } catch (_) {
      if (mounted) setState(() => _hata = "Baglanti kurulamadi. Internetini kontrol et.");
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  void _geriSayimBaslat() {
    _geriSayim = 60;
    Future.doWhile(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      setState(() => _geriSayim--);
      return _geriSayim > 0;
    });
  }

  Future<void> _kodGonder() => _sar(() async {
        await Api.kodIste(_eposta.text.trim());
        if (!mounted) return;
        setState(() => _kodAsamasi = true);
        _geriSayimBaslat();
      });

  Future<void> _kodDogrula() => _sar(() async {
        final profilVar = await Api.kodDogrula(_eposta.text.trim(), _kod.text.trim());
        _iceriAl(profilVar);
      });

  /// Profili olmayan hesaplar once tamamlama ekranina gider.
  void _iceriAl(bool profilVar) {
    if (profilVar) {
      widget.girisYapildi();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfilTamamlaEkrani(tamamlandi: widget.girisYapildi),
      ),
    );
  }

  Future<void> _sifreyleGir() => _sar(() async {
        await Api.giris(_eposta.text.trim(), _sifre.text);
        widget.girisYapildi();
      });

  Future<void> _googleIleGir() => _sar(() async {
        final sonuc = await GoogleGiris.girisYap();
        if (sonuc == null) return; // kullanici vazgecti
        _iceriAl(sonuc);
      });

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF3EDFC), blvZemin],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: BlvLogo(boyut: 52)),
                    const SizedBox(height: 14),
                    const Text(
                      "Yeni insanlarla tanis, sohbete basla",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: blvGri, fontSize: 15, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 32),
                    _kart(),
                    const SizedBox(height: 18),
                    Row(children: [
                      const Expanded(child: Divider(color: blvCizgi)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text("veya",
                            style: TextStyle(color: blvSolukGri, fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                      const Expanded(child: Divider(color: blvCizgi)),
                    ]),
                    const SizedBox(height: 18),
                    _googleDugmesi(),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _calisiyor
                          ? null
                          : () => Navigator.of(baglam).push(
                                MaterialPageRoute(
                                  builder: (_) => KayitEkrani(kayitTamamlandi: widget.girisYapildi),
                                ),
                              ),
                      child: const Text("Buluvo'da yeniyim - hesap olustur"),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      "Buluvo yalnizca 18 yas ve uzeri icindir.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: blvSolukGri, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _googleDugmesi() => SizedBox(
        height: 52,
        child: OutlinedButton(
          onPressed: _calisiyor ? null : _googleIleGir,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: blvCizgi, width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Text(
                  "G",
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4285F4),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text("Google ile giris yap",
                  style: TextStyle(fontWeight: FontWeight.w600, color: blvLacivert)),
            ],
          ),
        ),
      );

  Widget _kart() => Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: blvCizgi),
          boxShadow: blvGolge(y: 12, bulanik: 34),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _kodAsamasi && !_sifreModu ? "Kodu gir" : "Giris yap",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _sifreModu
                  ? "E-posta ve sifrenle gir."
                  : _kodAsamasi
                      ? "${_eposta.text.trim()} adresine 6 haneli bir kod gonderdik."
                      : "E-postana kod gonderelim, sifre gerekmez.",
              style: const TextStyle(color: blvGri, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _eposta,
              enabled: !_kodAsamasi,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: "E-posta",
                prefixIcon: Icon(Icons.alternate_email, color: blvSolukGri),
              ),
            ),
            if (_sifreModu) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _sifre,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: "Sifre",
                  prefixIcon: Icon(Icons.lock_outline, color: blvSolukGri),
                ),
                onSubmitted: (_) => _sifreyleGir(),
              ),
            ] else if (_kodAsamasi) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _kod,
                keyboardType: TextInputType.number,
                maxLength: 6,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 26, letterSpacing: 14, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(counterText: "", hintText: "------"),
                onSubmitted: (_) => _kodDogrula(),
              ),
            ],
            if (_hata != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDECEC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  const Icon(Icons.error_outline, size: 18, color: Color(0xFFC02626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_hata!,
                        style: const TextStyle(
                            color: Color(0xFFC02626), fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 18),
            BlvGecisButon(
              metin: _sifreModu
                  ? "Giris yap"
                  : _kodAsamasi
                      ? "Kodu dogrula"
                      : "Kod gonder",
              mesgul: _calisiyor,
              basinca: _calisiyor
                  ? null
                  : _sifreModu
                      ? _sifreyleGir
                      : _kodAsamasi
                          ? _kodDogrula
                          : _kodGonder,
            ),
            if (_sifreModu)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: TextButton(
                  onPressed: _calisiyor
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  SifreSifirlaEkrani(eposta: _eposta.text.trim()),
                            ),
                          ),
                  child: const Text("Sifremi unuttum"),
                ),
              ),
            if (_kodAsamasi && !_sifreModu) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: _geriSayim > 0 || _calisiyor ? null : _kodGonder,
                child: Text(_geriSayim > 0 ? "Yeni kod ($_geriSayim sn)" : "Yeni kod gonder"),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _kodAsamasi = false;
                  _hata = null;
                }),
                child: const Text("E-postayi degistir"),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: TextButton(
                  onPressed: () => setState(() {
                    _sifreModu = !_sifreModu;
                    _kodAsamasi = false;
                    _hata = null;
                  }),
                  child: Text(_sifreModu ? "E-posta koduyla gir" : "Sifreyle gir"),
                ),
              ),
          ],
        ),
      );
}
