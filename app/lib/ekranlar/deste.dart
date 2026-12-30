import "dart:async";
import "dart:ui" show FontFeature;

import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";

import "../api.dart";
import "../olcum.dart";
import "../tema.dart";
import "../yerler.dart";
import "jeton.dart";
import "vip.dart";
import "profil_detay.dart";
import "sohbet.dart";

/// Kaydir ekrani — Buluvo'nun kendi koyu tasarimi:
/// ustte BULUVO yazisi, altinda filtre ve boost yuvarlaklari,
/// tam ekran kart, kartin altinda dort eylem dugmesi.
class DesteEkrani extends StatefulWidget {
  const DesteEkrani({super.key});

  @override
  State<DesteEkrani> createState() => _DesteEkraniDurum();
}

class _DesteEkraniDurum extends State<DesteEkrani> {
  final List<Map<String, dynamic>> _kartlar = [];
  final List<Map<String, dynamic>> _gecilen = [];
  bool _yukleniyor = true;
  bool _islemde = false;
  String? _hata;

  // Suzgec
  int _yasMin = 18;
  int _yasMax = 65;
  String? _sehir;
  String? _niyet;
  int _mesafe = 201;      // 201 = "200+ km" = sinir yok
  String? _cinsiyet;      // null = hepsi, "kadin", "erkek"

  // Boost
  int _boostKalan = 0;
  int _boostUcret = 0;
  int _boostHak = 0;
  bool _boostIsliyor = false;
  Timer? _boostSayac;

  @override
  void initState() {
    super.initState();
    _getir(ilk: true);
    _boostGetir();
  }

  @override
  void dispose() {
    _boostSayac?.cancel();
    super.dispose();
  }

  // ---------- veri ----------

  String get _suzgecSorgu {
    final p = <String>["limit=10"];
    if (_yasMin > 18) p.add("yasMin=$_yasMin");
    if (_yasMax < 65) p.add("yasMax=$_yasMax");
    if ((_sehir ?? "").isNotEmpty) p.add("sehir=${Uri.encodeQueryComponent(_sehir!)}");
    if ((_niyet ?? "").isNotEmpty) p.add("niyet=$_niyet");
    if (_mesafe < 201) p.add("mesafe=$_mesafe");
    if ((_cinsiyet ?? "").isNotEmpty) p.add("cinsiyet=$_cinsiyet");
    return p.join("&");
  }

