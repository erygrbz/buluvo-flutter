import "dart:convert";

import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "package:image_picker/image_picker.dart";
import "../api.dart";
import "../google_giris.dart";
import "../tema.dart";
import "../bildirim.dart";
import "profil_duzenle.dart";
import "jeton.dart";
import "vip.dart";

class ProfilEkrani extends StatefulWidget {
  final VoidCallback cikisYapildi;
  const ProfilEkrani({super.key, required this.cikisYapildi});

  @override
  State<ProfilEkrani> createState() => _ProfilEkraniDurum();
}

class _ProfilEkraniDurum extends State<ProfilEkrani> {
  Map<String, dynamic>? _veri;
  /// Kendi fotograflarim — onay bekleyenler dahil (/v1/foto).
  List<dynamic> _fotolar = const [];
  bool _yukleniyor = true;
  String? _hata;
  bool _fotoIsliyor = false;
  bool _gizliIsliyor = false;

  @override
  void initState() {
    super.initState();
    _getir();
  }

  Future<void> _getir() async {
    try {
      final d = await Api.ben();
      List<dynamic> fotolar = (d["fotograflar"] as List?) ?? const [];
      try {
        // /v1/foto onay bekleyenleri de dondurur. Iki listeyi birlestiriyoruz:
        // bos ya da eksik donerse /v1/ben listesi kaybolmasin.
        final f = await Api.fotoListe();
        final liste = (f["fotograflar"] as List?) ??
            (f["fotolar"] as List?) ??
            (f["liste"] as List?);
        if (liste != null && liste.isNotEmpty) {
          final gorulen = <String>{};
          final birlesik = <dynamic>[];
          for (final x in [...liste, ...fotolar]) {
            final m = x as Map;
            final anahtar = (m["id"] ?? m["storage_key"] ?? "").toString();
            if (anahtar.isEmpty || gorulen.add(anahtar)) birlesik.add(x);
          }
          fotolar = birlesik;
        }
      } catch (_) {
        // uc yoksa /v1/ben listesiyle devam
      }
      if (!mounted) return;
      setState(() { _veri = d; _fotolar = fotolar; _yukleniyor = false; _hata = null; });
    } on ApiHata catch (h) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; _hata = h.mesaj; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; _hata = "Baglanti kurulamadi."; });
    }
  }

  Future<void> _cikis() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        title: const Text("Cikis yap"),
        content: const Text("Oturumunu kapatmak istedigine emin misin?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgec")),
          FilledButton(onPressed: () => Navigator.pop(b, true), child: const Text("Cikis yap")),
        ],
      ),
    );
    if (onay != true) return;
    await Bildirim.oturumKapandi();
    await Api.cikis();
    await GoogleGiris.cikis();
    widget.cikisYapildi();
  }

  Future<void> _hesabiSil() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        title: const Text("Hesabimi sil"),
        content: const Text(
            "Hesabin kapatilacak, profilin kimseye gorunmeyecek ve tum sohbetlerin kapanacak. "
            "Bu islem geri alinamaz. Devam etmek istiyor musun?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgec")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD1365A)),
            onPressed: () => Navigator.pop(b, true),
            child: const Text("Hesabimi sil"),
          ),
        ],
      ),
    );
    if (onay != true) return;
    try {
      await Api.hesapSil("");
      await Api.tokenYaz(null);
      widget.cikisYapildi();
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    }
  }

  Future<void> _fotoEkle() async {
    if (_fotoIsliyor) return;
    final secici = ImagePicker();
    final dosya = await secici.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 82,
    );
    if (dosya == null) return;

    setState(() => _fotoIsliyor = true);
    try {
      final bayt = await dosya.readAsBytes();
      if (bayt.lengthInBytes > 8 * 1024 * 1024) {
        if (mounted) blvBildir(context, "Fotograf en fazla 8 MB olabilir.", hata: true);
        return;
      }
      await Api.fotoYukle(base64Encode(bayt));
      await _getir();
      if (mounted) {
        blvBildir(context, "Fotograf eklendi. Onaylanana kadar yalnizca sen gorursun.");
      }
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Fotograf yuklenemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _fotoIsliyor = false);
    }
  }

  Future<void> _fotoSil(String id) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        title: const Text("Fotografi sil"),
        content: const Text("Bu fotograf profilinden kaldirilacak. Emin misin?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgec")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD1365A)),
            onPressed: () => Navigator.pop(b, true),
            child: const Text("Sil"),
          ),
        ],
      ),
    );
    if (onay != true) return;
    setState(() => _fotoIsliyor = true);
    try {
      await Api.fotoSil(id);
      await _getir();
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Fotograf silinemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _fotoIsliyor = false);
    }
  }

  Widget _fotoSeridi(List fotolar) {
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final f in fotolar) _fotoKutusu(f as Map),
          _ekleKutusu(fotolar.length),
        ],
      ),
    );
  }

  Widget _fotoKutusu(Map f) {
    final url = Api.fotoUrl(f["storage_key"] ?? f["id"]);
    final bekliyor = (f["status"] ?? "") == "pending";
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 88,
              height: 112,
              child: url == null
                  ? Container(color: blvCizgi)
                  : CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: blvYuzey),
                      errorWidget: (_, __, ___) => Container(
                        color: blvYuzey,
                        child: Icon(Icons.image_not_supported_outlined,
                            color: blvSolukGri, size: 22),
                      ),
                    ),
            ),
          ),
          if (bekliyor)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: const Text("inceleniyor",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 9)),
              ),
            ),
          Positioned(
            top: 2,
            right: 2,
            child: InkWell(
              onTap: _fotoIsliyor ? null : () => _fotoSil(f["id"].toString()),
              child: Container(
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                padding: const EdgeInsets.all(3),
                child: const Icon(Icons.close, size: 15, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ekleKutusu(int adet) {
    if (adet >= 9) return const SizedBox.shrink();
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _fotoIsliyor ? null : _fotoEkle,
      child: Container(
        width: 88,
        height: 112,
        decoration: BoxDecoration(
          color: blvYuzey,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: blvCizgi, width: 1.5),
        ),
        child: _fotoIsliyor
            ? const Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)))
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined, color: blvPembe),
                  SizedBox(height: 6),
                  Text("Fotograf\nekle",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: blvGri, height: 1.2)),
                ],
              ),
      ),
    );
  }

  Future<void> _duzenle(Map<String, dynamic> profil) async {
    final sonuc = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ProfilDuzenleEkrani(profil: profil)));
    if (sonuc == true) _getir();
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        title: const Text("Profil"),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: JetonRozeti()),
          ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _getir, child: _govde()),
    );
  }

  Widget _govde() {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());
    if (_hata != null) {
      return ListView(children: [
        const SizedBox(height: 120),
        Center(child: Text(_hata!, style: TextStyle(color: blvGri))),
      ]);
    }
    final d = _veri!;
    final profil = (d["profil"] as Map?)?.cast<String, dynamic>() ?? {};
    final fotolar = _fotolar;
    final ilkFoto = fotolar.isNotEmpty
        ? Api.fotoUrl((fotolar.first as Map)["storage_key"] ?? (fotolar.first as Map)["id"])
        : null;
    final jeton = (d["jeton"] as num?)?.toInt() ?? 0;
    final bekleyen = fotolar.where((f) => (f as Map)["status"] == "pending").length;
    final onayli = fotolar.length - bekleyen;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Center(
          child: CircleAvatar(
            radius: 54,
            backgroundColor: blvCizgi,
            backgroundImage: ilkFoto != null ? CachedNetworkImageProvider(ilkFoto) : null,
            child: ilkFoto == null
                ? Icon(Icons.person, size: 54, color: blvSolukGri)
                : null,
          ),
        ),
        const SizedBox(height: 16),
        _fotoSeridi(fotolar),
        const SizedBox(height: 14),
        Center(
          child: Text(
            "${profil["first_name"] ?? "Uye"}${profil["yas"] != null ? ", ${profil["yas"]}" : ""}",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
        if (profil["city"] != null)
          Center(
            child: Text(
              [profil["city"], profil["district"]].where((x) => x != null).join(" · "),
              style: TextStyle(color: blvGri),
            ),
          ),
        const SizedBox(height: 20),
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const JetonEkrani())),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: blvGecis,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(children: [
              const Icon(Icons.toll, color: Colors.white),
              const SizedBox(width: 10),
              const Text("Jeton bakiyen",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text("$jeton",
                  style: const TextStyle(
                      color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: Colors.white70),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        if ((profil["bio"] ?? "").toString().isNotEmpty) ...[
          const Text("Hakkinda", style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(profil["bio"].toString(), style: TextStyle(color: blvLacivert)),
          const SizedBox(height: 20),
        ],
        _bilgi("Fotograf",
            bekleyen > 0 ? "$onayli onayli, $bekleyen inceleniyor" : "$onayli onayli"),
        _bilgi("Profil doluluk", "%${profil["completeness"] ?? 0}"),
        if (profil["intent"] != null)
          _bilgi("İlişki türü", blvEtiket(profil["intent"])),
        const SizedBox(height: 22),
        _gizliGezinme(profil),
        const SizedBox(height: 14),
        _temaSecimi(),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: () => _duzenle(profil),
          icon: const Icon(Icons.edit_outlined),
          label: const Text("Profili duzenle"),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _cikis,
          icon: const Icon(Icons.logout),
          label: const Text("Cikis yap"),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
        const SizedBox(height: 22),
        Center(
          child: TextButton(
            onPressed: _hesabiSil,
            child: const Text("Hesabimi sil", style: TextStyle(color: Color(0xFFD1365A))),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  /// Koyu / Acik / Telefonla ayni secimi.
  /// Gizli gezinme: VIP ozelligi. Acikken deste ve kesfette gorunmezsin.
  Widget _gizliGezinme(Map<String, dynamic> profil) {
    final acik = profil["incognito"] == 1 || profil["incognito"] == true;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: blvYuzey,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: blvCizgi),
      ),
      child: Row(
        children: [
          Icon(Icons.visibility_off, size: 20, color: blvPembe),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text("Gizli gezinme",
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4C96B),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text("VIP",
                          style: TextStyle(
                              color: Color(0xFF3A0E24),
                              fontSize: 10,
                              fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  "Profilin kaydır ve keşfette görünmez, yalnızca beğendiğin kişiler seni görür.",
                  style: TextStyle(color: blvGri, fontSize: 12, height: 1.35),
                ),
              ],
            ),
          ),
          Switch(
            value: acik,
            onChanged: _gizliIsliyor ? null : (v) => _gizliDegistir(v),
          ),
        ],
      ),
    );
  }

  Future<void> _gizliDegistir(bool v) async {
    setState(() => _gizliIsliyor = true);
    try {
      await Api.profilGuncelle({"incognito": v});
      await _getir();
      if (mounted) {
        blvBildir(context, v ? "Gizli gezinme açıldı." : "Gizli gezinme kapatıldı.");
      }
    } on ApiHata catch (e) {
      if (!mounted) return;
      if (e.kod == 402) {
        await blvVipGerekli(context, e.mesaj);
      } else {
        blvBildir(context, e.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Baglanti kurulamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _gizliIsliyor = false);
    }
  }

  Widget _temaSecimi() {
    return ValueListenableBuilder<BlvTemaKipi>(
      valueListenable: BlvTema.kip,
      builder: (b, secili, _) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: blvYuzey,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: blvCizgi),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  blvAcikTema ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 19,
                  color: blvGri,
                ),
                const SizedBox(width: 8),
                const Text("Gorunum",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final k in BlvTemaKipi.values) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => BlvTema.ayarla(k),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: secili == k ? blvPembe : blvZemin,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: secili == k ? blvPembe : blvCizgi),
                        ),
                        child: Text(
                          BlvTema.etiket(k),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: secili == k ? Colors.white : blvGri,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (k != BlvTemaKipi.values.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _bilgi(String etiket, String deger) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Text(etiket, style: TextStyle(color: blvGri)),
            const Spacer(),
            Text(deger, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
