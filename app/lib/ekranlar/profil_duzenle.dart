import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "../yerler.dart";

/// Kendi profilini duzenleme. Sunucu yalnizca izin verilen alanlari kabul eder.
class ProfilDuzenleEkrani extends StatefulWidget {
  final Map<String, dynamic> profil;
  const ProfilDuzenleEkrani({super.key, required this.profil});

  @override
  State<ProfilDuzenleEkrani> createState() => _ProfilDuzenleDurum();
}

class _ProfilDuzenleDurum extends State<ProfilDuzenleEkrani> {
  late final Map<String, TextEditingController> _k;
  String? _niyet;
  String? _arayis;
  String? _il;
  String? _ilce;
  bool _gizli = false;
  bool _calisiyor = false;

  static const _niyetler = {
    "evlilik": "Evlilik",
    "ciddi_iliski": "Ciddi iliski",
    "arkadaslik": "Arkadaslik",
    "kisa_sureli": "Kisa sureli",
    "emin_degil": "Emin degilim",
  };
  static const _arayislar = {"kadin": "Kadin", "erkek": "Erkek", "herkes": "Herkes"};

  @override
  void initState() {
    super.initState();
    final p = widget.profil;
    _k = {
      for (final a in ["bio", "occupation", "education", "languages", "height_cm"])
        a: TextEditingController(text: p[a]?.toString() ?? ""),
    };
    _niyet = _niyetler.containsKey(p["intent"]) ? p["intent"].toString() : null;
    _arayis = _arayislar.containsKey(p["seeking"]) ? p["seeking"].toString() : null;
    _gizli = p["incognito"] == 1 || p["incognito"] == true;
    _il = (p["city"]?.toString().trim().isEmpty ?? true) ? null : p["city"].toString().trim();
    _ilce = (p["district"]?.toString().trim().isEmpty ?? true) ? null : p["district"].toString().trim();
  }

  @override
  void dispose() {
    for (final c in _k.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _kaydet() async {
    setState(() => _calisiyor = true);
    try {
      final govde = <String, dynamic>{
        "bio": _k["bio"]!.text.trim(),
        "occupation": _k["occupation"]!.text.trim(),
        "education": _k["education"]!.text.trim(),
        "city": _il ?? "",
        "district": _ilce ?? "",
        "languages": _k["languages"]!.text.trim(),
        "incognito": _gizli,
      };
      final boy = int.tryParse(_k["height_cm"]!.text.trim());
      if (boy != null) govde["height_cm"] = boy;
      if (_niyet != null) govde["intent"] = _niyet;
      if (_arayis != null) govde["seeking"] = _arayis;

      await Api.profilGuncelle(govde);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      blvBildir(context, "Profil guncellendi.");
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Baglanti kurulamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Profili duzenle")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        children: [
          _alan("bio", "Hakkimda", satir: 4),
          _alan("occupation", "Meslek"),
          _alan("education", "Egitim"),
          IlIlceSecici(
            il: _il,
            ilce: _ilce,
            degisti: (il, ilce) => setState(() {
              _il = il;
              _ilce = ilce;
            }),
          ),
          const SizedBox(height: 14),
          _alan("languages", "Diller"),
          _alan("height_cm", "Boy (cm)", sayi: true),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _niyet,
            decoration: const InputDecoration(labelText: "Niyet"),
            dropdownColor: blvYuzey,
            items: [for (final e in _niyetler.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _niyet = v),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _arayis,
            decoration: const InputDecoration(labelText: "Kimi ariyorsun"),
            dropdownColor: blvYuzey,
            items: [for (final e in _arayislar.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _arayis = v),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            value: _gizli,
            onChanged: (v) => setState(() => _gizli = v),
            title: const Text("Gizli gezinme"),
            subtitle: const Text("Profiline baktiginda karsi tarafa gorunmezsin."),
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _calisiyor ? null : _kaydet,
            child: _calisiyor
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text("Kaydet"),
          ),
        ],
      ),
    );
  }

  Widget _alan(String ad, String etiket, {int satir = 1, bool sayi = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: _k[ad],
          maxLines: satir,
          keyboardType: sayi ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: etiket),
        ),
      );
}
