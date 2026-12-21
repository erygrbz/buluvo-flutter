import "package:flutter/material.dart";
import "package:in_app_purchase/in_app_purchase.dart";

import "../api.dart";
import "../odeme.dart";
import "../tema.dart";

/// VIP uyelik ekrani. Mesajlasma disinda sinirsiz begeni verir.
/// Abonelik Google Play uzerinden alinir, makbuz sunucuda dogrulanir.
class VipEkrani extends StatefulWidget {
  const VipEkrani({super.key});

  @override
  State<VipEkrani> createState() => _VipEkraniDurum();
}

class _VipEkraniDurum extends State<VipEkrani> {
  static const _bordo = Color(0xFF4A1230);
  static const _bordoKoyu = Color(0xFF2E0A1E);
  static const _altin = Color(0xFFF4C96B);
  static const _altinKoyu = Color(0xFFD9A441);

  Map<String, dynamic>? _d;
  bool _yukleniyor = true;
  String? _hata;
  Map<String, ProductDetails> _urunler = const {};
  String _secili = "ay";
  bool _islemde = false;
  bool? _gizli;
  bool _gizliIsliyor = false;

  @override
  void initState() {
    super.initState();
    Odeme.bildir = (mesaj, {bool hata = false}) {
      if (!mounted) return;
      setState(() => _islemde = false);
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

  Future<void> _yukle() async {
    try {
      final d = await Api.vip();
      if (!mounted) return;
      setState(() {
        _d = d;
        _yukleniyor = false;
        _hata = null;
      });
      VipDurumu.aktif.value = d["aktif"] == true;
      VipDurumu.superLike.value = (d["superLike"] as num?)?.toInt() ?? 0;
      try {
        final b = await Api.ben();
        final p = b["profil"];
        if (p is Map && mounted) {
          setState(() => _gizli = p["incognito"] == 1 || p["incognito"] == true);
        }
      } catch (_) {
        // Okunamazsa anahtar kapali gorunur.
      }
      await _urunleriCek();
    } on ApiHata catch (e) {
      if (mounted) {
        setState(() {
          _hata = e.mesaj;
          _yukleniyor = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hata = "Baglanti kurulamadi.";
          _yukleniyor = false;
        });
      }
    }
  }

  Future<void> _urunleriCek() async {
    try {
      if (!await Odeme.kullanilabilir()) return;
      final kimlikler = <String>{
        for (final p in (_d?["paketler"] as List? ?? const []))
          if ((p as Map)["playId"] != null) p["playId"].toString(),
      };
      final u = await Odeme.urunler(kimlikler);
      if (mounted) setState(() => _urunler = u);
    } catch (_) {
      // Play yoksa fiyatlar bos kalir, ekran yine acilir.
    }
  }

  Map? get _seciliPaket {
    for (final p in (_d?["paketler"] as List? ?? const [])) {
      if ((p as Map)["kod"] == _secili) return p;
    }
    return null;
  }

  String _fiyat(Map p) {
    final u = _urunler[p["playId"]?.toString()];
    return u?.price ?? "-";
  }

  Future<void> _satinAl() async {
    final p = _seciliPaket;
    if (p == null) return;
    final urun = _urunler[p["playId"]?.toString()];
    if (urun == null) {
      blvBildir(context, "Bu paket su an Play Store'da bulunamadi.", hata: true);
      return;
    }
    setState(() => _islemde = true);
    try {
      await Odeme.satinAlAbonelik(urun);
    } catch (_) {
      if (mounted) {
        setState(() => _islemde = false);
        blvBildir(context, "Odeme ekrani acilamadi.", hata: true);
      }
    }
  }

  Future<void> _geriYukle() async {
    setState(() => _islemde = true);
    try {
      await Odeme.geriYukle();
      if (mounted) blvBildir(context, "Satin almalar kontrol ediliyor.");
    } catch (_) {
      if (mounted) blvBildir(context, "Satin almalar okunamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: _bordoKoyu,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bordo, _bordoKoyu],
          ),
        ),
        child: SafeArea(
          child: _yukleniyor
              ? const Center(child: CircularProgressIndicator(color: _altin))
              : _hata != null
                  ? Center(
                      child:
                          Text(_hata!, style: const TextStyle(color: Colors.white70)))
                  : _govde(),
        ),
      ),
    );
  }

