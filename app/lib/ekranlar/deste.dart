import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "sohbet.dart";

class DesteEkrani extends StatefulWidget {
  const DesteEkrani({super.key});

  @override
  State<DesteEkrani> createState() => _DesteEkraniDurum();
}

class _DesteEkraniDurum extends State<DesteEkrani> {
  final List<Map<String, dynamic>> _kartlar = [];
  bool _yukleniyor = true;
  bool _islemde = false;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _getir(ilk: true);
  }

  Future<void> _getir({bool ilk = false}) async {
    if (ilk) {
      setState(() {
        _yukleniyor = true;
        _hata = null;
      });
    }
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
      setState(() {
        _yukleniyor = false;
        _hata = h.mesaj;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        _hata = "Baglanti kurulamadi.";
      });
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
      setState(() => _kartlar.removeAt(0));
      // Deste azalinca arkadan besle
      if (_kartlar.length <= 2) _getir();
    } on ApiHata catch (h) {
      if (mounted) blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Islem tamamlanamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  void _eslesmeGoster(Map<String, dynamic> kart, String sohbetId) {
    showDialog<void>(
      context: context,
      builder: (b) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Eslestiniz!"),
        content: Text("${kart["ad"] ?? "Bu kisi"} ile eslestiniz. Hemen yazmak ister misin?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b), child: const Text("Sonra")),
          FilledButton(
            onPressed: () {
              Navigator.pop(b);
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SohbetEkrani(
                  sohbetId: sohbetId,
                  baslik: (kart["ad"] ?? "Sohbet").toString(),
                ),
              ));
            },
            child: const Text("Mesaj yaz"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("BULUVO",
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2)),
      ),
      body: _govde(),
    );
  }

  Widget _govde() {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());
    if (_hata != null) return _bos(Icons.wifi_off, _hata!, "Yeniden dene");
    if (_kartlar.isEmpty) {
      return _bos(Icons.explore_off_outlined, "Su an bolgende kimse yok", "Yeniden yukle");
    }
    final kart = _kartlar.first;
    return Column(
      children: [
        Expanded(child: Padding(padding: const EdgeInsets.all(16), child: _kartGoster(kart))),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _dugme(Icons.close, Colors.black54, () => _karar(false), "Gec"),
              _dugme(Icons.favorite, blvPembe, () => _karar(true), "Begen", buyuk: true),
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
            Icon(simge, size: 64, color: Colors.black26),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(mesaj,
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () => _getir(ilk: true), child: Text(dugme)),
          ],
        ),
      );

  Widget _kartGoster(Map<String, dynamic> kart) {
    final foto = Api.fotoUrl(kart["foto"]);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (foto != null)
            CachedNetworkImage(
              imageUrl: foto,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(color: const Color(0xFFEDE6F5)),
              errorWidget: (_, __, ___) => Container(
                color: const Color(0xFFEDE6F5),
                child: const Icon(Icons.person, size: 90, color: Colors.black26),
              ),
            )
          else
            Container(
              color: const Color(0xFFEDE6F5),
              child: const Icon(Icons.person, size: 90, color: Colors.black26),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xCC000000)],
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${kart["ad"] ?? ""}${kart["yas"] != null ? ", ${kart["yas"]}" : ""}",
                  style: const TextStyle(
                      color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700),
                ),
                if (kart["sehir"] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      const Icon(Icons.place_outlined, color: Colors.white70, size: 16),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          [kart["sehir"], kart["ilce"]].where((x) => x != null).join(" · "),
                          style: const TextStyle(color: Colors.white70),
                        ),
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
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dugme(IconData simge, Color renk, VoidCallback bas, String etiket, {bool buyuk = false}) {
    final olcu = buyuk ? 72.0 : 60.0;
    return Semantics(
      button: true,
      label: etiket,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 3,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _islemde ? null : bas,
          child: SizedBox(
            height: olcu,
            width: olcu,
            child: Icon(simge, color: renk, size: buyuk ? 36 : 30),
          ),
        ),
      ),
    );
  }
}
