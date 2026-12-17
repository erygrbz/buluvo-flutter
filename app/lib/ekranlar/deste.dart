import "dart:async";
import "dart:ui" show FontFeature;

import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";

import "../api.dart";
import "../tema.dart";
import "profil_detay.dart";
import "sohbet.dart";

/// Kaydir ekrani: ustte marka cubugu ve boost, ortada buyuk kart,
/// kart icinde ve altinda eylem dugmeleri.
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

  // Boost: kalan sure sunucudan gelir, uygulama kapatilip acilsa da devam eder.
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
    } catch (_) {
      // boost bilgisi alinamadiysa dugme sessizce kapali kalir
    }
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
        title: const Text("Boost"),
        content: Text(_boostHak > 0
            ? "Boost hakkindan 1 tanesi kullanilacak ve profilin bir sure one cikacak."
            : "$_boostUcret jeton karsiliginda profilin bir sure one cikacak."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgec")),
          FilledButton(onPressed: () => Navigator.pop(b, true), child: const Text("Baslat")),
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
      blvBildir(context, "Boost basladi, profilin one cikiyor.");
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Boost baslatilamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _boostIsliyor = false);
    }
  }

  /// Boost dugmesi. Genisligi sabit (96) - sayac azalirken dugme buyuyup kuculmez.
  Widget _boostDugmesi() {
    final acik = _boostKalan > 0;
    return Container(
      width: 96,
      height: 36,
      margin: const EdgeInsets.only(right: 16),
      decoration: BoxDecoration(
        color: acik ? blvPembe : blvPembe.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: acik || _boostIsliyor ? null : _boostBaslat,
          child: Center(
            child: _boostIsliyor
                ? const SizedBox(
                    height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bolt, color: acik ? Colors.white : blvPembe, size: 18),
                      const SizedBox(width: 2),
                      SizedBox(
                        width: 46,
                        child: Text(
                          acik ? _boostMetni : "Boost",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: acik ? Colors.white : blvPembe,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _getir({bool ilk = false}) async {
    if (ilk) setState(() { _yukleniyor = true; _hata = null; });
    try {
      final d = await Api.deste(limit: 10);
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
      setState(() { _yukleniyor = false; _hata = "Baglanti kurulamadi."; });
    }
  }

  Future<void> _karar(bool begen) async {
    if (_islemde || _kartlar.isEmpty) return;
    final kart = _kartlar.first;
    setState(() => _islemde = true);
    try {
      if (begen) {
        final d = await Api.begen(kart["id"].toString());
        if (!mounted) return;
        if (d["eslesme"] == true && d["sohbet"] != null) {
          _eslesmeGoster(kart, d["sohbet"].toString());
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
    } on ApiHata catch (h) {
      if (mounted) blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Islem tamamlanamadi.", hata: true);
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(gradient: blvGecis, shape: BoxShape.circle),
                child: const Icon(Icons.favorite, color: Colors.white, size: 34),
              ),
              const SizedBox(height: 16),
              const Text("Eslestiniz!",
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                "${kart["ad"] ?? "Bu kisi"} ile eslestiniz. Hemen yazmak ister misin?",
                textAlign: TextAlign.center,
                style: const TextStyle(color: blvGri, height: 1.4),
              ),
              const SizedBox(height: 22),
              BlvGecisButon(
                metin: "Mesaj yaz",
                basinca: () {
                  Navigator.pop(b);
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => SohbetEkrani(
                      sohbetId: sohbetId,
                      baslik: (kart["ad"] ?? "Sohbet").toString(),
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

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        titleSpacing: 16,
        title: const BlvLogo(boyut: 32),
        actions: [_boostDugmesi()],
      ),
      body: _govde(),
    );
  }

  Widget _govde() {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());
    if (_hata != null) return _bos(Icons.wifi_off, _hata!, "Yeniden dene");
    if (_kartlar.isEmpty) {
      return _bos(Icons.explore_off_outlined, "Su an bolgende gosterilecek kimse yok",
          "Yeniden yukle");
    }
    final kart = _kartlar.first;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: _kartGoster(kart),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BlvYuvarlakButon(
                simge: Icons.refresh,
                cap: 46,
                zemin: blvYuzey,
                simgeRengi: _gecilen.isEmpty ? blvCizgi : blvSolukGri,
                basinca: _gecilen.isEmpty ? null : _geriAl,
              ),
              const SizedBox(width: 18),
              BlvYuvarlakButon(
                simge: Icons.close,
                cap: 62,
                zemin: Colors.white,
                simgeRengi: const Color(0xFFC02626),
                basinca: _islemde ? null : () => _karar(false),
              ),
              const SizedBox(width: 18),
              BlvYuvarlakButon(
                simge: Icons.favorite,
                cap: 62,
                gecis: blvGecisYumusak,
                basinca: _islemde ? null : () => _karar(true),
              ),
              const SizedBox(width: 18),
              BlvYuvarlakButon(
                simge: Icons.chat_bubble,
                cap: 62,
                gecis: blvGecis,
                basinca: _islemde ? null : () => _karar(true),
              ),
            ],
          ),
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
              decoration: BoxDecoration(
                color: blvMor.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(simge, size: 38, color: blvMor),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(mesaj,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: blvGri, height: 1.5, fontSize: 15)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              child: OutlinedButton(onPressed: () => _getir(ilk: true), child: Text(dugme)),
            ),
          ],
        ),
      );

  Widget _kartGoster(Map<String, dynamic> kart) {
    final foto = Api.fotoUrl(kart["foto"]);
    final yer = [kart["ilce"], kart["sehir"]].where((x) => x != null && "$x".isNotEmpty).join(" · ");

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: blvGolge(y: 14, bulanik: 38),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (foto != null)
              CachedNetworkImage(
                imageUrl: foto,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: blvCizgi),
                errorWidget: (_, __, ___) => Container(
                  color: blvCizgi,
                  child: const Icon(Icons.person, size: 90, color: blvSolukGri),
                ),
              )
            else
              Container(
                color: blvCizgi,
                child: const Icon(Icons.person, size: 90, color: blvSolukGri),
              ),

            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE6000000)],
                ),
              ),
            ),

            // Profili ac oku
            Positioned(
              right: 16,
              bottom: 108,
              child: GestureDetector(
                onTap: () => _profilAc(kart),
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_upward, color: Colors.white, size: 22),
                ),
              ),
            ),

            Positioned(
              left: 20,
              right: 20,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${kart["ad"] ?? ""}${kart["yas"] != null ? " ${kart["yas"]}" : ""}",
                    style: const TextStyle(
                        color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  if (kart["niyet"] != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _niyet(kart["niyet"].toString()),
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  if (yer.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        const Icon(Icons.place, color: Colors.white70, size: 15),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(yer,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 13.5, fontWeight: FontWeight.w500)),
                        ),
                      ]),
                    ),
                  if ((kart["hakkinda"] ?? "").toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        kart["hakkinda"].toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _niyet(String n) {
    switch (n) {
      case "evlilik":
        return "Evlilik";
      case "ciddi_iliski":
        return "Ciddi iliski";
      case "arkadaslik":
        return "Arkadaslik";
      case "kisa_sureli":
        return "Kisa sureli";
      case "emin_degil":
        return "Henuz emin degil";
      default:
        return n;
    }
  }
}
