import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "profil_detay.dart";
import "sohbet.dart";

/// Kesfet: son eklenen onayli fotograflardan izgara.
/// Her karttan dogrudan begeni gonderilebilir veya sohbet acilabilir.
class KesfetEkrani extends StatefulWidget {
  const KesfetEkrani({super.key});

  @override
  State<KesfetEkrani> createState() => KesfetEkraniDurum();
}

class KesfetEkraniDurum extends State<KesfetEkrani> {
  List<dynamic> _kisiler = const [];
  bool _yukleniyor = true;
  String? _hata;
  String? _islemdeki;

  @override
  void initState() {
    super.initState();
    yenile();
  }

  Future<void> yenile() async {
    try {
      final d = await Api.kesfet(limit: 48);
      if (!mounted) return;
      setState(() {
        _kisiler = (d["kisiler"] as List?) ?? const [];
        _yukleniyor = false;
        _hata = null;
      });
    } on ApiHata catch (e) {
      if (mounted) setState(() { _hata = e.mesaj; _yukleniyor = false; });
    } catch (_) {
      if (mounted) setState(() { _hata = "Baglanti kurulamadi."; _yukleniyor = false; });
    }
  }

  Future<void> _begen(Map<String, dynamic> k) async {
    final id = k["id"].toString();
    if (_islemdeki != null) return;
    setState(() => _islemdeki = id);
    try {
      final d = await Api.begen(id);
      if (!mounted) return;
      if (d["eslesme"] == true && d["sohbet"] != null) {
        blvBildir(context, "${k["ad"] ?? "Bu kisi"} ile eslestiniz!");
      } else {
        blvBildir(context, "Begenin gonderildi.");
      }
      setState(() => _kisiler = _kisiler.where((x) => (x as Map)["id"].toString() != id).toList());
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Begeni gonderilemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemdeki = null);
    }
  }

  Future<void> _mesaj(Map<String, dynamic> k) async {
    final id = k["id"].toString();
    if (_islemdeki != null) return;
    setState(() => _islemdeki = id);
    try {
      final d = await Api.sohbetBaslat(id);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        builder: (_) => SohbetEkrani(
          sohbetId: d["sohbet"].toString(),
          baslik: (k["ad"] ?? "Sohbet").toString(),
          foto: Api.fotoUrl(k["foto"]),
          kisiId: k["id"]?.toString(),
          mavi: k["model"] == true || k["dogrulanmis"] == true,
        ),
      ));
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Sohbet acilamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemdeki = null);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Kesfet")),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _hata != null
              ? _bos(_hata!, Icons.wifi_off)
              : _kisiler.isEmpty
                  ? _bos("Su an gosterilecek kimse yok.", Icons.search_off)
                  : RefreshIndicator(
                      onRefresh: yenile,
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.76,
                        ),
                        itemCount: _kisiler.length,
                        itemBuilder: (_, i) => _kutu(_kisiler[i] as Map<String, dynamic>),
                      ),
                    ),
    );
  }

  Widget _bos(String metin, IconData simge) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(simge, size: 54, color: blvSolukGri),
            const SizedBox(height: 12),
            Text(metin, style: const TextStyle(color: blvGri)),
            const SizedBox(height: 12),
            TextButton(onPressed: yenile, child: const Text("Tekrar dene")),
          ],
        ),
      );

  Widget _kucukDugme(IconData simge, Gradient gecis, VoidCallback? basinca) => Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          gradient: basinca == null ? null : gecis,
          color: basinca == null ? Colors.black.withValues(alpha: 0.45) : null,
          shape: BoxShape.circle,
          boxShadow: blvGolge(y: 3, bulanik: 10),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: basinca,
            child: Icon(simge, size: 22, color: basinca == null ? blvSolukGri : Colors.white),
          ),
        ),
      );

  Widget _kutu(Map<String, dynamic> k) {
    final url = Api.fotoUrl(k["foto"]);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProfilDetayEkrani(uyeId: k["id"].toString()))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null)
              CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: blvYuzey),
                errorWidget: (_, __, ___) => Container(color: blvYuzey),
              )
            else
              Container(color: blvYuzey),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 22, 10, 9),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xCC000000)],
                  ),
                ),
                child: Text(
                  "${k["ad"] ?? ""}${k["yas"] != null ? ", ${k["yas"]}" : ""}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: 44,
              child: Column(
                children: [
                  _kucukDugme(
                    Icons.favorite,
                    blvGecisYumusak,
                    _islemdeki == k["id"].toString() ? null : () => _begen(k),
                  ),
                  const SizedBox(height: 8),
                  _kucukDugme(
                    Icons.chat_bubble,
                    blvGecis,
                    _islemdeki == k["id"].toString() ? null : () => _mesaj(k),
                  ),
                ],
              ),
            ),
            if (k["model"] == true || k["dogrulanmis"] == true)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.verified, color: Color(0xFF3FA9F5), size: 19),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
