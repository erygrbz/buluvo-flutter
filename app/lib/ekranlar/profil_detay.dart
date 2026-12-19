import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "sohbet.dart";

/// Baska bir uyenin profili: fotograflar, bilgiler, engelle ve sikayet.
class ProfilDetayEkrani extends StatefulWidget {
  final String uyeId;
  const ProfilDetayEkrani({super.key, required this.uyeId});

  @override
  State<ProfilDetayEkrani> createState() => _ProfilDetayDurum();
}

class _ProfilDetayDurum extends State<ProfilDetayEkrani> {
  Map<String, dynamic>? _d;
  bool _yukleniyor = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final d = await Api.profil(widget.uyeId);
      if (mounted) setState(() { _d = d; _yukleniyor = false; });
    } on ApiHata catch (e) {
      if (mounted) setState(() { _hata = e.mesaj; _yukleniyor = false; });
    } catch (_) {
      if (mounted) setState(() { _hata = "Baglanti kurulamadi."; _yukleniyor = false; });
    }
  }

  Future<void> _engelle() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        title: const Text("Engelle"),
        content: const Text("Bu kisi seni goremeyecek ve aranizdaki sohbet kapanacak. Emin misin?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgec")),
          FilledButton(onPressed: () => Navigator.pop(b, true), child: const Text("Engelle")),
        ],
      ),
    );
    if (onay != true) return;
    try {
      await Api.engelle(widget.uyeId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      blvBildir(context, "Kisi engellendi.");
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    }
  }

  Future<void> _sikayet() async {
    const sebepler = {
      "sahte_profil": "Sahte profil",
      "taciz": "Taciz veya hakaret",
      "dolandiricilik": "Dolandiricilik",
      "uygunsuz_icerik": "Uygunsuz icerik",
      "resit_degil": "Resit degil",
      "diger": "Diger",
    };
    final secim = await showModalBottomSheet<String>(
      context: context,
      builder: (b) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text("Sikayet sebebi", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            for (final e in sebepler.entries)
              ListTile(title: Text(e.value), onTap: () => Navigator.pop(b, e.key)),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (secim == null) return;
    try {
      await Api.sikayet(widget.uyeId, secim, "");
      if (mounted) blvBildir(context, "Sikayetin ekibimize iletildi.");
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    }
  }

  bool _islemde = false;

  Future<void> _begen() async {
    if (_islemde) return;
    setState(() => _islemde = true);
    try {
      final d = await Api.begen(widget.uyeId);
      if (!mounted) return;
      blvBildir(context, d["eslesme"] == true ? "Eslestiniz!" : "Begenin gonderildi.");
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Begeni gonderilemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  Future<void> _mesaj(String ad, String? foto, bool mavi) async {
    if (_islemde) return;
    setState(() => _islemde = true);
    try {
      final d = await Api.sohbetBaslat(widget.uyeId);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        builder: (_) => SohbetEkrani(
          sohbetId: d["sohbet"].toString(),
          baslik: ad,
          foto: foto,
          kisiId: widget.uyeId,
          mavi: mavi,
        ),
      ));
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Sohbet acilamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    if (_yukleniyor) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_hata != null || _d == null) {
      return Scaffold(
        backgroundColor: blvZemin,
        appBar: AppBar(),
        body: Center(child: Text(_hata ?? "Profil acilamadi.")),
      );
    }
    final p = (_d!["profil"] as Map).cast<String, dynamic>();
    final fotolar = (_d!["fotograflar"] as List?) ?? const [];
    final ilgiler = (_d!["ilgiler"] as List?) ?? const [];

    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        title: Text("${p["first_name"] ?? ""}"),
        actions: [
          PopupMenuButton<String>(
            onSelected: (s) => s == "engelle" ? _engelle() : _sikayet(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: "sikayet", child: Text("Sikayet et")),
              PopupMenuItem(value: "engelle", child: Text("Engelle")),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: BlvGecisButon(
                  metin: "Begen",
                  yukseklik: 50,
                  basinca: _islemde ? null : _begen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _islemde
                        ? null
                        : () => _mesaj(
                              (p["first_name"] ?? "Sohbet").toString(),
                              fotolar.isNotEmpty
                                  ? Api.fotoUrl((fotolar.first as Map)["storage_key"])
                                  : null,
                              p["verified_at"] != null,
                            ),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text("Mesaj"),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        children: [
          if (fotolar.isNotEmpty)
            SizedBox(
              height: 380,
              child: PageView.builder(
                itemCount: fotolar.length,
                itemBuilder: (_, i) {
                  final url = Api.fotoUrl((fotolar[i] as Map)["storage_key"]);
                  if (url == null) return Container(color: const Color(0xFFEFEAF5));
                  return CachedNetworkImage(imageUrl: url, fit: BoxFit.cover);
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      "${p["first_name"] ?? ""}${p["yas"] != null ? ", ${p["yas"]}" : ""}",
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                    if (p["verified_at"] != null) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.verified, color: Color(0xFF3FA9F5), size: 20),
                    ],
                  ],
                ),
                if ((p["city"] ?? "").toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      [p["city"], p["district"]].where((x) => (x ?? "").toString().isNotEmpty).join(" / "),
                      style: const TextStyle(color: blvGri),
                    ),
                  ),
                if ((p["bio"] ?? "").toString().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(p["bio"].toString(), style: const TextStyle(height: 1.45)),
                ],
                const SizedBox(height: 18),
                _satir("Meslek", p["occupation"]),
                _satir("Egitim", p["education"]),
                _satir("Boy", p["height_cm"] != null ? "${p["height_cm"]} cm" : null),
                _satir("Niyet", p["intent"]),
                _satir("Medeni durum", p["marital_status"]),
                _satir("Diller", p["languages"]),
                if (ilgiler.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text("Ilgi alanlari", style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final i in ilgiler)
                        Chip(label: Text((i as Map)["etiket"]?.toString() ?? "")),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _satir(String baslik, Object? deger) {
    final d = deger?.toString() ?? "";
    if (d.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(baslik, style: const TextStyle(color: blvGri))),
          Expanded(child: Text(d)),
        ],
      ),
    );
  }
}
