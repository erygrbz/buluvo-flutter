import "package:flutter/material.dart";
import "dart:async";

import "../api.dart";
import "../olcum.dart";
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
  String? _egitim;
  String? _medeni;
  int? _boy;
  final Set<String> _diller = {};
  String? _il;
  String? _ilce;
  bool _calisiyor = false;

  // Ilgi alanlari ve kisa sorular (sunucudan gelir)
  List<Map<String, dynamic>> _ilgiListesi = [];
  final Set<String> _secilenIlgi = {};
  List<Map<String, dynamic>> _sorular = [];
  final Map<String, TextEditingController> _cevap = {};
  int _tamamlanma = 0;
  int _esik = 80;
  bool _rozet = false;
  List<String> _eksikler = const [];
  bool _ekstraYukleniyor = true;

  static const _niyetler = {
    "evlilik": "Evlilik",
    "ciddi_iliski": "Ciddi ilişki",
    "arkadaslik": "Arkadaşlık",
    "kisa_sureli": "Kısa süreli",
    "emin_degil": "Emin değilim",
  };
  static const _arayislar = {"kadin": "Kadın", "erkek": "Erkek", "herkes": "Herkes"};

  static const _medeniDurumlar = {
    "bekar": "Bekâr",
    "bosanmis": "Boşanmış",
    "dul": "Dul",
  };

  static const _egitimler = {
    "lise": "Lise",
    "universite": "Üniversite",
    "yuksek_lisans": "Yüksek lisans",
    "doktora": "Doktora",
  };

  static const _dilSecenekleri = [
    "Turkce", "Ingilizce", "Almanca", "Fransizca", "Arapca",
    "Rusca", "Ispanyolca", "Italyanca", "Kurtce", "Azerice",
  ];

  /// Mavi tik icin eksik alanlarin okunabilir adlari.
  static const _eksikAdlari = {
    "first_name": "Ad",
    "birth_year": "Doğum yili",
    "gender": "Cinsiyet",
    "seeking": "Kimi arıyorsun",
    "city": "Şehir",
    "district": "İlçe",
    "bio": "Hakkimda",
    "occupation": "Meslek",
    "education": "Egitim",
    "height_cm": "Boy",
    "marital_status": "Medeni durum",
    "intent": "İlişki türü",
    "ilgi": "En az 3 ilgi alanı seç",
    "sorular": "Üç kısa soruyu da yanıtla",
    "fotograf": "En az 2 fotoğraf (Profil ekranından ekle)",
  };

  @override
  void initState() {
    super.initState();
    final p = widget.profil;
    _k = {
      for (final a in ["bio", "occupation"])
        a: TextEditingController(text: p[a]?.toString() ?? ""),
    };
    _niyet = _niyetler.containsKey(p["intent"]) ? p["intent"].toString() : null;
    _arayis = _arayislar.containsKey(p["seeking"]) ? p["seeking"].toString() : null;
    final e = p["education"]?.toString().trim() ?? "";
    _egitim = _egitimler.containsKey(e) ? e : null;
    final md = p["marital_status"]?.toString().trim() ?? "";
    _medeni = _medeniDurumlar.containsKey(md) ? md : null;
    final b = int.tryParse(p["height_cm"]?.toString() ?? "");
    _boy = (b != null && b >= 150 && b <= 200) ? b : null;
    for (final d in (p["languages"]?.toString() ?? "").split(",")) {
      final t = d.trim();
      if (t.isNotEmpty && _dilSecenekleri.contains(t)) _diller.add(t);
    }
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
        _eksikler = ((d["eksikler"] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();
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
        "education": _egitim ?? "",
        "city": _il ?? "",
        "district": _ilce ?? "",
        "languages": _diller.join(", "),
      };
      if (_boy != null) govde["height_cm"] = _boy;
      if (_niyet != null) govde["intent"] = _niyet;
      if (_arayis != null) govde["seeking"] = _arayis;
      if (_medeni != null) govde["marital_status"] = _medeni;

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
        unawaited(Olcum.profilTamamlandi(_tamamlanma));
        if (_rozet) unawaited(Olcum.maviTik());
        _eksikler = ((e["eksikler"] as List?) ?? const [])
            .map((x) => x.toString())
            .toList();
      });
      Navigator.of(context).pop(true);
      blvBildir(context, "Profil güncellendi.");
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Bağlantı kurulamadı.", hata: true);
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Profili düzenle")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        children: [
          _tamamlanmaKarti(),
          const SizedBox(height: 16),
          _alan("bio", "Hakkimda", satir: 4),
          _alan("occupation", "Meslek"),
          _secim<String>(
            etiket: "Egitim",
            deger: _egitim,
            secenekler: _egitimler,
            degisti: (v) => setState(() => _egitim = v),
          ),
          _secim<String>(
            etiket: "Medeni durum",
            deger: _medeni,
            secenekler: _medeniDurumlar,
            degisti: (v) => setState(() => _medeni = v),
          ),
          IlIlceSecici(
            il: _il,
            ilce: _ilce,
            degisti: (il, ilce) => setState(() {
              _il = il;
              _ilce = ilce;
            }),
          ),
          const SizedBox(height: 14),
          _dilSecimi(),
          const SizedBox(height: 14),
          _secim<int>(
            etiket: "Boy (cm)",
            deger: _boy,
            secenekler: {
              for (var b = 150; b <= 200; b++) b: "$b cm",
            },
            degisti: (v) => setState(() => _boy = v),
          ),
          _secim<String>(
            etiket: "Niyet",
            deger: _niyet,
            secenekler: _niyetler,
            degisti: (v) => setState(() => _niyet = v),
          ),
          _secim<String>(
            etiket: "Kimi arıyorsun",
            deger: _arayis,
            secenekler: _arayislar,
            degisti: (v) => setState(() => _arayis = v),
          ),
          const SizedBox(height: 18),
          _ilgiBolumu(),
          const SizedBox(height: 18),
          _soruBolumu(),
          const SizedBox(height: 10),
          const SizedBox(height: 12),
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
                ? "Profilin mavi tik aldı. Dolu profiller destede daha çok öne çıkar."
                : "Profilini %$_esik doldurduğunda adının yanında mavi tik görünür.",
            style: TextStyle(fontSize: 12.5, color: blvGri, height: 1.35),
          ),
          if (_eksikler.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_rozet ? "%100 için eksik kalanlar" : "Mavi tik için eksik kalanlar",
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w800, color: blvLacivert)),
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: _eksikler.map((e) {
                final ad = _eksikAdlari[e] ?? e;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: blvZemin,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: blvCizgi),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.radio_button_unchecked, size: 12, color: blvSolukGri),
                      const SizedBox(width: 5),
                      Text(ad, style: TextStyle(fontSize: 12, color: blvGri)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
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
        _baslik("İlgi alanların",
            alt: "En az 3 tane seç. Ortak ilgi alanları destede öne çıkar."),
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
        _baslik("Seni tanıyalım",
            alt: "Kısa cevaplar profilini canlandırır ve sohbet başlatmayı kolaylaştırır."),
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

  /// Tek secimli acilir liste. Her alan ayni gorunume sahip olsun diye ortak.
  Widget _secim<T>({
    required String etiket,
    required T? deger,
    required Map<T, String> secenekler,
    required void Function(T?) degisti,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<T>(
          initialValue: deger,
          isExpanded: true,
          dropdownColor: blvYuzey,
          iconEnabledColor: blvGri,
          menuMaxHeight: 320,
          style: TextStyle(color: blvLacivert, fontSize: 15),
          decoration: InputDecoration(labelText: etiket),
          items: [
            for (final e in secenekler.entries)
              DropdownMenuItem<T>(value: e.key, child: Text(e.value)),
          ],
          onChanged: degisti,
        ),
      );

  /// Diller: birden fazla secilebilir.
  Widget _dilSecimi() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _baslik("Diller", alt: "Konuştuğun dilleri seç."),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _dilSecenekleri.map((d) {
            final secili = _diller.contains(d);
            return GestureDetector(
              onTap: () => setState(() {
                if (secili) {
                  _diller.remove(d);
                } else {
                  _diller.add(d);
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
                  d,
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
