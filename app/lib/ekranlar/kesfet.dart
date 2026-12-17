import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "profil_detay.dart";

/// Kesfet: son eklenen onayli fotograflardan izgara.
class KesfetEkrani extends StatefulWidget {
  const KesfetEkrani({super.key});

  @override
  State<KesfetEkrani> createState() => KesfetEkraniDurum();
}

class KesfetEkraniDurum extends State<KesfetEkrani> {
  List<dynamic> _kisiler = const [];
  bool _yukleniyor = true;
  String? _hata;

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
                        padding: const EdgeInsets.all(10),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.74,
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

  Widget _kutu(Map<String, dynamic> k) {
    final url = Api.fotoUrl(k["foto"]);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProfilDetayEkrani(uyeId: k["id"].toString()))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null)
              CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: const Color(0xFFEFEAF5)),
                errorWidget: (_, __, ___) => Container(color: const Color(0xFFEFEAF5)),
              )
            else
              Container(color: const Color(0xFFEFEAF5)),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 18, 8, 7),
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
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
            if (k["model"] == true)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: blvMor, borderRadius: BorderRadius.circular(8)),
                  child: const Text("Buluvo",
                      style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
