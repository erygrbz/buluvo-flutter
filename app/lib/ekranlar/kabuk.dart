import "dart:async";
import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";

import "../api.dart";
import "../tema.dart";
import "jeton.dart";
import "profil_detay.dart";
import "deste.dart";
import "kesfet.dart";
import "sohbetler.dart";
import "profil.dart";
import "foto_zorunlu.dart";

/// Alt menulu ana kabuk. Menu buluvo.com ile ayni:
/// Kaydir / Kesfet / Begeniler / Sohbet / Profil, pembe aktif renk, sayac rozetleri.
class Kabuk extends StatefulWidget {
  final VoidCallback cikisYapildi;
  const Kabuk({super.key, required this.cikisYapildi});

  @override
  State<Kabuk> createState() => _KabukDurum();
}

class _KabukDurum extends State<Kabuk> {
  int _sekme = 0;
  /// Her sekmenin kendi gezinme yigini — ic ekranlar acilinca alt menu kaybolmaz.
  final List<GlobalKey<NavigatorState>> _gezgin =
      List.generate(5, (_) => GlobalKey<NavigatorState>());
  final _sohbetAnahtar = GlobalKey<SohbetlerEkraniDurum>();
  final _kesfetAnahtar = GlobalKey<KesfetEkraniDurum>();
  final _begeniAnahtar = GlobalKey<BegenilerDurum>();
  Timer? _rozetSaat;
  int _mesajRozet = 0;
  int _begeniRozet = 0;

  @override
  void initState() {
    super.initState();
    _rozetleriGetir();
    _rozetSaat = Timer.periodic(const Duration(seconds: 25), (_) => _rozetleriGetir());
    // En az 2 fotograf kurali (madde 2): eksikse kapatilamaz ekran acilir.
    WidgetsBinding.instance.addPostFrameCallback((_) => _fotoKontrol());
  }

  @override
  void dispose() {
    _rozetSaat?.cancel();
    super.dispose();
  }