  Widget _govde() {
    final aktif = _d!["aktif"] == true;
    final paketler = (_d!["paketler"] as List? ?? const []);
    final secili = _seciliPaket;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.close, color: Colors.white54),
          ),
        ),
        const Icon(Icons.workspace_premium, color: _altin, size: 44),
        const SizedBox(height: 10),
        const Text(
          "Buluvo VIP",
          textAlign: TextAlign.center,
          style:
              TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          "Mesajlasma disinda sinirsiz begeni",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 22),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _Ozellik(simge: Icons.favorite, yazi: "Sinirsiz\nbegeni")),
            Expanded(child: _Ozellik(simge: Icons.star, yazi: "Hediye\nSuper Like")),
            Expanded(child: _Ozellik(simge: Icons.bolt, yazi: "Destede\none cik")),
          ],
        ),
        const SizedBox(height: 24),
        if (aktif) _aktifSerit(),
        if (aktif) _gizliSerit(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final p in paketler) Expanded(child: _paketKarti(p as Map)),
          ],
        ),
        const SizedBox(height: 16),
        if (secili != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.card_giftcard, color: _altin, size: 18),
              const SizedBox(width: 7),
              Text(
                "Bu pakette ${secili["superLike"]} Super Like hediye",
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ],
          ),
        const SizedBox(height: 18),
        _altinDugme(aktif, secili),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text("Simdi degil",
                  style:
                      TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
            const Text("|", style: TextStyle(color: Colors.white24)),
            TextButton(
              onPressed: _islemde ? null : _geriYukle,
              child: const Text("Satin almalari geri yukle",
                  style:
                      TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          "Abonelik, mevcut donem bitiminden en az 24 saat once iptal edilmedigi "
          "surece otomatik olarak yenilenir. Aboneligini magaza hesap ayarlarindan "
          "istedigin zaman yonetebilir veya iptal edebilirsin.",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.5),
        ),
        const SizedBox(height: 12),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("Kullanim sartlari",
                style: TextStyle(color: Colors.white54, fontSize: 12)),
            SizedBox(width: 22),
            Text("Gizlilik politikasi",
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
      ],
    );
  }

  /// VIP aktifken gizli gezinme anahtari.
  Widget _gizliSerit() {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          const Icon(Icons.visibility_off, color: _altin, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Gizli gezinme",
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text("Kaydır ve keşfette görünmezsin.",
                    style: TextStyle(color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
          Switch(
            value: _gizli == true,
            onChanged: _gizliIsliyor ? null : _gizliDegistir,
          ),
        ],
      ),
    );
  }

  Future<void> _gizliDegistir(bool v) async {
    setState(() => _gizliIsliyor = true);
    try {
      await Api.profilGuncelle({"incognito": v});
      if (mounted) {
        setState(() => _gizli = v);
        blvBildir(context, v ? "Gizli gezinme açıldı." : "Gizli gezinme kapatıldı.");
      }
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Baglanti kurulamadi.", hata: true);
    } finally {
      if (mounted) setState(() => _gizliIsliyor = false);
    }
  }

  Widget _aktifSerit() {
    final kalan = _d!["kalanGun"];
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E8E52).withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF3FBE7C), width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified, color: Color(0xFF6FE3A6), size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              kalan is num
                  ? "VIP uyeligin aktif. $kalan gun kaldi."
                  : "VIP uyeligin aktif.",
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paketKarti(Map p) {
    final kod = p["kod"]?.toString() ?? "";
    final secili = kod == _secili;
    final populer = p["populer"] == true;

    return GestureDetector(
      onTap: () => setState(() => _secili = kod),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            if (populer)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
                decoration: BoxDecoration(
                  color: _altin,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text("En populer",
                    style: TextStyle(
                        color: Color(0xFF3A0E24),
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              )
            else
              const SizedBox(height: 22),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              decoration: BoxDecoration(
                color: secili
                    ? Colors.white.withValues(alpha: 0.13)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: secili ? _altin : Colors.white24,
                  width: secili ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  Text(p["ad"]?.toString() ?? "",
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    _fiyat(p),
                    style: TextStyle(
                        color: secili ? _altin : Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(p["altAd"]?.toString() ?? "",
                      style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: FittedBox(
                      child: Row(
                        children: [
                          const Icon(Icons.star, color: _altin, size: 13),
                          const SizedBox(width: 4),
                          Text("+${p["superLike"]} Super Like",
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _altinDugme(bool aktif, Map? secili) {
    final fiyat = secili == null ? "" : _fiyat(secili);
    return SizedBox(
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(colors: [_altin, _altinKoyu]),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: _islemde ? null : _satinAl,
            child: Center(
              child: _islemde
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFF3A0E24)))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.workspace_premium,
                            color: Color(0xFF3A0E24), size: 21),
                        const SizedBox(width: 9),
                        Text(
                          aktif ? "VIP uzat - $fiyat" : "VIP ol - $fiyat",
                          style: const TextStyle(
                            color: Color(0xFF3A0E24),
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ozellik extends StatelessWidget {
  final IconData simge;
  final String yazi;
  const _Ozellik({required this.simge, required this.yazi});

  @override
  Widget build(BuildContext baglam) {
    return Column(
      children: [
        Icon(simge, color: const Color(0xFFF4C96B), size: 24),
        const SizedBox(height: 7),
        Text(
          yazi,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.35),
        ),
      ],
    );
  }
}

/// Uygulama genelinde VIP durumu ve Super Like bakiyesi.
class VipDurumu {
  static final ValueNotifier<bool> aktif = ValueNotifier<bool>(false);
  static final ValueNotifier<int> superLike = ValueNotifier<int>(0);

  static Future<void> tazele() async {
    try {
      final v = await Api.vip();
      aktif.value = v["aktif"] == true;
      superLike.value = (v["superLike"] as num?)?.toInt() ?? 0;
    } catch (_) {
      // Okunamazsa son bilinen durum kalir.
    }
  }
}

/// Super Like hakki bitince veya VIP gerektiginde acilan pencere.
Future<void> blvVipGerekli(BuildContext baglam, String mesaj) async {
  final git = await showDialog<bool>(
    context: baglam,
    builder: (b) => AlertDialog(
      backgroundColor: blvYuzey,
      surfaceTintColor: Colors.transparent,
      title: const Text("VIP uyelik"),
      content: Text(mesaj),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(b, false), child: const Text("Sonra")),
        FilledButton.icon(
          onPressed: () => Navigator.pop(b, true),
          icon: const Icon(Icons.workspace_premium, size: 18),
          label: const Text("VIP ol"),
          style: FilledButton.styleFrom(
              backgroundColor: blvPembe, minimumSize: const Size(120, 44)),
        ),
      ],
    ),
  );
  if (git != true || !baglam.mounted) return;
  await Navigator.of(baglam, rootNavigator: true)
      .push(MaterialPageRoute(builder: (_) => const VipEkrani()));
  await VipDurumu.tazele();
}
