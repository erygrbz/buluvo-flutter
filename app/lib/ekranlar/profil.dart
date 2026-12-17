import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "../api.dart";
import "../google_giris.dart";
import "../tema.dart";
import "../bildirim.dart";
import "profil_duzenle.dart";
import "jeton.dart";

class ProfilEkrani extends StatefulWidget {
  final VoidCallback cikisYapildi;
  const ProfilEkrani({super.key, required this.cikisYapildi});

  @override
  State<ProfilEkrani> createState() => _ProfilEkraniDurum();
}

class _ProfilEkraniDurum extends State<ProfilEkrani> {
  Map<String, dynamic>? _veri;
  bool _yukleniyor = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _getir();
  }

  Future<void> _getir() async {
    try {
      final d = await Api.ben();
      if (!mounted) return;
      setState(() { _veri = d; _yukleniyor = false; _hata = null; });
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

  Future<void> _duzenle(Map<String, dynamic> profil) async {
    final sonuc = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ProfilDuzenleEkrani(profil: profil)));
    if (sonuc == true) _getir();
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Profil")),
      body: RefreshIndicator(onRefresh: _getir, child: _govde()),
    );
  }

  Widget _govde() {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());
    if (_hata != null) {
      return ListView(children: [
        const SizedBox(height: 120),
        Center(child: Text(_hata!, style: const TextStyle(color: blvGri))),
      ]);
    }
    final d = _veri!;
    final profil = (d["profil"] as Map?)?.cast<String, dynamic>() ?? {};
    final fotolar = (d["fotograflar"] as List?) ?? const [];
    final ilkFoto = fotolar.isNotEmpty
        ? Api.fotoUrl((fotolar.first as Map)["storage_key"])
        : null;
    final jeton = (d["jeton"] as num?)?.toInt() ?? 0;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 54,
            backgroundColor: blvCizgi,
            backgroundImage: ilkFoto != null ? CachedNetworkImageProvider(ilkFoto) : null,
            child: ilkFoto == null
                ? const Icon(Icons.person, size: 54, color: blvSolukGri)
                : null,
          ),
        ),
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
              style: const TextStyle(color: blvGri),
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
          Text(profil["bio"].toString(), style: const TextStyle(color: blvLacivert)),
          const SizedBox(height: 20),
        ],
        _bilgi("Fotograf", "${fotolar.length} onayli"),
        _bilgi("Profil doluluk", "%${profil["completeness"] ?? 0}"),
        if (profil["intent"] != null) _bilgi("Niyet", profil["intent"].toString()),
        const SizedBox(height: 24),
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

  Widget _bilgi(String etiket, String deger) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Text(etiket, style: const TextStyle(color: blvGri)),
            const Spacer(),
            Text(deger, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
