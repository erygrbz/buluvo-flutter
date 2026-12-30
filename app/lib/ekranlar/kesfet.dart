import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "dart:async";

import "../api.dart";
import "../olcum.dart";
import "../tema.dart";
import "profil_detay.dart";
import "jeton.dart";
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
      if (mounted) setState(() { _hata = "Bağlantı kurulamadı."; _yukleniyor = false; });
    }
  }

  /// Begeni sonrasi bilgilendirme. Jeton penceresi YALNIZCA bakiye
  /// yetmeyince (402) acilir; o durum _begen'deki catch'te ele alinir.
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

  Future<void> _begen(Map<String, dynamic> k) async {
    final id = k["id"].toString();
    if (_islemdeki != null) return;
    setState(() => _islemdeki = id);
    try {
      final d = await Api.begen(id);
      unawaited(Olcum.begeni("kesfet"));
      if (!mounted) return;
      if (d["eslesme"] == true && d["sohbet"] != null) {
        unawaited(Olcum.eslesme());
        blvBildir(context, "${k["ad"] ?? "Bu kisi"} ile eşleştiniz!");
      } else {
        blvBildir(context, "Beğenin gönderildi.");
      }
      setState(() => _kisiler = _kisiler.where((x) => (x as Map)["id"].toString() != id).toList());
      await _begeniHakki(d);
    } on ApiHata catch (e) {
      if (!mounted) return;
      if (e.jetonYetersiz) {
        await blvJetonGerekli(
            context, "Beğenmek için jetonun yetmiyor. Hemen jeton alabilirsin.");
      } else {
        blvBildir(context, e.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Beğeni gönderilemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemdeki = null);
    }
  }

  /// Kesfet karti uzerinden hizli mesaj: ekrandan ayrilmadan yazilir.
  Future<void> _mesaj(Map<String, dynamic> k) async {
    final id = k["id"].toString();
    if (_islemdeki != null) return;
    final ad = (k["ad"] ?? "Bu kişi").toString();
    final foto = Api.fotoUrl(k["foto"]);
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
                    backgroundImage: foto != null ? NetworkImage(foto) : null,
                    child: foto == null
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

    setState(() => _islemdeki = id);
    try {
      final d = await Api.sohbetBaslat(id);
      final sohbetId = d["sohbet"].toString();
      if (sonuc == "__sohbet__") {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
          builder: (_) => SohbetEkrani(
            sohbetId: sohbetId,
            baslik: ad,
            foto: foto,
            kisiId: id,
            mavi: k["model"] == true || k["dogrulanmis"] == true,
          ),
        ));
      } else {
        await Api.mesajGonder(sohbetId, sonuc);
        await JetonDurum.tazele();
        if (mounted) blvBildir(context, "Mesajın $ad kişisine gönderildi.");
      }
    } on ApiHata catch (e) {
      if (!mounted) return;
      if (e.jetonYetersiz) {
        await blvJetonGerekli(
            context, "Mesaj göndermek için jetonun yetmiyor. Hemen jeton alabilirsin.");
      } else {
        blvBildir(context, e.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Sohbet açılamadı.", hata: true);
    } finally {
      if (mounted) setState(() => _islemdeki = null);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Keşfet")),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _hata != null
              ? _bos(_hata!, Icons.wifi_off)
              : _kisiler.isEmpty
                  ? _bos("Şu an gösterilecek kimse yok.", Icons.search_off)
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
            Text(metin, style: TextStyle(color: blvGri)),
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
