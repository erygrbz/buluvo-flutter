import "package:flutter/material.dart";

import "../api.dart";
import "../tema.dart";

/// Yeni uyelik: e-posta -> kod -> profil bilgileri -> hesap acilir.
class KayitEkrani extends StatefulWidget {
  final VoidCallback kayitTamamlandi;
  const KayitEkrani({super.key, required this.kayitTamamlandi});

  @override
  State<KayitEkrani> createState() => _KayitEkraniDurum();
}

class _KayitEkraniDurum extends State<KayitEkrani> {
  int _adim = 0;
  bool _mesgul = false;

  final _eposta = TextEditingController();
  final _kod = TextEditingController();
  final _ad = TextEditingController();
  final _sehir = TextEditingController();

  String _cinsiyet = "";
  String _aranan = "";
  int? _dogumYili;

  @override
  void dispose() {
    _eposta.dispose();
    _kod.dispose();
    _ad.dispose();
    _sehir.dispose();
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
          blvBildir(context, "Gecerli bir e-posta yazin.");
          return;
        }
        await Api.kayitKodIste(e);
        if (mounted) setState(() => _adim = 1);
      });

  void _kodOnayla() {
    if (_kod.text.trim().length != 6) {
      blvBildir(context, "E-postaniza gelen 6 haneli kodu yazin.");
      return;
    }
    setState(() => _adim = 2);
  }

  void _tamamla() => _calistir(() async {
        if (_ad.text.trim().length < 2) {
          blvBildir(context, "Adinizi yazin.");
          return;
        }
        if (_dogumYili == null) {
          blvBildir(context, "Dogum yilinizi secin.");
          return;
        }
        if (_cinsiyet.isEmpty || _aranan.isEmpty) {
          blvBildir(context, "Cinsiyet ve kimi aradiginizi secin.");
          return;
        }
        if (_sehir.text.trim().isEmpty) {
          blvBildir(context, "Sehrinizi yazin.");
          return;
        }

        await Api.kayitTamamla(
          eposta: _eposta.text.trim(),
          kod: _kod.text.trim(),
          ad: _ad.text.trim(),
          dogumYili: _dogumYili!,
          cinsiyet: _cinsiyet,
          aranan: _aranan,
          sehir: _sehir.text.trim(),
        );

        if (!mounted) return;
        Navigator.of(context).pop();
        widget.kayitTamamlandi();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ilerleme(),
              const SizedBox(height: 28),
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
                color: aktif ? blvMor : blvMor.withValues(alpha: 0.18),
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
            style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 24),
        TextField(
          controller: _eposta,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: "E-posta",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _mesgul ? null : _kodIste,
          child: Text(_mesgul ? "Gonderiliyor..." : "Kod gonder"),
        ),
      ];

  List<Widget> _kodAdimi() => [
        const Text("Dogrulama kodu",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text("${_eposta.text.trim()} adresine gonderdik.",
            style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 24),
        TextField(
          controller: _kod,
          keyboardType: TextInputType.number,
          maxLength: 6,
          style: const TextStyle(fontSize: 24, letterSpacing: 8),
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            counterText: "",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _kodOnayla, child: const Text("Devam et")),
        TextButton(
          onPressed: _mesgul ? null : _kodIste,
          child: const Text("Kodu tekrar gonder"),
        ),
      ];

  List<Widget> _profilAdimi() {
    final buYil = DateTime.now().year;
    return [
      const Text("Seni taniyalim",
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 24),
      TextField(
        controller: _ad,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: "Adin",
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<int>(
        initialValue: _dogumYili,
        decoration: const InputDecoration(
          labelText: "Dogum yili",
          border: OutlineInputBorder(),
        ),
        items: [
          for (var y = buYil - 18; y >= buYil - 80; y--)
            DropdownMenuItem(value: y, child: Text("$y  (${buYil - y})")),
        ],
        onChanged: (v) => setState(() => _dogumYili = v),
      ),
      const SizedBox(height: 20),
      const Text("Cinsiyetin", style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      _secimSatiri(
        secili: _cinsiyet,
        secenekler: const {"kadin": "Kadin", "erkek": "Erkek", "diger": "Diger"},
        sec: (v) => setState(() => _cinsiyet = v),
      ),
      const SizedBox(height: 20),
      const Text("Kimi ariyorsun", style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      _secimSatiri(
        secili: _aranan,
        secenekler: const {"kadin": "Kadin", "erkek": "Erkek", "herkes": "Herkes"},
        sec: (v) => setState(() => _aranan = v),
      ),
      const SizedBox(height: 20),
      TextField(
        controller: _sehir,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: "Sehir",
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 28),
      FilledButton(
        onPressed: _mesgul ? null : _tamamla,
        child: Text(_mesgul ? "Hesap aciliyor..." : "Hesabi olustur"),
      ),
      const SizedBox(height: 12),
      const Text(
        "Hesap olusturarak kullanim kosullarini ve gizlilik politikasini kabul etmis olursun. "
        "Buluvo yalnizca 18 yas ve uzeri icindir.",
        style: TextStyle(fontSize: 12, color: Colors.black54),
        textAlign: TextAlign.center,
      ),
    ];
  }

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
                  onSelected: (_) => sec(e.key),
                ))
            .toList(),
      );
}
