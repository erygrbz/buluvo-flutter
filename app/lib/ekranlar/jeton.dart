import "package:flutter/material.dart";
import "package:in_app_purchase/in_app_purchase.dart";

import "dart:async";

import "../api.dart";
import "../olcum.dart";
import "../odeme.dart";
import "../tema.dart";
import "vip.dart";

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
    unawaited(Olcum.jetonEkrani("jeton_ekrani"));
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
      blvBildir(context, "Bu paket şu an Play Store'da bulunamadı.", hata: true);
      return;
    }
    setState(() => _islemdeki = playId);
    try {
      await Odeme.satinAl(urun);
    } catch (_) {
      if (mounted) {
        setState(() => _islemdeki = null);
        blvBildir(context, "Ödeme ekrani açılamadı.", hata: true);
      }
    }
  }

  Future<void> _yukle() async {
    try {
      final d = await Api.jeton();
      if (mounted) setState(() { _d = d; _yukleniyor = false; _hata = null; });
      final b = (d["jeton"] as num?)?.toInt();
      if (b != null) JetonDurum.bakiye.value = b;
      await _playUrunleriCek();
    } on ApiHata catch (e) {
      if (mounted) setState(() { _hata = e.mesaj; _yukleniyor = false; });
    } catch (_) {
      if (mounted) setState(() { _hata = "Bağlantı kurulamadı."; _yukleniyor = false; });
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Jetonlarım")),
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
                      _vipSerit(),
                      const SizedBox(height: 4),
                      const Text("Paketler", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      for (final p in (_d!["paketler"] as List? ?? const []))
                        _paketKarti(p as Map),
                      if (!_odemeVar)
                        Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            "Satın alma için Google Play gerekli.",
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
                          child: Text("Henüz hareket yok.", style: TextStyle(color: blvGri)),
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

  /// VIP serit: jeton ekranindan abonelik ekranina gecis.
  Widget _vipSerit() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: [Color(0xFF4A1230), Color(0xFF7A1F48)]),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await Navigator.of(context, rootNavigator: true)
                .push(MaterialPageRoute(builder: (_) => const VipEkrani()));
            if (mounted) _yukle();
          },
          child: const Padding(
            padding: EdgeInsets.fromLTRB(16, 15, 14, 15),
            child: Row(
              children: [
                Icon(Icons.workspace_premium, color: Color(0xFFF4C96B), size: 26),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Buluvo VIP",
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16)),
                      SizedBox(height: 3),
                      Text("Mesajlaşma dışında sınırsız beğeni",
                          style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.white54),
              ],
            ),
          ),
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
        return "Mesaj gönderimi";
      case "satin_alma":
      case "satinalma":
        return "Satın alma";
      case "hediye":
        return "Hediye";
      case "boost":
        return "Boost";
      case "vip":
        return "VIP üyelik";
      case "begeni":
        return "Beğeni";
      case "foto_ac":
        return "Fotoğraf açma";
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

/// Ekranlarin ustunde duran jeton rozeti. Dokununca magazaya gider.
class JetonRozeti extends StatefulWidget {
  /// Fotograf gibi koyu bir zeminin uzerindeyse beyaz yazilir.
  final bool koyuZemin;
  const JetonRozeti({super.key, this.koyuZemin = false});

  @override
  State<JetonRozeti> createState() => _JetonRozetiDurum();
}

class _JetonRozetiDurum extends State<JetonRozeti>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    JetonDurum.tazele();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState durum) {
    // Uygulama arka plandayken jeton harcanmis ya da satin alinmis olabilir
    // (baska cihaz, Play Store iadesi, sunucu tarafi dusum). One gelince
    // rozetin eski degeri gostermemesi icin bakiyeyi tazeliyoruz.
    if (durum == AppLifecycleState.resumed) JetonDurum.tazele();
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
Future<void> blvJetonGerekli(BuildContext baglam, String mesaj,
    {String baslik = "Jetonun bitti"}) async {
  final al = await showDialog<bool>(
    context: baglam,
    builder: (b) => AlertDialog(
      backgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      title: Text(baslik),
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