  /// En az 2 onayli/bekleyen fotograf yoksa zorunlu fotograf ekranini acar.
  Future<void> _fotoKontrol() async {
    try {
      final d = await Api.fotoListe();
      final liste = (d["fotograflar"] as List?) ?? (d["fotolar"] as List?) ?? const [];
      int sayi = 0;
      for (final x in liste) {
        if (x is Map && (x["status"] ?? "") != "rejected") sayi++;
      }
      if (sayi >= FotoZorunluEkrani.gerekli || !mounted) return;
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const FotoZorunluEkrani(),
      ));
    } catch (_) {
      // liste okunamazsa kullaniciyi kilitleme
    }
  }

  Future<void> _rozetleriGetir() async {
    try {
      final d = await Api.okunmamis();
      if (!mounted) return;
      final eskiBegeni = _begeniRozet;
      setState(() {
        _mesajRozet = (d["mesaj"] as num?)?.toInt() ?? 0;
        _begeniRozet = (d["begeni"] as num?)?.toInt() ?? 0;
      });
      // Begenenler sekmesi acikken yeni begeni gelirse liste kendiliginden tazelensin.
      if (_sekme == 2 && _begeniRozet != eskiBegeni) {
        _begeniAnahtar.currentState?.yenile();
      }
    } catch (_) {
      // rozet onemsiz; sessizce gec
    }
  }

  void _sekmeSec(int i) {
    // Ayni sekmeye tekrar basilirsa o sekmenin ic ekranlarindan koke doner.
    if (i == _sekme) {
      _gezgin[i].currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _sekme = i);
    if (i == 1) _kesfetAnahtar.currentState?.yenile();
    if (i == 2) _begeniAnahtar.currentState?.yenile();
    if (i == 3) {
      _sohbetAnahtar.currentState?.yenile();
      _rozetleriGetir();
    }
  }

  /// Sekme sayfasini her cagrida YENIDEN kurar. const kullanilmaz: const bir
  /// widget tek ornek oldugu icin tema degisince yeniden cizilmez.
  Widget _sayfa(int i) {
    switch (i) {
      case 1:
        return KesfetEkrani(key: _kesfetAnahtar);
      case 2:
        return BegenilerEkrani(key: _begeniAnahtar);
      case 3:
        return SohbetlerEkrani(key: _sohbetAnahtar);
      case 4:
        return ProfilEkrani(cikisYapildi: widget.cikisYapildi);
      default:
        return DesteEkrani();
    }
  }

  @override
  Widget build(BuildContext baglam) {

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (gitti, _) {
        if (gitti) return;
        final g = _gezgin[_sekme].currentState;
        if (g != null && g.canPop()) {
          g.pop();
        } else if (_sekme != 0) {
          setState(() => _sekme = 0);
        }
      },
      child: _govde(),
    );
  }

  Widget _govde() {
    return Scaffold(
      backgroundColor: blvZemin,
      body: IndexedStack(
        index: _sekme,
        children: [
          for (var i = 0; i < 5; i++)
            Navigator(
              key: _gezgin[i],
              // Ic gezinme yigini tema degisince kaybolmasin diye sayfa
              // yerinde yeniden kurulur: tum sekmeler ayni anda degisir.
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (_) => ValueListenableBuilder<BlvTemaKipi>(
                  valueListenable: BlvTema.kip,
                  builder: (ic, __, ___) {
                    MediaQuery.platformBrightnessOf(ic);
                    return _sayfa(i);
                  },
                ),
              ),
            ),
        ],
      ),
      // Alt menu hicbir sekmede icerigin uzerine binmez: boylece hangi
      // cihaz olursa olsun dugmelerin ustunu kapatmasi mumkun degil.
      extendBody: false,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          decoration: BoxDecoration(
            color: blvKabuk,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: blvCizgi),
            boxShadow: blvGolge(y: 8, bulanik: 22),
          ),
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _sekmeDugme(0, Icons.favorite, Icons.favorite_border, "Kaydır"),
                _sekmeDugme(1, Icons.explore, Icons.explore_outlined, "Keşfet"),
                _sekmeDugme(2, Icons.favorite, Icons.favorite_border, "Beğeniler",
                    rozet: _begeniRozet),
                _sekmeDugme(3, Icons.chat_bubble, Icons.chat_bubble_outline, "Sohbet",
                    rozet: _mesajRozet),
                _sekmeDugme(4, Icons.person, Icons.person_outline, "Profil"),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sekmeDugme(int i, IconData dolu, IconData bos, String etiket, {int rozet = 0}) {
    final aktif = _sekme == i;
    final renk = aktif ? blvPembe : blvSolukGri;
    return Expanded(
      child: InkWell(
        onTap: () => _sekmeSec(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(aktif ? dolu : bos, color: renk, size: 23),
                if (rozet > 0)
                  Positioned(
                    right: -9,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      constraints: const BoxConstraints(minWidth: 17),
                      decoration: BoxDecoration(
                        color: blvPembe,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        rozet > 99 ? "99+" : "$rozet",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              etiket,
              style: TextStyle(
                color: renk,
                fontSize: 11,
                fontWeight: aktif ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Beni begenenler — sitedeki "Beğeniler" sekmesinin karsiligi.
class BegenilerEkrani extends StatefulWidget {
  const BegenilerEkrani({super.key});

  @override
  State<BegenilerEkrani> createState() => BegenilerDurum();
}

class BegenilerDurum extends State<BegenilerEkrani> {
  List<dynamic> _liste = const [];
  bool _yukleniyor = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    yenile();
  }

  Future<void> yenile() async {
    try {
      final d = await Api.begenenler();
      if (mounted) {
        setState(() {
          _liste = (d["kisiler"] as List?) ?? const [];
          _yukleniyor = false;
          _hata = null;
        });
      }
    } on ApiHata catch (e) {
      // Sunucuda uc henuz yoksa bos liste gibi davran
      if (mounted) {
        setState(() {
          _hata = e.kod == 404 ? null : e.mesaj;
          _liste = const [];
          _yukleniyor = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() { _hata = "Bağlantı kurulamadı."; _yukleniyor = false; });
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        title: const Text("Seni beğenenler"),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: JetonRozeti()),
          ),
        ],
      ),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _hata != null
              ? Center(child: Text(_hata!, style: TextStyle(color: blvGri)))
              : _liste.isEmpty
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          "Henuz kimse seni begenmemis.\nKaydir sekmesinde profilleri gezerek baslayabilirsin.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: blvGri, height: 1.5),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: yenile,
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.74,
                        ),
                        itemCount: _liste.length,
                        itemBuilder: (_, i) => _kart(_liste[i] as Map),
                      ),
                    ),
    );
  }

  /// Begenen kisiye dogrudan mesaj yazma penceresi.
  Future<void> _mesaj(Map k) async {
    final ad = (k["ad"] ?? "Bu kişi").toString();
    final yazi = TextEditingController();
    final metin = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: blvYuzey,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (b) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(b).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("$ad kişisine mesaj",
                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: yazi,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  hintText: "Seni beğenmiş, bir merhaba de!", counterText: ""),
            ),
            const SizedBox(height: 12),
            BlvGecisButon(
              metin: "Gönder",
              basinca: () {
                final m = yazi.text.trim();
                if (m.isNotEmpty) Navigator.pop(b, m);
              },
            ),
          ],
        ),
      ),
    );
    yazi.dispose();
    if (metin == null || !mounted) return;
    try {
      final d = await Api.sohbetBaslat(k["id"].toString());
      await Api.mesajGonder(d["sohbet"].toString(), metin);
      await JetonDurum.tazele();
      if (mounted) blvBildir(context, "Mesajın gönderildi.");
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        await blvJetonGerekli(context, h.mesaj);
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Mesaj gönderilemedi.", hata: true);
    }
  }

  void _profil(Map k) {
    final id = k["id"]?.toString();
    if (id == null || id.isEmpty) return;
    Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute(builder: (_) => ProfilDetayEkrani(uyeId: id)))
        .then((_) => yenile());
  }

  Widget _kart(Map k) {
    final foto = Api.fotoUrl(k["foto"]);
    return Container(
      decoration: BoxDecoration(
        color: blvYuzey,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: blvCizgi),
        boxShadow: blvGolge(y: 4, bulanik: 12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _profil(k),
              child: foto == null
                  ? Container(
                      color: blvCizgi,
                      alignment: Alignment.center,
                      child: Icon(Icons.person, size: 48, color: blvGri),
                    )
                  : CachedNetworkImage(
                      imageUrl: foto,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: blvCizgi,
                        alignment: Alignment.center,
                        child: SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: blvGri),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        color: blvCizgi,
                        alignment: Alignment.center,
                        child: Icon(Icons.broken_image_outlined,
                            size: 40, color: blvGri),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${k["ad"] ?? ""}${k["yas"] != null ? ", ${k["yas"]}" : ""}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
                if (k["sehir"] != null)
                  Text(k["sehir"].toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: blvGri, fontSize: 12.5)),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: _kartDugme(
                        simge: Icons.chat_bubble_outline,
                        etiket: "Mesaj",
                        dolu: true,
                        basinca: () => _mesaj(k),
                      ),
                    ),
                    const SizedBox(width: 7),
                    _kartDugme(
                      simge: Icons.person_outline,
                      etiket: null,
                      dolu: false,
                      basinca: () => _profil(k),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Kart altindaki kucuk eylem dugmesi.
  Widget _kartDugme({
    required IconData simge,
    required String? etiket,
    required bool dolu,
    required VoidCallback basinca,
  }) {
    return Material(
      color: dolu ? blvPembe : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: basinca,
        child: Container(
          height: 34,
          padding: EdgeInsets.symmetric(horizontal: etiket == null ? 9 : 10),
          alignment: Alignment.center,
          decoration: dolu
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: blvCizgi),
                ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(simge, size: 15, color: dolu ? Colors.white : blvGri),
              if (etiket != null) ...[
                const SizedBox(width: 5),
                Text(etiket,
                    style: TextStyle(
                        color: dolu ? Colors.white : blvGri,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
