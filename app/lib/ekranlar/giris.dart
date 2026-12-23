import "package:flutter/material.dart";

import "dart:async";

import "../api.dart";
import "../olcum.dart";
import "../google_giris.dart";
import "../tema.dart";
import "kayit.dart";
import "profil_tamamla.dart";
import "sifre_sifirla.dart";

/// Giris: once kullanici (e-posta) + sifre. Kodla giris ikinci secenek.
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

  bool _kodModu = false;      // false: sifreyle giris (varsayilan)
  bool _kodAsamasi = false;   // kod gonderildi mi
  bool _sifreGorunsun = false;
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
      if (mounted) setState(() => _hata = "Bağlantı kurulamadı. İnternetini kontrol et.");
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

  void _iceriAl(bool profilVar, {String yontem = "kod"}) {
    if (profilVar) {
      unawaited(Olcum.girisYapildi(yontem));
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
        unawaited(Olcum.girisYapildi("sifre"));
        widget.girisYapildi();
      });

  Future<void> _googleIleGir() => _sar(() async {
        final sonuc = await GoogleGiris.girisYap();
        if (sonuc == null) return; // kullanici vazgecti
        _iceriAl(sonuc, yontem: "google");
      });

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: BlvLogo(boyut: 54)),
                  const SizedBox(height: 14),
                  Text(
                    "Yeni insanlarla tanış, sohbete başla",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: blvGri, fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 30),
                  _kart(),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: Divider(color: blvCizgi)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text("veya",
                          style: TextStyle(
                              color: blvSolukGri, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    Expanded(child: Divider(color: blvCizgi)),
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
                    child: const Text("Buluvo'da yeniyim - hesap oluştur"),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    "Buluvo yalnızca 18 yaş ve üzeri içindir.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: blvSolukGri, fontSize: 12),
                  ),
                ],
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
            foregroundColor: const Color(0xFF1F1F1F),
            side: BorderSide(color: blvCizgi, width: 1),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text("G",
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF4285F4))),
              SizedBox(width: 10),
              Text("Google ile giriş yap",
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1F1F1F))),
            ],
          ),
        ),
      );

  Widget _kart() => Container(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
        decoration: BoxDecoration(
          color: blvYuzey,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: blvCizgi),
          boxShadow: blvGolge(y: 12, bulanik: 34),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _kodModu && _kodAsamasi ? "Kodu gir" : "Giriş yap",
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _kodModu
                  ? (_kodAsamasi
                      ? "${_eposta.text.trim()} adresine 6 haneli bir kod gönderdik."
                      : "E-postana kod gönderelim, şifre gerekmez.")
                  : "Kullanıcı adın (e-posta) ve şifrenle gir.",
              style: TextStyle(color: blvGri, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _eposta,
              enabled: !(_kodModu && _kodAsamasi),
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: "Kullanıcı adi (e-posta)",
                prefixIcon: Icon(Icons.person_outline, color: blvSolukGri),
              ),
            ),
            if (!_kodModu) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _sifre,
                obscureText: !_sifreGorunsun,
                decoration: InputDecoration(
                  labelText: "Şifre",
                  prefixIcon: Icon(Icons.lock_outline, color: blvSolukGri),
                  suffixIcon: IconButton(
                    icon: Icon(_sifreGorunsun ? Icons.visibility_off : Icons.visibility,
                        color: blvSolukGri, size: 20),
                    onPressed: () => setState(() => _sifreGorunsun = !_sifreGorunsun),
                  ),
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
                style: const TextStyle(fontSize: 26, letterSpacing: 14, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(counterText: "", hintText: "------"),
                onSubmitted: (_) => _kodDogrula(),
              ),
            ],
            if (_hata != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: const Color(0x33C02626),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0x66E05A5A)),
                ),
                child: Row(children: [
                  const Icon(Icons.error_outline, size: 18, color: Color(0xFFFF8A8A)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_hata!,
                        style: const TextStyle(
                            color: Color(0xFFFF8A8A), fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 18),
            BlvGecisButon(
              metin: !_kodModu
                  ? "Giriş yap"
                  : _kodAsamasi
                      ? "Kodu doğrula"
                      : "Kod gönder",
              mesgul: _calisiyor,
              basinca: _calisiyor
                  ? null
                  : !_kodModu
                      ? _sifreyleGir
                      : _kodAsamasi
                          ? _kodDogrula
                          : _kodGonder,
            ),
            if (!_kodModu)
              TextButton(
                onPressed: _calisiyor
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SifreSifirlaEkrani(eposta: _eposta.text.trim()),
                          ),
                        ),
                child: const Text("Şifremi unuttum"),
              ),
            if (_kodModu && _kodAsamasi) ...[
              TextButton(
                onPressed: _geriSayim > 0 || _calisiyor ? null : _kodGonder,
                child: Text(_geriSayim > 0 ? "Yeni kod ($_geriSayim sn)" : "Yeni kod gönder"),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _kodAsamasi = false;
                  _hata = null;
                }),
                child: const Text("E-postayi değiştir"),
              ),
            ] else
              TextButton(
                onPressed: () => setState(() {
                  _kodModu = !_kodModu;
                  _kodAsamasi = false;
                  _hata = null;
                }),
                child: Text(_kodModu ? "Şifreyle gir" : "E-posta koduyla gir"),
              ),
          ],
        ),
      );
}
