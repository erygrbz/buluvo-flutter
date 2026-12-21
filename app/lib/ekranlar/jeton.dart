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
  Map<String, dynamic>? _vip;
  bool _vipAliniyor = false;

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
      final b = (d["jeton"] as num?)?.toInt();
      if (b != null) JetonDurum.bakiye.value = b;
      try {
        final v = await Api.vip();
        if (mounted) setState(() => _vip = v);
        VipDurum.aktif.value = v["aktif"] == true;
      } catch (_) {
        // VIP okunamazsa kart gizlenir, jeton ekrani calismaya devam eder.
      }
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
                            Text("jeton", style: TextStyle(color: blvGri)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_vip != null) _vipKarti(),
                      const SizedBox(height: 4),
                      const Text("Paketler", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      for (final p in (_d!["paketler"] as List? ?? const []))
                        _paketKarti(p as Map),
                      if (!_odemeVar)
                        Padding(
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
                        Padding(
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

  /// VIP uyelik karti: aktifse bitis tarihi, degilse jetonla alma.
  Widget _vipKarti() {
    final v = _vip!;
    final aktif = v["aktif"] == true;
    final bedel = (v["bedel"] as num?)?.toInt() ?? 600;
    final gun = (v["gun"] as num?)?.toInt() ?? 30;
    final bitis = v["bitis"]?.toString();
    final kalanGun = (v["kalanGun"] as num?)?.toInt();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: blvPembe.withValues(alpha: aktif ? 0.55 : 0.3)),
        color: blvPembe.withValues(alpha: 0.07),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.workspace_premium, color: blvPembe, size: 22),
              const SizedBox(width: 8),
              const Text("VIP uyelik",
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const Spacer(),
              if (aktif)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E8E52),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text("Aktif",
                      style: TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            aktif
                ? (kalanGun != null
                    ? "Sinirsiz begeni hakkin var. $kalanGun gun kaldi."
                    : "Sinirsiz begeni hakkin var.")
                : "$gun gun boyunca sinirsiz begeni. Gunluk ucretsiz hakkin bitince jeton harcamazsin.",
            style: TextStyle(color: blvGri, fontSize: 13, height: 1.35),
          ),
          if (aktif && bitis != null) ...[
            const SizedBox(height: 4),
            Text("Bitis: $bitis", style: TextStyle(color: blvGri, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _vipAliniyor ? null : _vipAl,
              icon: _vipAliniyor
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.toll, size: 18),
              label: Text(aktif ? "$bedel jeton ile uzat" : "$bedel jeton ile al"),
              style: FilledButton.styleFrom(
                backgroundColor: blvPembe,
                minimumSize: const Size.fromHeight(46),
              ),
            ),
          ),
        ],
      ),
    );
  }
  Future<void> _vipAl() async {
    final v = _vip!;
    final bedel = (v["bedel"] as num?)?.toInt() ?? 600;
    final gun = (v["gun"] as num?)?.toInt() ?? 30;
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        backgroundColor: blvYuzey,
        surfaceTintColor: Colors.transparent,
        title: const Text("VIP uyelik"),
        content: Text(
            "$bedel jeton dusulecek ve $gun gun boyunca sinirsiz begeni hakkin olacak. Onayliyor musun?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgec")),
          FilledButton(
            onPressed: () => Navigator.pop(b, true),
            style: FilledButton.styleFrom(backgroundColor: blvPembe),
            child: const Text("Onayla"),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;

    setState(() => _vipAliniyor = true);
    try {
      await Api.vipAl();
      if (!mounted) return;
      blvBildir(context, "VIP uyeligin basladi.");
      await _yukle();
    } on ApiHata catch (e) {
      if (!mounted) return;
      if (e.jetonYetersiz) {
        await blvJetonGerekli(context, "VIP uyelik icin $bedel jeton gerekiyor.");
      } else {
        blvBildir(context, e.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Baglanti kurulamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _vipAliniyor = false);
    }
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
      case "vip":
        return "VIP uyelik";
      case "begeni":
        return "Begeni";
      case "foto_ac":
        return "Fotograf acma";
      default:
        return s ?? "Hareket";
    }
  }
}

/// Uygulama genelinde jeton bakiyesi. Ekranlar bunu dinler, tek yerden tazelenir.
class JetonDurum {
  static final ValueNotifier<int> bakiye = ValueNotifier<int>(0);

  static Future<void> tazele() async {
    try {
      final d = await Api.jeton();
      final b = (d["jeton"] as num?)?.toInt();
      if (b != null) bakiye.value = b;
    } catch (_) {
      // Bakiye okunamazsa son bilinen deger kalir.
    }
  }
}

/// Uygulama genelinde VIP durumu. Begeni sinirini gosterirken bakiliyor.
class VipDurum {
  static final ValueNotifier<bool> aktif = ValueNotifier<bool>(false);

  static Future<void> tazele() async {
    try {
      final v = await Api.vip();
      aktif.value = v["aktif"] == true;
    } catch (_) {
      // Okunamazsa son bilinen durum kalir.
    }
  }
}

/// Ekranlarin ustunde duran jeton rozeti. Dokununca magazaya gider.
class JetonRozeti extends StatefulWidget {
  /// Fotograf gibi koyu bir zeminin uzerindeyse beyaz yazilir.
  final bool koyuZemin;
  const JetonRozeti({super.key, this.koyuZemin = false});

  @override
  State<JetonRozeti> createState() => _JetonRozetiDurum();
}

class _JetonRozetiDurum extends State<JetonRozeti> {
  @override
  void initState() {
    super.initState();
    JetonDurum.tazele();
  }

  Future<void> _ac() async {
    await Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute(builder: (_) => const JetonEkrani()));
    await JetonDurum.tazele();
  }

  @override
  Widget build(BuildContext baglam) {
    final yazi = widget.koyuZemin ? Colors.white : blvLacivert;
    return ValueListenableBuilder<int>(
      valueListenable: JetonDurum.bakiye,
      builder: (b, deger, _) => Material(
        color: widget.koyuZemin ? Colors.black.withValues(alpha: 0.45) : blvYuzey,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _ac,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 7, 13, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.toll, size: 17, color: blvPembe),
                const SizedBox(width: 6),
                Text("$deger",
                    style: TextStyle(
                        color: yazi, fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(width: 4),
                Icon(Icons.add_circle_outline, size: 15, color: blvPembe),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Jeton yetmediginde: ne icin gerektigini anlatan ve dogrudan magazaya
/// goturen pencere. 402 alan her yerde bunu cagiriyoruz.
Future<void> blvJetonGerekli(BuildContext baglam, String mesaj) async {
  final al = await showDialog<bool>(
    context: baglam,
    builder: (b) => AlertDialog(
      backgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      title: const Text("Jetonun bitti"),
      content: Text(mesaj),
      actions: [
        TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Sonra")),
        FilledButton.icon(
          onPressed: () => Navigator.pop(b, true),
          icon: const Icon(Icons.toll, size: 18),
          label: const Text("Jeton al"),
          style: FilledButton.styleFrom(
              backgroundColor: blvPembe, minimumSize: const Size(120, 44)),
        ),
      ],
    ),
  );
  if (al != true || !baglam.mounted) return;
  await Navigator.of(baglam, rootNavigator: true)
      .push(MaterialPageRoute(builder: (_) => const JetonEkrani()));
  await JetonDurum.tazele();
}
