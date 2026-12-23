import "package:flutter/material.dart";

import "dart:async";

import "../api.dart";
import "../olcum.dart";
import "../tema.dart";
import "../yerler.dart";

/// Yeni uyelik: e-posta -> profil bilgileri -> dogrulama kodu -> hesap acilir.
/// Kod en son adimda isteniyor; boylece form doldurulurken suresi dolmuyor.
class KayitEkrani extends StatefulWidget {
  final VoidCallback kayitTamamlandi;
  const KayitEkrani({super.key, required this.kayitTamamlandi});

  @override
  State<KayitEkrani> createState() => _KayitEkraniDurum();
}

class _KayitEkraniDurum extends State<KayitEkrani> {
  int _adim = 0;
  String? _uyari;
  bool _mesgul = false;
  bool _sifreGorunsun = false;
  int _geriSayim = 0;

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
      if (mounted) blvBildir(context, "Bağlantı kurulamadı. Tekrar deneyin.", hata: true);
    } finally {
      if (mounted) setState(() => _mesgul = false);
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

  /// Eksik alan uyarisi: hem ekranda kalici kutuda hem de alt bildirimde.
  void _uyar(String m) {
    if (mounted) setState(() => _uyari = m);
    blvBildir(context, m, hata: true);
  }

  /// Adim 0: e-postayi al, bilgi adimina gec.
  void _epostaDevam() {
    final e = _eposta.text.trim();
    if (!e.contains("@") || !e.contains(".")) {
      blvBildir(context, "Geçerli bir e-posta yaz.", hata: true);
      return;
    }
    setState(() => _adim = 1);
  }

  /// Adim 1 bitti: bilgileri dogrula, kodu simdi gonder ve kod adimina gec.
  void _bilgileriOnayla() => _calistir(() async {
        if (mounted) setState(() => _uyari = null);
        if (_ad.text.trim().length < 2) {
          _uyar("Adını yaz.");
          return;
        }
        if (_gun == null || _ay == null || _yil == null) {
          _uyar("Doğum tarihini gün, ay ve yıl olarak seç.");
          return;
        }
        if (_sifre.text.length < 6) {
          _uyar("En az 6 karakterli bir şifre belirle.");
          return;
        }
        if (_cinsiyet.isEmpty || _aranan.isEmpty) {
          _uyar("Cinsiyet ve kimi aradığını seç.");
          return;
        }
        if (_il == null) {
          _uyar("İl seç (ya da konumunu bul).");
          return;
        }
        await Api.kayitKodIste(_eposta.text.trim());
        if (!mounted) return;
        setState(() => _adim = 2);
        _geriSayimBaslat();
      });

  /// Kodu yeniden gonderir (60 saniyede bir).
  void _kodTekrar() => _calistir(() async {
        await Api.kayitKodIste(_eposta.text.trim());
        if (!mounted) return;
        _kod.clear();
        _geriSayimBaslat();
        blvBildir(context, "Yeni kod gönderildi.");
      });

  /// Son adim: kodu ve toplanan bilgileri gonderip hesabi acar.
  /// Kodun suresi dolmussa kullaniciyi bos birakmaz, yeni kod gonderir.
  void _tamamla() => _calistir(() async {
        final kod = _kod.text.trim();
        if (kod.length != 6) {
          blvBildir(context, "E-postana gelen 6 haneli kodu yaz.", hata: true);
          return;
        }

        String ikiHane(int n) => n.toString().padLeft(2, "0");
        try {
          await Api.kayitTamamla(
            eposta: _eposta.text.trim(),
            kod: kod,
            ad: _ad.text.trim(),
            dogumYili: _yil!,
            cinsiyet: _cinsiyet,
            aranan: _aranan,
            sehir: _il!,
            ilce: _ilce,
            sifre: _sifre.text,
            dogumTarihi: "$_yil-${ikiHane(_ay!)}-${ikiHane(_gun!)}",
          );
        } on ApiHata catch (e) {
          // 410: kodun suresi dolmus. Yeni kod gonderip ayni ekranda birakiyoruz.
          if (e.kod == 410) {
            _kod.clear();
            try {
              await Api.kayitKodIste(_eposta.text.trim());
              if (!mounted) return;
              _geriSayimBaslat();
              blvBildir(context,
                  "Kodun süresi dolmuştu. E-postana yeni bir kod gönderdik.", hata: true);
            } catch (_) {
              if (mounted) {
                blvBildir(context,
                    "Kodun süresi dolmuş. Birkaç saniye sonra 'Kodu tekrar gönder'e bas.",
                    hata: true);
              }
            }
            return;
          }
          rethrow;
        }

        unawaited(Olcum.kayitTamamlandi("eposta"));
        if (!mounted) return;
        Navigator.of(context).pop();
        widget.kayitTamamlandi();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        title: const Text("Hesap oluştur"),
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
              if (_adim == 1) ..._profilAdimi(),
              if (_adim == 2) ..._kodAdimi(),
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
        Text("Önce seni tanıyalım, doğrulama kodunu en sonda göndereceğiz.",
            style: TextStyle(color: blvGri, height: 1.4)),
        const SizedBox(height: 22),
        TextField(
          controller: _eposta,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: "E-posta",
            prefixIcon: Icon(Icons.alternate_email, color: blvSolukGri),
          ),
        ),
        const SizedBox(height: 20),
        BlvGecisButon(
          metin: "Devam et",
          mesgul: _mesgul,
          basinca: _mesgul ? null : _epostaDevam,
        ),
      ];

  List<Widget> _kodAdimi() => [
        const Text("Doğrulama kodu",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text("${_eposta.text.trim()} adresine 6 haneli bir kod gönderdik. "
            "Kodu yazınca hesabin açılacak.",
            style: TextStyle(color: blvGri, height: 1.4)),
        const SizedBox(height: 22),
        TextField(
          controller: _kod,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofocus: true,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, letterSpacing: 12, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(counterText: "", hintText: "------"),
          onSubmitted: (_) => _tamamla(),
        ),
        const SizedBox(height: 16),
        BlvGecisButon(
          metin: "Hesabı oluştur",
          mesgul: _mesgul,
          basinca: _mesgul ? null : _tamamla,
        ),
        TextButton(
          onPressed: (_geriSayim > 0 || _mesgul) ? null : _kodTekrar,
          child: Text(_geriSayim > 0 ? "Yeni kod ($_geriSayim sn)" : "Kodu tekrar gönder"),
        ),
        const SizedBox(height: 8),
        Text(
          "Kod gelmediyse gereksiz (spam) klasörüne de bak.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: blvSolukGri),
        ),
      ];

  List<Widget> _profilAdimi() => [
        const Text("Seni tanıyalım",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        TextField(
          controller: _ad,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: "Adin",
            prefixIcon: Icon(Icons.badge_outlined, color: blvSolukGri),
          ),
        ),
        const SizedBox(height: 16),
        const Text("Doğum tarihin", style: TextStyle(fontWeight: FontWeight.w600)),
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
            labelText: "Şifre (en az 6 karakter)",
            prefixIcon: Icon(Icons.lock_outline, color: blvSolukGri),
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
          secenekler: const {"kadin": "Kadın", "erkek": "Erkek", "diger": "Diğer"},
          sec: (v) => setState(() => _cinsiyet = v),
        ),
        const SizedBox(height: 18),
        const Text("Kimi arıyorsun", style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        _secimSatiri(
          secili: _aranan,
          secenekler: const {"kadin": "Kadın", "erkek": "Erkek", "herkes": "Herkes"},
          sec: (v) => setState(() => _aranan = v),
        ),
        const SizedBox(height: 20),
        const Text("Nerede yaşıyorsun", style: TextStyle(fontWeight: FontWeight.w600)),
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
        if (_uyari != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFC02626).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFC02626)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Color(0xFFC02626), size: 19),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(_uyari!,
                      style: const TextStyle(
                          color: Color(0xFFC02626), fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        BlvGecisButon(
          metin: "Devam et",
          mesgul: _mesgul,
          basinca: _mesgul ? null : _bilgileriOnayla,
        ),
        const SizedBox(height: 12),
        Text(
          "Hesap oluşturarak kullanım koşullarını ve gizlilik politikasını kabul etmiş olursun. "
          "Buluvo yalnızca 18 yaş ve üzeri içindir.",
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
                  side: BorderSide(color: blvCizgi),
                  onSelected: (_) => sec(e.key),
                ))
            .toList(),
      );
}
