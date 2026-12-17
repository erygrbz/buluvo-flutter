import "package:flutter/material.dart";
import "package:in_app_purchase/in_app_purchase.dart";

import "../api.dart";
import "../odeme.dart";
import "../tema.dart";

/// Jeton bakiyesi, son hareketler ve Play Store uzerinden satin alma.
class JetonEkrani extends StatefulWidget {
  const JetonEkrani({super.key});

  @override
  State<JetonEkrani> createState() => _JetonDurum();
}

class _JetonDurum extends State<JetonEkrani> {
  Map<String, dynamic>? _d;
  bool _yukleniyor = true;
  String? _hata;
  Map<String, ProductDetails> _playUrunler = const {};
  bool _odemeVar = false;
  String? _islemdeki;

  @override
  void initState() {
    super.initState();
    Odeme.bildir = (mesaj, {bool hata = false}) {
      if (!mounted) return;
      setState(() => _islemdeki = null);
      blvBildir(context, mesaj, hata: hata);
    };
    Odeme.tazele = () {
      if (mounted) _yukle();
    };
    _yukle();
  }

  @override
  void dispose() {
    Odeme.bildir = null;
    Odeme.tazele = null;
    super.dispose();
  }

  /// Play'deki fiyatlari sunucudaki paket kimlikleriyle eslestirir.
  Future<void> _playUrunleriCek() async {
    try {
      _odemeVar = await Odeme.kullanilabilir();
      if (!_odemeVar) return;
      final kimlikler = <String>{
        for (final p in (_d?["paketler"] as List? ?? const []))
          if ((p as Map)["playId"] != null) p["playId"].toString(),
      };
      final u = await Odeme.urunler(kimlikler);
      if (mounted) setState(() => _playUrunler = u);
    } catch (_) {
      // Play yoksa paketler fiyatsiz listelenir.
    }
  }

  Future<void> _satinAl(Map paket) async {
    final playId = paket["playId"]?.toString();
    final urun = playId == null ? null : _playUrunler[playId];
    if (urun == null) {
      blvBildir(context, "Bu paket su an Play Store'da bulunamadi.", hata: true);
      return;
    }
    setState(() => _islemdeki = playId);
    try {
      await Odeme.satinAl(urun);
    } catch (_) {
      if (mounted) {
        setState(() => _islemdeki = null);
        blvBildir(context, "Odeme ekrani acilamadi.", hata: true);
      }
    }
  }

  Future<void> _yukle() async {
    try {
      final d = await Api.jeton();
      if (mounted) setState(() { _d = d; _yukleniyor = false; _hata = null; });
      await _playUrunleriCek();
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
      appBar: AppBar(title: const Text("Jetonlarim")),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _hata != null
              ? Center(child: Text(_hata!))
              : RefreshIndicator(
                  onRefresh: _yukle,
                  child: ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 26),
                        decoration: BoxDecoration(
                          color: blvMor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            Text("${_d!["jeton"] ?? 0}",
                                style: TextStyle(
                                    fontSize: 44, fontWeight: FontWeight.w800, color: blvMor)),
                            const Text("jeton", style: TextStyle(color: blvGri)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text("Paketler", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      for (final p in (_d!["paketler"] as List? ?? const []))
                        _paketKarti(p as Map),
                      if (!_odemeVar)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            "Satin alma icin Google Play gerekli.",
                            style: TextStyle(color: blvGri, fontSize: 12),
                          ),
                        ),
                      const SizedBox(height: 24),
                      const Text("Son hareketler",
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 4),
                      if ((_d!["hareketler"] as List? ?? const []).isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text("Henuz hareket yok.", style: TextStyle(color: blvGri)),
                        ),
                      for (final h in (_d!["hareketler"] as List? ?? const []))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(_sebep((h as Map)["reason"]?.toString())),
                          subtitle: Text(h["zaman"]?.toString() ?? ""),
                          trailing: Text(
                            "${(h["delta"] ?? 0).toString().startsWith("-") ? "" : "+"}${h["delta"]}",
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: (h["delta"] ?? 0).toString().startsWith("-")
                                  ? const Color(0xFFD1365A)
                                  : const Color(0xFF1E8E52),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _paketKarti(Map p) {
    final playId = p["playId"]?.toString();
    final urun = playId == null ? null : _playUrunler[playId];
    final bonus = (p["bonus"] as num?) ?? 0;
    final islemde = _islemdeki == playId;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.toll, color: blvMor),
        title: Text("${p["adet"] ?? p["urun"]} jeton",
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: bonus > 0
            ? Text("$bonus jeton hediye", style: const TextStyle(color: Color(0xFF1E8E52)))
            : null,
        trailing: islemde
            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(
                urun?.price ?? "-",
                style: TextStyle(fontWeight: FontWeight.w700, color: blvMor),
              ),
        enabled: urun != null && _islemdeki == null,
        onTap: () => _satinAl(p),
      ),
    );
  }

  String _sebep(String? s) {
    switch (s) {
      case "mesaj":
        return "Mesaj gonderimi";
      case "satin_alma":
      case "satinalma":
        return "Satin alma";
      case "hediye":
        return "Hediye";
      case "boost":
        return "Boost";
      default:
        return s ?? "Hareket";
    }
  }
}
