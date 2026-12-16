import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "kayit.dart";

/// Giris: once e-posta, sonra 6 haneli kod. Sifreyle giris ikinci secenek.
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
        await Api.kodDogrula(_eposta.text.trim(), _kod.text.trim());
        widget.girisYapildi();
      });

  Future<void> _sifreyleGir() => _sar(() async {
        await Api.giris(_eposta.text.trim(), _sifre.text);
        widget.girisYapildi();
      });

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Text("BULUVO",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 6, color: blvMor)),
                  const SizedBox(height: 6),
                  const Text("Arkadaslik ve sohbet",
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                  const SizedBox(height: 36),
                  TextField(
                    controller: _eposta,
                    enabled: !_kodAsamasi,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(
                        labelText: "E-posta", prefixIcon: Icon(Icons.alternate_email)),
                  ),
                  const SizedBox(height: 14),
                  if (_sifreModu)
                    TextField(
                      controller: _sifre,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: "Sifre", prefixIcon: Icon(Icons.lock_outline)),
                      onSubmitted: (_) => _sifreyleGir(),
                    )
                  else if (_kodAsamasi)
                    TextField(
                      controller: _kod,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      autofocus: true,
                      style: const TextStyle(fontSize: 26, letterSpacing: 12, fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(labelText: "6 haneli kod", counterText: ""),
                      onSubmitted: (_) => _kodDogrula(),
                    ),
                  if (_hata != null) ...[
                    const SizedBox(height: 10),
                    Text(_hata!, style: const TextStyle(color: Color(0xFFD1365A))),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _calisiyor
                        ? null
                        : _sifreModu
                            ? _sifreyleGir
                            : _kodAsamasi
                                ? _kodDogrula
                                : _kodGonder,
                    child: _calisiyor
                        ? const SizedBox(
                            height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_sifreModu
                            ? "Giris yap"
                            : _kodAsamasi
                                ? "Kodu dogrula"
                                : "Kod gonder"),
                  ),
                  if (_kodAsamasi && !_sifreModu) ...[
                    const SizedBox(height: 6),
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
                  ],
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => setState(() {
                      _sifreModu = !_sifreModu;
                      _kodAsamasi = false;
                      _hata = null;
                    }),
                    child: Text(_sifreModu ? "E-posta koduyla gir" : "Sifreyle gir"),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
