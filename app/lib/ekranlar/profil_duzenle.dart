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

  // Ilgi alanlari ve kisa sorular (sunucudan gelir)
  List<Map<String, dynamic>> _ilgiListesi = [];
  final Set<String> _secilenIlgi = {};
  List<Map<String, dynamic>> _sorular = [];
  final Map<String, TextEditingController> _cevap = {};
  int _tamamlanma = 0;
  int _esik = 80;
  bool _rozet = false;
  bool _ekstraYukleniyor = true;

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
    _ekstraGetir();
  }

  Future<void> _ekstraGetir() async {
    try {
      final d = await Api.profilEkstra();
      if (!mounted) return;
      setState(() {
        _ilgiListesi = ((d["ilgiler"] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        _secilenIlgi
          ..clear()
          ..addAll(((d["secilen"] as List?) ?? const []).map((e) => e.toString()));
        _sorular = ((d["sorular"] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        for (final q in _sorular) {
          final kod = q["kod"].toString();
          _cevap[kod] = TextEditingController(text: (q["cevap"] ?? "").toString());
        }
        _tamamlanma = (d["tamamlanma"] as num?)?.toInt() ?? 0;
        _esik = (d["esik"] as num?)?.toInt() ?? 80;
        _rozet = d["rozet"] == true;
        _ekstraYukleniyor = false;
      });
    } catch (_) {
      if (mounted) setState(() => _ekstraYukleniyor = false);
    }
  }

  @override
  void dispose() {
    for (final c in _k.values) {
      c.dispose();
    }
    for (final c in _cevap.values) {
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
      final e = await Api.profilEkstraYaz(
        ilgiler: _secilenIlgi.toList(),
        cevaplar: {
          for (final q in _sorular) q["kod"].toString(): _cevap[q["kod"].toString()]?.text ?? "",
        },
      );
      if (!mounted) return;
      setState(() {
        _tamamlanma = (e["tamamlanma"] as num?)?.toInt() ?? _tamamlanma;
        _rozet = e["rozet"] == true;
      });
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
          _tamamlanmaKarti(),
          const SizedBox(height: 16),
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
          const SizedBox(height: 18),
          _ilgiBolumu(),
          const SizedBox(height: 18),
          _soruBolumu(),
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

  Widget _baslik(String t, {String? alt}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t,
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: blvLacivert)),
            if (alt != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(alt,
                    style: TextStyle(fontSize: 12.5, color: blvGri, height: 1.35)),
              ),
          ],
        ),
      );

  /// Profil ne kadar dolu ve mavi tike ne kadar kaldi.
  Widget _tamamlanmaKarti() {
    final oran = (_tamamlanma.clamp(0, 100)) / 100;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: blvYuzey,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: blvCizgi),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _rozet ? "Profilin tamam" : "Profil tamamlanma",
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              if (_rozet) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified, color: Color(0xFF3FA9F5), size: 18),
              ],
              const Spacer(),
              Text("%$_tamamlanma",
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15, color: blvPembe)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _ekstraYukleniyor ? null : oran,
              minHeight: 7,
              backgroundColor: blvCizgi,
              valueColor: AlwaysStoppedAnimation<Color>(blvPembe),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _rozet
                ? "Profilin mavi tik aldi. Dolu profiller destede daha cok one cikar."
                : "Profilini %$_esik doldurdugunda adinin yaninda mavi tik gorunur.",
            style: TextStyle(fontSize: 12.5, color: blvGri, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _ilgiBolumu() {
    if (_ekstraYukleniyor) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: SizedBox(
              height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.2)),
        ),
      );
    }
    if (_ilgiListesi.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _baslik("Ilgi alanlarin",
            alt: "En az 3 tane sec. Ortak ilgi alanlari destede one cikar."),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _ilgiListesi.map((i) {
            final kod = i["kod"].toString();
            final secili = _secilenIlgi.contains(kod);
            return GestureDetector(
              onTap: () => setState(() {
                if (secili) {
                  _secilenIlgi.remove(kod);
                } else if (_secilenIlgi.length < 20) {
                  _secilenIlgi.add(kod);
                }
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 130),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: secili ? blvPembe : blvYuzey,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: secili ? blvPembe : blvCizgi),
                ),
                child: Text(
                  (i["ad"] ?? kod).toString(),
                  style: TextStyle(
                    color: secili ? Colors.white : blvGri,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _soruBolumu() {
    if (_ekstraYukleniyor || _sorular.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _baslik("Seni taniyalim",
            alt: "Kisa cevaplar profilini canlandirir ve sohbet baslatmayi kolaylastirir."),
        for (final q in _sorular)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: TextField(
              controller: _cevap[q["kod"].toString()],
              maxLines: 2,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: (q["soru"] ?? "").toString(),
                hintText: (q["ipucu"] ?? "").toString(),
                counterText: "",
              ),
            ),
          ),
      ],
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
