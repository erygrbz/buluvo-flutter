import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";

/// Jeton bakiyesi, son hareketler ve satin alinabilir paketler.
/// Play Billing baglantisi bir sonraki asamada eklenecek; su an paketler
/// sunucudan okunup listelenir.
class JetonEkrani extends StatefulWidget {
  const JetonEkrani({super.key});

  @override
  State<JetonEkrani> createState() => _JetonDurum();
}

class _JetonDurum extends State<JetonEkrani> {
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
      final d = await Api.jeton();
      if (mounted) setState(() { _d = d; _yukleniyor = false; _hata = null; });
    } on ApiHata catch (e) {
      if (mounted) setState(() { _hata = e.mesaj; _yukleniyor = false; });
    } catch (_) {
      if (mounted) setState(() { _hata = "Baglanti kurulamadi."; _yukleniyor = false; });
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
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
                            const Text("jeton", style: TextStyle(color: Colors.black54)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text("Paketler", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      for (final p in (_d!["paketler"] as List? ?? const []))
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.toll, color: blvMor),
                            title: Text("${(p as Map)["adet"] ?? p["urun"]} jeton"),
                            subtitle: Text(p["playId"]?.toString() ?? ""),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => blvBildir(
                                context, "Satin alma Play Store baglantisiyla acilacak."),
                          ),
                        ),
                      const SizedBox(height: 24),
                      const Text("Son hareketler",
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 4),
                      if ((_d!["hareketler"] as List? ?? const []).isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text("Henuz hareket yok.", style: TextStyle(color: Colors.black54)),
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

  String _sebep(String? s) {
    switch (s) {
      case "mesaj":
        return "Mesaj gonderimi";
      case "satin_alma":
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
