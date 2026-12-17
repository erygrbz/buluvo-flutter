import "package:flutter/material.dart";

import "../api.dart";
import "../tema.dart";

/// Google ile giren ama profili olmayan kullanici icin tamamlama ekrani.
/// Kayit ekraninin son adimiyla ayni bilgileri ister.
class ProfilTamamlaEkrani extends StatefulWidget {
  final VoidCallback tamamlandi;
  const ProfilTamamlaEkrani({super.key, required this.tamamlandi});

  @override
  State<ProfilTamamlaEkrani> createState() => _ProfilTamamlaDurum();
}

class _ProfilTamamlaDurum extends State<ProfilTamamlaEkrani> {
  final _ad = TextEditingController();
  final _sehir = TextEditingController();
  final _ilce = TextEditingController();
  int? _yil;
  String? _cinsiyet;
  String? _aranan;
  bool _calisiyor = false;
  String? _hata;

  static const _cinsiyetler = {"kadin": "Kadin", "erkek": "Erkek", "diger": "Diger"};
  static const _arananlar = {"kadin": "Kadin", "erkek": "Erkek", "herkes": "Herkes"};

  @override
  void dispose() {
    _ad.dispose();
    _sehir.dispose();
    _ilce.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    setState(() {
      _calisiyor = true;
      _hata = null;
    });
    try {
      await Api.profilTamamla(
        ad: _ad.text.trim(),
        dogumYili: _yil ?? 0,
        cinsiyet: _cinsiyet ?? "",
        aranan: _aranan ?? "",
        sehir: _sehir.text.trim(),
        ilce: _ilce.text.trim(),
      );
      widget.tamamlandi();
    } on ApiHata catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } catch (_) {
      if (mounted) setState(() => _hata = "Baglanti kurulamadi.");
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  bool get _hazir =>
      _ad.text.trim().length >= 2 &&
      _yil != null &&
      _cinsiyet != null &&
      _aranan != null &&
      _sehir.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext baglam) {
    final buYil = DateTime.now().year;
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Profilini tamamla")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          const Text(
            "Seni destede gosterebilmemiz icin birkac bilgi yeterli.",
            style: TextStyle(color: blvGri, height: 1.4),
          ),
          const SizedBox(height: 22),
          TextField(
            controller: _ad,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: "Adin"),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: _yil,
            decoration: const InputDecoration(labelText: "Dogum yili"),
            items: [
              for (int y = buYil - 18; y >= buYil - 80; y--)
                DropdownMenuItem(value: y, child: Text("$y")),
            ],
            onChanged: (v) => setState(() => _yil = v),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _cinsiyet,
            decoration: const InputDecoration(labelText: "Cinsiyetin"),
            items: [
              for (final e in _cinsiyetler.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _cinsiyet = v),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _aranan,
            decoration: const InputDecoration(labelText: "Kimi ariyorsun"),
            items: [
              for (final e in _arananlar.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _aranan = v),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _sehir,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: "Sehir"),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ilce,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: "Ilce (istege bagli)"),
          ),
          if (_hata != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFDECEC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _hata!,
                style: const TextStyle(
                    color: Color(0xFFC02626), fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 24),
          BlvGecisButon(
            metin: "Buluvo'ya basla",
            mesgul: _calisiyor,
            basinca: _hazir && !_calisiyor ? _kaydet : null,
          ),
          const SizedBox(height: 14),
          const Text(
            "Buluvo yalnizca 18 yas ve uzeri icindir.",
            textAlign: TextAlign.center,
            style: TextStyle(color: blvSolukGri, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