  Future<void> _getir({bool ilk = false}) async {
    if (ilk) setState(() { _yukleniyor = true; _hata = null; });
    try {
      final d = await Api.get("/v1/deste?$_suzgecSorgu");
      final gelen = (d["kartlar"] as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        final mevcut = _kartlar.map((k) => k["id"]).toSet();
        _kartlar.addAll(gelen.where((k) => !mevcut.contains(k["id"])));
        _yukleniyor = false;
      });
    } on ApiHata catch (h) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; _hata = h.mesaj; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; _hata = "Bağlantı kurulamadı."; });
    }
  }

  Future<void> _boostGetir() async {
    try {
      final d = await Api.boostDurum();
      if (!mounted) return;
      setState(() {
        _boostKalan = (d["kalan"] as num?)?.toInt() ?? 0;
        _boostUcret = (d["ucret"] as num?)?.toInt() ?? 0;
        _boostHak = (d["hak"] as num?)?.toInt() ?? 0;
      });
      _sayaciKur();
    } catch (_) {}
  }

  void _sayaciKur() {
    _boostSayac?.cancel();
    if (_boostKalan <= 0) return;
    _boostSayac = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _boostKalan = _boostKalan > 0 ? _boostKalan - 1 : 0);
      if (_boostKalan <= 0) t.cancel();
    });
  }

  String get _boostMetni {
    final dk = _boostKalan ~/ 60;
    final sn = _boostKalan % 60;
    return "$dk:${sn.toString().padLeft(2, "0")}";
  }

  Future<void> _boostBaslat() async {
    if (_boostIsliyor || _boostKalan > 0) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        backgroundColor: blvYuzey,
        title: const Text("Boost"),
        content: Text(_boostHak > 0
            ? "Boost hakkından 1 tanesi kullanılacak ve profilin bir süre öne çıkacak."
            : "$_boostUcret jeton karşılığında profilin bir süre öne çıkacak."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgeç")),
          FilledButton(onPressed: () => Navigator.pop(b, true), child: const Text("Başlat")),
        ],
      ),
    );
    if (onay != true) return;

    setState(() => _boostIsliyor = true);
    try {
      final d = await Api.boostBaslat();
      if (!mounted) return;
      setState(() {
        _boostKalan = (d["kalan"] as num?)?.toInt() ?? 0;
        _boostHak = (d["hak"] as num?)?.toInt() ?? 0;
      });
      _sayaciKur();
      blvBildir(context, "Boost başladı, profilin öne çıkıyor.");
    } on ApiHata catch (e) {
      if (!mounted) return;
      if (e.jetonYetersiz) {
        await blvJetonGerekli(context, e.mesaj);
      } else {
        blvBildir(context, e.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Boost başlatılamadı.", hata: true);
    } finally {
      if (mounted) setState(() => _boostIsliyor = false);
    }
  }

  // ---------- eylemler ----------

  /// Begeni sonrasi bilgilendirme. Jeton penceresi YALNIZCA bakiye
  /// yetmeyince (402) acilir; o durum _karar'daki catch'te ele alinir.
  /// Jeton varken begeni sessizce jetonla gider, kisa bildirim gosterilir.
  Future<void> _begeniHakki(Map<String, dynamic> d) async {
    if (!mounted) return;
    final harcanan = (d["harcanan"] as num?)?.toInt() ?? 0;
    if (harcanan > 0) {
      blvBildir(context, "Beğeni için $harcanan jeton kullanıldı.");
      return;
    }
    final kalan = (d["begeniKalan"] as num?)?.toInt();
    if (kalan == null) return;
    if (kalan <= 0) {
      blvBildir(context, "Bugünkü ücretsiz beğenilerin bitti; beğeniler artık jetonla devam eder.");
    } else if (kalan <= 3) {
      blvBildir(context, "Bugün $kalan ücretsiz beğenin kaldı.");
    }
  }

  Future<void> _karar(bool begen) async {
    if (_islemde || _kartlar.isEmpty) return;
    final kart = _kartlar.first;
    setState(() => _islemde = true);
    try {
      if (begen) {
        final d = await Api.begen(kart["id"].toString());
        unawaited(Olcum.begeni("deste"));
        if (!mounted) return;
        if (d["eslesme"] == true && d["sohbet"] != null) {
          unawaited(Olcum.eslesme());
          _eslesmeGoster(kart, d["sohbet"].toString());
        } else {
          await _begeniHakki(d);
        }
      } else {
        await Api.gec(kart["id"].toString());
      }
      if (!mounted) return;
      setState(() {
        _gecilen.add(_kartlar.removeAt(0));
        if (_gecilen.length > 5) _gecilen.removeAt(0);
      });
      if (_kartlar.length <= 2) _getir();
      unawaited(JetonDurum.tazele());
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        await blvJetonGerekli(context, h.mesaj);
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "İşlem tamamlanamadı.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  /// Super Like: VIP paketleriyle kazanilan hak harcanir.
  Future<void> _superBegen() async {
    if (_islemde || _kartlar.isEmpty) return;
    final kart = _kartlar.first;
    setState(() => _islemde = true);
    try {
      final d = await Api.superBegen(kart["id"].toString());
      if (!mounted) return;
      VipDurumu.superLike.value = (d["superLike"] as num?)?.toInt() ?? 0;
      if (d["sohbet"] != null) {
        _eslesmeGoster(kart, d["sohbet"].toString());
      } else {
        blvBildir(context, "Super Like gönderildi.");
      }
      setState(() {
        _gecilen.add(_kartlar.removeAt(0));
        if (_gecilen.length > 5) _gecilen.removeAt(0);
      });
      if (_kartlar.length <= 2) _getir();
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.kod == 402) {
        await blvVipGerekli(context, h.mesaj);
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "İşlem tamamlanamadı.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  /// Kart uzerinden hizli mesaj: ekrandan ayrilmadan kucuk bir pencerede yazilir.
  Future<void> _mesajYaz() async {
    if (_islemde || _kartlar.isEmpty) return;
    final kart = Map<String, dynamic>.from(_kartlar.first);
    final ad = (kart["ad"] ?? "Bu kişi").toString();
    final yazi = TextEditingController();
    bool gidiyor = false;

    final sonuc = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: blvYuzey,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (b) => StatefulBuilder(
        builder: (b2, yenile) => Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(b2).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                      color: blvCizgi, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: blvCizgi,
                    backgroundImage: Api.fotoUrl(kart["foto"]) != null
                        ? NetworkImage(Api.fotoUrl(kart["foto"])!)
                        : null,
                    child: Api.fotoUrl(kart["foto"]) == null
                        ? Icon(Icons.person, size: 20, color: blvSolukGri)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text("$ad kişisine mesaj",
                        style: const TextStyle(
                            fontSize: 16.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: yazi,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: "Merhaba! Nasıl gidiyor?",
                  counterText: "",
                ),
              ),
              const SizedBox(height: 14),
              BlvGecisButon(
                metin: gidiyor ? "Gonderiliyor..." : "Gönder",
                basinca: gidiyor
                    ? null
                    : () {
                        final m = yazi.text.trim();
                        if (m.isEmpty) return;
                        yenile(() => gidiyor = true);
                        Navigator.pop(b2, m);
                      },
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(b2, "__sohbet__"),
                  child: const Text("Sohbeti aç"),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    yazi.dispose();
    if (sonuc == null || !mounted) return;

    setState(() => _islemde = true);
    try {
      final d = await Api.sohbetBaslat(kart["id"].toString());
      final sohbetId = d["sohbet"].toString();
      if (sonuc == "__sohbet__") {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
          builder: (_) => SohbetEkrani(
            sohbetId: sohbetId,
            baslik: ad,
            foto: Api.fotoUrl(kart["foto"]),
            kisiId: kart["id"]?.toString(),
            mavi: kart["dogrulanmis"] == true || kart["model"] == true,
          ),
        ));
      } else {
        await Api.mesajGonder(sohbetId, sonuc);
        await JetonDurum.tazele();
        if (mounted) blvBildir(context, "Mesajın $ad kişisine gönderildi.");
      }
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        await blvJetonGerekli(
            context, "Mesaj göndermek için jetonun yetmiyor. Hemen jeton alabilirsin.");
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Mesaj gönderilemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  void _geriAl() {
    if (_gecilen.isEmpty) return;
    setState(() => _kartlar.insert(0, _gecilen.removeLast()));
  }

  void _profilAc(Map<String, dynamic> kart) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ProfilDetayEkrani(uyeId: kart["id"].toString()),
    ));
  }

  void _eslesmeGoster(Map<String, dynamic> kart, String sohbetId) {
    showDialog<void>(
      context: context,
      builder: (b) => Dialog(
        backgroundColor: blvYuzey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(gradient: blvGecisYumusak, shape: BoxShape.circle),
                child: const Icon(Icons.favorite, color: Colors.white, size: 34),
              ),
              const SizedBox(height: 16),
              const Text("Eşleştiniz!",
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                "${kart["ad"] ?? "Bu kisi"} ile eşleştiniz. Hemen yazmak ister misin?",
                textAlign: TextAlign.center,
                style: TextStyle(color: blvGri, height: 1.4),
              ),
              const SizedBox(height: 22),
              BlvGecisButon(
                metin: "Mesaj yaz",
                basinca: () {
                  Navigator.pop(b);
                  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
                    builder: (_) => SohbetEkrani(
                      sohbetId: sohbetId,
                      baslik: (kart["ad"] ?? "Sohbet").toString(),
                      kisiId: kart["id"]?.toString(),
                      mavi: kart["dogrulanmis"] == true || kart["model"] == true,
                    ),
                  ));
                },
              ),
              TextButton(onPressed: () => Navigator.pop(b), child: const Text("Sonra")),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- suzgec ----------

  Future<void> _suzgecAc() async {
    int yasMin = _yasMin;
    int yasMax = _yasMax;
    String? sehir = _sehir;
    String? niyet = _niyet;
    int mesafe = _mesafe;
    String? cinsiyet = _cinsiyet;

    String mesafeYazi(int m) => m >= 201 ? "200+ km" : "$m km";

    final sonuc = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: blvYuzey,
      barrierColor: Colors.black54,
      elevation: 0,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (b) => StatefulBuilder(
        builder: (b2, yenile) {
          Widget baslik(String t) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(t,
                    style: TextStyle(
                        color: blvGri, fontSize: 13, fontWeight: FontWeight.w700)),
              );

          Widget secenek(String etiket, bool secili, VoidCallback basinca) => Expanded(
                child: GestureDetector(
                  onTap: basinca,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: secili ? blvPembe : blvZemin,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: secili ? blvPembe : blvCizgi),
                    ),
                    child: Text(
                      etiket,
                      style: TextStyle(
                        color: secili ? Colors.white : blvGri,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              );

          return Container(
            decoration: BoxDecoration(
              color: blvYuzey,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding:
                EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(b2).viewInsets.bottom + 22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                          color: blvCizgi, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text("Filtre",
                      style: TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w800, color: blvLacivert)),
                  const SizedBox(height: 20),
                  baslik("Kimi arıyorsun"),
                  Row(
                    children: [
                      secenek("Kadın", cinsiyet == "kadin",
                          () => yenile(() => cinsiyet = "kadin")),
                      const SizedBox(width: 8),
                      secenek("Erkek", cinsiyet == "erkek",
                          () => yenile(() => cinsiyet = "erkek")),
                      const SizedBox(width: 8),
                      secenek("Hepsi", cinsiyet == null, () => yenile(() => cinsiyet = null)),
                    ],
                  ),
                  const SizedBox(height: 22),
                  baslik("Yaş aralığı"),
                  Text("$yasMin - $yasMax",
                      style: TextStyle(
                          color: blvLacivert, fontSize: 16, fontWeight: FontWeight.w700)),
                  RangeSlider(
                    values: RangeValues(yasMin.toDouble(), yasMax.toDouble()),
                    min: 18,
                    max: 65,
                    divisions: 47,
                    labels: RangeLabels("$yasMin", "$yasMax"),
                    onChanged: (v) => yenile(() {
                      yasMin = v.start.round();
                      yasMax = v.end.round();
                    }),
                  ),
                  const SizedBox(height: 10),
                  baslik("Mesafe"),
                  Text(mesafeYazi(mesafe),
                      style: TextStyle(
                          color: blvLacivert, fontSize: 16, fontWeight: FontWeight.w700)),
                  Slider(
                    value: mesafe.toDouble(),
                    min: 1,
                    max: 201,
                    divisions: 200,
                    label: mesafeYazi(mesafe),
                    onChanged: (v) => yenile(() => mesafe = v.round()),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("1 km", style: TextStyle(color: blvSolukGri, fontSize: 12)),
                      Text("200+ km", style: TextStyle(color: blvSolukGri, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  baslik("Şehir"),
                  // Il/ilce secimi + "Konumumu bul" dugmesi (kayit ekraniyla ayni).
                  IlIlceSecici(
                    il: sehir,
                    ilce: null,
                    degisti: (il, ilce) => yenile(() => sehir = il),
                  ),
                  if ((sehir ?? "").isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => yenile(() => sehir = null),
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text("Şehir süzgecini kaldır"),
                      ),
                    ),
                  const SizedBox(height: 20),
                  baslik("Niyet"),
                  DropdownButtonFormField<String>(
                    initialValue: niyet,
                    isExpanded: true,
                    dropdownColor: blvYuzey,
                    iconEnabledColor: blvGri,
                    style: TextStyle(color: blvLacivert, fontSize: 15),
                    decoration: InputDecoration(filled: true, fillColor: blvZemin),
                    items: const [
                      DropdownMenuItem(value: null, child: Text("Hepsi")),
                      DropdownMenuItem(value: "evlilik", child: Text("Evlilik")),
                      DropdownMenuItem(value: "ciddi_iliski", child: Text("Ciddi ilişki")),
                      DropdownMenuItem(value: "arkadaslik", child: Text("Arkadaşlık")),
                      DropdownMenuItem(value: "kisa_sureli", child: Text("Kısa süreli")),
                    ],
                    onChanged: (v) => yenile(() => niyet = v),
                  ),
                  const SizedBox(height: 24),
                  BlvGecisButon(metin: "Uygula", basinca: () => Navigator.pop(b2, true)),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: () => yenile(() {
                        yasMin = 18;
                        yasMax = 65;
                        sehir = null;
                        niyet = null;
                        mesafe = 201;
                        cinsiyet = null;
                      }),
                      child: const Text("Filtreyi temizle"),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (sonuc != true) return;
    setState(() {
      _yasMin = yasMin;
      _yasMax = yasMax;
      _sehir = (sehir ?? "").isEmpty ? null : sehir;
      _niyet = niyet;
      _mesafe = mesafe;
      _cinsiyet = cinsiyet;
      _kartlar.clear();
      _gecilen.clear();
    });
    _getir(ilk: true);
  }

  /// Alt menu artik icerigin uzerine binmiyor (Kabuk: extendBody false),
  /// bu yuzden govde zaten menunun ustunde bitiyor; kucuk bir nefes payi yeter.
  double get _altGuvenli => 14;

  bool get _suzgecAcikMi =>
      _yasMin > 18 ||
      _yasMax < 65 ||
      (_sehir ?? "").isNotEmpty ||
      (_niyet ?? "").isNotEmpty ||
      _mesafe < 201 ||
      (_cinsiyet ?? "").isNotEmpty;

  // ---------- gorunum ----------

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      body: _govde(),
    );
  }

  Widget _ustCubuk() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  "BULUVO",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
              ),
              const JetonRozeti(koyuZemin: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _yuvarlak(
                simge: Icons.tune,
                vurgulu: _suzgecAcikMi,
                basinca: _suzgecAc,
              ),
              const SizedBox(width: 14),
              _boostYuvarlak(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _yuvarlak({required IconData simge, required VoidCallback basinca, bool vurgulu = false}) {
    return Material(
      color: vurgulu ? blvPembe.withValues(alpha: 0.28) : Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: basinca,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(simge, color: vurgulu ? blvPembe : Colors.white, size: 21),
        ),
      ),
    );
  }

  Widget _boostYuvarlak() {
    final acik = _boostKalan > 0;
    if (!acik) {
      return Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _boostIsliyor ? null : _boostBaslat,
          child: SizedBox(
            width: 46,
            height: 46,
            child: _boostIsliyor
                ? Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator(strokeWidth: 2, color: blvPembe))
                : Icon(Icons.bolt, color: blvPembe, size: 22),
          ),
        ),
      );
    }
    // Boost acikken sayac gosterilir; genislik sabit, sayi daralip genislemez.
    return Container(
      height: 46,
      width: 104,
      decoration: BoxDecoration(
        gradient: blvGecisYumusak,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.bolt, color: Colors.white, size: 19),
          const SizedBox(width: 2),
          SizedBox(
            width: 52,
            child: Text(
              _boostMetni,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _govde() {
    Widget icerik;
    if (_yukleniyor) {
      icerik = const Center(child: CircularProgressIndicator());
    } else if (_hata != null) {
      icerik = _bos(Icons.wifi_off, _hata!, "Yeniden dene");
    } else if (_kartlar.isEmpty) {
      icerik = _bos(
          Icons.explore_off_outlined,
          _suzgecAcikMi
              ? "Filtrene uyan kimse kalmadı. Filtreyi genişletmeyi dene."
              : "Şu an bölgende gösterilecek kimse yok",
          "Yeniden yükle");
    } else {
      icerik = _kartGoster(_kartlar.first);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        icerik,
        if (_kartlar.isNotEmpty && !_yukleniyor && _hata == null)
          Positioned(left: 0, right: 0, bottom: _altGuvenli, child: _eylemler()),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(bottom: false, child: _ustCubuk()),
        ),
      ],
    );
  }

  Widget _eylemler() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        BlvYuvarlakButon(
          simge: Icons.refresh,
          cap: 46,
          zemin: const Color(0xFF3A3346),
          simgeRengi: _gecilen.isEmpty ? blvCizgi : blvSolukGri,
          basinca: _gecilen.isEmpty ? null : _geriAl,
        ),
        const SizedBox(width: 16),
        BlvYuvarlakButon(
          simge: Icons.close,
          cap: 62,
          zemin: Colors.white,
          simgeRengi: const Color(0xFFE0393C),
          basinca: _islemde ? null : () => _karar(false),
        ),
        const SizedBox(width: 12),
        ValueListenableBuilder<int>(
          valueListenable: VipDurumu.superLike,
          builder: (b, hak, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              BlvYuvarlakButon(
                simge: Icons.star,
                cap: 50,
                zemin: const Color(0xFFF4C96B),
                simgeRengi: const Color(0xFF3A0E24),
                basinca: _islemde ? null : _superBegen,
              ),
              if (hak > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: blvPembe,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text("$hak",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        BlvYuvarlakButon(
          simge: Icons.favorite,
          cap: 62,
          gecis: blvGecisYumusak,
          basinca: _islemde ? null : () => _karar(true),
        ),
        const SizedBox(width: 16),
        BlvYuvarlakButon(
          simge: Icons.chat_bubble,
          cap: 62,
          gecis: blvGecis,
          basinca: _islemde ? null : _mesajYaz,
        ),
      ],
    );
  }

  Widget _bos(IconData simge, String mesaj, String dugme) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: blvYuzey, shape: BoxShape.circle),
              child: Icon(simge, size: 38, color: blvPembe),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(mesaj,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: blvGri, height: 1.5, fontSize: 15)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              child: OutlinedButton(onPressed: () => _getir(ilk: true), child: Text(dugme)),
            ),
          ],
        ),
      );

  Widget _kartGoster(Map<String, dynamic> kart) {
    final foto = Api.fotoUrl(kart["foto"]);
    final yer = [kart["ilce"], kart["sehir"]]
        .where((x) => x != null && "$x".isNotEmpty)
        .join(" · ");

    return Stack(
      fit: StackFit.expand,
      children: [
        if (foto != null)
          CachedNetworkImage(
            imageUrl: foto,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(color: blvYuzey),
            errorWidget: (_, __, ___) => Container(
              color: blvYuzey,
              child: Icon(Icons.person, size: 90, color: blvSolukGri),
            ),
          )
        else
          Container(
            color: blvYuzey,
            child: Icon(Icons.person, size: 90, color: blvSolukGri),
          ),

        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.center,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xF2000000)],
            ),
          ),
        ),

        // Kartin her yerine dokunmak profili acar. Eskiden yalnizca sag alttaki
        // ok dugmesi actigi icin kullanicilar fotografa dokunup tepki alamiyordu.
        // Bu katmandan SONRA gelen cocuklar (ok dugmesi, bilgi sutunu) ustte
        // kaldigi icin kendi dokunuslarini kaybetmez.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _profilAc(kart),
          child: const SizedBox.expand(),
        ),

        Positioned(
          right: 14,
          bottom: _altGuvenli + 14,
          child: GestureDetector(
            onTap: () => _profilAc(kart),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_upward, color: Colors.white, size: 22),
            ),
          ),
        ),

        Positioned(
          left: 18,
          right: 18,
          bottom: _altGuvenli + 58,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: "${kart["ad"] ?? ""}",
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (kart["yas"] != null)
                          TextSpan(
                            text: " ${kart["yas"]}",
                            style: const TextStyle(fontWeight: FontWeight.w400),
                          ),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 32),
                    ),
                  ),
                  if (kart["dogrulanmis"] == true) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.verified, color: Color(0xFF3FA9F5), size: 20),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (kart["yeni"] == true) _etiket("Yeni üye", nokta: const Color(0xFF3DD68C)),
                  if (kart["uyum"] != null) _etiket("%${kart["uyum"]} uyum"),
                  if (kart["niyet"] != null) _etiket(_niyetAdi(kart["niyet"].toString())),
                  if (kart["meslek"] != null && "${kart["meslek"]}".isNotEmpty)
                    _etiket(kart["meslek"].toString()),
                  if (kart["boy"] != null) _etiket("${kart["boy"]} cm"),
                ],
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _profilAc(kart),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sort, color: Colors.white70, size: 16),
                    SizedBox(width: 7),
                    Text("Temel Bilgiler ve Yaşam Tarzı",
                        style: TextStyle(
                            color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              if (yer.isNotEmpty) ...[
                const SizedBox(height: 8),
                _etiket(yer, simge: Icons.place),
              ],
              if ((kart["hakkinda"] ?? "").toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  kart["hakkinda"].toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.35),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _etiket(String metin, {IconData? simge, Color? nokta}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (nokta != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: nokta, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            if (simge != null) ...[
              Icon(simge, color: Colors.white70, size: 14),
              const SizedBox(width: 5),
            ],
            Text(metin,
                style: const TextStyle(
                    color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  String _niyetAdi(String n) {
    switch (n) {
      case "evlilik":
        return "Evlilik";
      case "ciddi_iliski":
        return "Ciddi ilişki";
      case "arkadaslik":
        return "Arkadaşlık";
      case "kisa_sureli":
        return "Kısa süreli";
      case "emin_degil":
        return "Henüz emin değil";
      default:
        return n;
    }
  }
}
