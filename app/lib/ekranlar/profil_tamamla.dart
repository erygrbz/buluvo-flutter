import "package:flutter/material.dart";

import "dart:async";

import "../api.dart";
import "../olcum.dart";
import "../tema.dart";
import "../yerler.dart";

/// Google ile giren ama profili olmayan kullanici icin tamamlama ekrani.
class ProfilTamamlaEkrani extends StatefulWidget {
  final VoidCallback tamamlandi;
  const ProfilTamamlaEkrani({super.key, required this.tamamlandi});

  @override
  State<ProfilTamamlaEkrani> createState() => _ProfilTamamlaDurum();
}

class _ProfilTamamlaDurum extends State<ProfilTamamlaEkrani> {
  final _ad = TextEditingController();
  int? _gun;
  int? _ay;
  int? _yil;
  String? _il;
  String? _ilce;
  String? _cinsiyet;
  String? _aranan;
  bool _calisiyor = false;
  String? _hata;

  static const _cinsiyetler = {"kadin": "Kadın", "erkek": "Erkek", "diger": "Diğer"};
  static const _arananlar = {"kadin": "Kadın", "erkek": "Erkek", "herkes": "Herkes"};

  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  bool get _hazir =>
      _ad.text.trim().length >= 2 &&
      _yil != null &&
      _gun != null &&
      _ay != null &&
      _cinsiyet != null &&
      _aranan != null &&
      _il != null;

  Future<void> _kaydet() async {
    setState(() {
      _calisiyor = true;
      _hata = null;
    });
    try {
      String ikiHane(int n) => n.toString().padLeft(2, "0");
      await Api.profilTamamla(
        ad: _ad.text.trim(),
        dogumYili: _yil!,
        cinsiyet: _cinsiyet ?? "",
        aranan: _aranan ?? "",
        sehir: _il ?? "",
        ilce: _ilce,
        dogumTarihi: "$_yil-${ikiHane(_ay!)}-${ikiHane(_gun!)}",
      );
      unawaited(Olcum.kayitTamamlandi("google"));
      if (!mounted) return;
      // Bu ekran Navigator yiginina push edilmisti; kok sayfa degisse bile
      // ustte kalip ekrani kilitliyordu. Once kapat, sonra oturumu ac.
      Navigator.of(context).pop();
      widget.tamamlandi();
    } on ApiHata catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } catch (_) {
      if (mounted) setState(() => _hata = "Bağlantı kurulamadı.");
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Profilini tamamla")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Text(
            "Seni destede gösterebilmemiz için birkaç bilgi yeterli.",
            style: TextStyle(color: blvGri, height: 1.4),
          ),
          const SizedBox(height: 22),
          TextField(
            controller: _ad,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: "Adın",
              prefixIcon: Icon(Icons.badge_outlined, color: blvSolukGri),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const Text("Doğum tarihin", style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          DogumTarihiSecici(
            gun: _gun,
            ay: _ay,
            yil: _yil,
            degisti: (g, a, y) => setState(() {
              _gun = g;
              _ay = a;
              _yil = y;
            }),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _cinsiyet,
            decoration: const InputDecoration(labelText: "Cinsiyetin"),
            dropdownColor: blvYuzey,
            items: [
              for (final e in _cinsiyetler.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _cinsiyet = v),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _aranan,
            decoration: const InputDecoration(labelText: "Kimi arıyorsun"),
            dropdownColor: blvYuzey,
            items: [
              for (final e in _arananlar.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _aranan = v),
          ),
          const SizedBox(height: 18),
          const Text("Nerede yaşıyorsun", style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          IlIlceSecici(
            il: _il,
            ilce: _ilce,
            degisti: (il, ilce) => setState(() {
              _il = il;
              _ilce = ilce;
            }),
          ),
          if (_hata != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0x33C02626),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x66E05A5A)),
              ),
              child: Text(
                _hata!,
                style: const TextStyle(
                    color: Color(0xFFFF8A8A), fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 24),
          BlvGecisButon(
            metin: "Buluvo'ya başla",
            mesgul: _calisiyor,
            basinca: _hazir && !_calisiyor ? _kaydet : null,
          ),
          const SizedBox(height: 14),
          Text(
            "Buluvo yalnızca 18 yaş ve üzeri içindir.",
            textAlign: TextAlign.center,
            style: TextStyle(color: blvSolukGri, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
