import "dart:convert";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:image_picker/image_picker.dart";

import "dart:async";

import "../api.dart";
import "../olcum.dart";
import "../tema.dart";
import "profil_detay.dart";
import "jeton.dart";

/// Bulanik fotografi acmanin jeton bedeli (sunucu da ayni degeri uygular).
const int kFotoAcBedel = 10;

class SohbetEkrani extends StatefulWidget {
  final String sohbetId;
  final String baslik;
  final String? foto;

  /// Karsidaki kisinin uye kimligi - basliga dokununca profili acilir.
  final String? kisiId;

  /// Dogrulanmis hesap (model / Buluvo ekibi) - adin yaninda mavi tik.
  final bool mavi;
  const SohbetEkrani({
    super.key,
    required this.sohbetId,
    required this.baslik,
    this.foto,
    this.kisiId,
    this.mavi = false,
  });

  @override
  State<SohbetEkrani> createState() => _SohbetEkraniDurum();
}

class _SohbetEkraniDurum extends State<SohbetEkrani> {
  final _kaydirma = ScrollController();
  final _giris = TextEditingController();
  List<Map<String, dynamic>> _mesajlar = [];
  bool _yukleniyor = true;
  bool _gonderiliyor = false;
  bool _fotoGidiyor = false;
  bool _emojiAcik = false;
  String? _hata;
  bool _dinliyor = false;

  /// Fotograf acma bedeli sunucudan gelir (panelden degistirilebilir).
  int _fotoBedel = kFotoAcBedel;

  /// Cagiran ekran kimligi vermediyse sunucu yanitindan ogrenilir.
  String? _kisiId;

  /// Panelde "yazıyor…" göstergesi için son sinyal zamanı.
  DateTime _sonYaziyor = DateTime.fromMillisecondsSinceEpoch(0);

  static const List<String> _emojiler = [
    "😀", "😁", "😂", "🤣", "😊", "😍", "🥰", "😘",
    "😉", "😎", "🤗", "🤔", "😴", "😢", "😭", "😡",
    "👍", "👎", "👏", "🙏", "💪", "🤝", "👋", "✌️",
    "❤️", "🧡", "💛", "💚", "💙", "💜", "💔", "💕",
    "🔥", "✨", "🎉", "🎁", "🌹", "🌸", "☀️", "🌙",
    "☕", "🍀", "🍕", "🍰", "🥂", "🎵", "⚽", "✈️",
  ];

  @override
  void initState() {
    super.initState();
    _getir(ilk: true);
    _dinliyor = true;
    _dinle();
  }

  @override
  void dispose() {
    _dinliyor = false;
    _kaydirma.dispose();
    _giris.dispose();
    super.dispose();
  }

  Future<void> _getir({bool ilk = false}) async {
    try {
      final d = await Api.mesajlar(widget.sohbetId);
      if (!mounted) return;
      final gelen = (d["mesajlar"] as List).cast<Map<String, dynamic>>();
      final degisti = gelen.length != _mesajlar.length;
      final k = d["kisi"];
      if (k is Map && k["id"] != null) _kisiId = k["id"].toString();
      if (d["kisiId"] != null) _kisiId = d["kisiId"].toString();
      final bd = d["fotoAcBedel"];
      if (bd is num) _fotoBedel = bd.toInt();
      setState(() {
        _mesajlar = gelen;
        _yukleniyor = false;
        _hata = null;
      });
      if (ilk || degisti) _dibeKay();
    } on ApiHata catch (h) {
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        if (ilk) _hata = h.mesaj;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        if (ilk) _hata = "Bağlantı kurulamadı.";
      });
    }
  }

  /// Uzun yoklama dongusu: sunucu yeni mesaj gelene kadar istegi acik tutuyor,
  /// bu yuzden mesajlar neredeyse aninda dusuyor. Baglanti koparsa 3 sn sonra
  /// kendini toparliyor; boylece sohbet hicbir durumda sessiz kalmiyor.
  Future<void> _dinle() async {
    while (mounted && _dinliyor) {
      try {
        final son = _mesajlar.isNotEmpty ? _mesajlar.last["id"]?.toString() : null;
        final d = await Api.mesajBekle(widget.sohbetId, son);
        if (!mounted || !_dinliyor) return;

        final gelen = ((d["mesajlar"] as List?) ?? const []).cast<Map<String, dynamic>>();
        if (gelen.isNotEmpty) {
          final mevcut = _mesajlar.map((m) => m["id"]).toSet();
          final yeni = gelen.where((m) => !mevcut.contains(m["id"])).toList();
          if (yeni.isNotEmpty) {
            setState(() {
              _mesajlar = [..._mesajlar, ...yeni];
              _yukleniyor = false;
              _hata = null;
            });
            _dibeKay();
          }
        }
      } on ApiHata catch (e) {
        if (!mounted || !_dinliyor) return;
        if (e.oturumYok) return;
        await Future<void>.delayed(const Duration(seconds: 3));
      } catch (_) {
        if (!mounted || !_dinliyor) return;
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    }
  }

  void _dibeKay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_kaydirma.hasClients) {
        _kaydirma.jumpTo(_kaydirma.position.maxScrollExtent);
      }
    });
  }

  /// Moderatör panelindeki "yazıyor…" göstergesi için en çok 3 saniyede bir sinyal yollar.
  void _yaziyorBildir() {
    final simdi = DateTime.now();
    if (simdi.difference(_sonYaziyor).inSeconds < 3) return;
    _sonYaziyor = simdi;
    unawaited(Api.yaziyor(widget.sohbetId));
  }

  Future<void> _gonder({String? hazirMetin}) async {
    final metin = (hazirMetin ?? _giris.text).trim();
    if (metin.isEmpty || _gonderiliyor) return;
    setState(() => _gonderiliyor = true);
    try {
      await Api.mesajGonder(widget.sohbetId, metin);
      unawaited(Olcum.mesajGonderildi());
      if (hazirMetin == null) _giris.clear();
      await _getir();
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        await blvJetonGerekli(
            context, "Mesaj göndermek için jetonun yetmiyor. Hemen jeton alabilirsin.");
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Mesaj gönderilemedi.", hata: true);
    } finally {
      // Her denemeden sonra bakiyeyi sunucudan tazele: mesaj gittiyse jeton
      // dustu, gitmediyse rozetin eski degeri gostermesi kafa karistiriyordu.
      unawaited(JetonDurum.tazele());
      if (mounted) setState(() => _gonderiliyor = false);
    }
  }

  /// Emojiye basinca: kutu bossa dogrudan gonderir, yazi varsa sonuna ekler.
  void _emojiSec(String e) {
    if (_giris.text.trim().isEmpty) {
      _gonder(hazirMetin: e);
    } else {
      final s = _giris.selection;
      final t = _giris.text;
      if (s.start >= 0 && s.end >= 0 && s.start <= t.length) {
        _giris.text = t.replaceRange(s.start, s.end, e);
        _giris.selection = TextSelection.collapsed(offset: s.start + e.length);
      } else {
        _giris.text = t + e;
        _giris.selection = TextSelection.collapsed(offset: _giris.text.length);
      }
      setState(() {});
    }
  }

  // ---------- fotograf ----------

  /// Fotografin 24 piksellik kucuk hali - alici jeton odeyene kadar
  /// sunucu yalnizca bunu verir, bu yuzden kilit gercektir.
  Future<String> _onizlemeUret(Uint8List ham) async {
    final kod = await ui.instantiateImageCodec(ham, targetWidth: 24);
    final kare = await kod.getNextFrame();
    final veri = await kare.image.toByteData(format: ui.ImageByteFormat.png);
    kare.image.dispose();
    return base64Encode(veri!.buffer.asUint8List());
  }

  Future<void> _fotoGonder({bool kamera = false}) async {
    if (_fotoGidiyor) return;
    try {
      final secici = ImagePicker();
      final dosya = await secici.pickImage(
        source: kamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 82,
      );
      if (dosya == null) return;
      setState(() => _fotoGidiyor = true);

      final ham = await dosya.readAsBytes();
      if (ham.lengthInBytes > 8 * 1024 * 1024) {
        if (mounted) blvBildir(context, "Fotoğraf çok büyük (en fazla 8 MB).", hata: true);
        return;
      }
      final onizleme = await _onizlemeUret(ham);
      await Api.mesajFotoGonder(widget.sohbetId, base64Encode(ham), onizleme);
      await _getir();
      await JetonDurum.tazele();
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        unawaited(JetonDurum.tazele());
        await blvJetonGerekli(
            context, "Fotoğraf göndermek için jetonun yetmiyor. Hemen jeton alabilirsin.");
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Fotoğraf gönderilemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _fotoGidiyor = false);
    }
  }

  Future<void> _fotoAc(Map<String, dynamic> m) async {
    final id = m["id"]?.toString();
    if (id == null) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        backgroundColor: blvYuzey,
        surfaceTintColor: Colors.transparent,
        title: const Text("Fotoğrafı aç"),
        content: Text(
            "Bu fotoğrafın net halini görmek için $_fotoBedel jeton harcanacak."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgeç")),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: blvPembe, minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(b, true),
            child: const Text("Ac"),
          ),
        ],
      ),
    );
    if (onay != true) return;
    try {
      await Api.mesajFotoAc(id);
      if (!mounted) return;
      await CachedNetworkImage.evictFromCache(Api.mesajFotoUrl(id, kilitli: true));
      await _getir();
      await JetonDurum.tazele();
      if (mounted) blvBildir(context, "Fotoğraf açıldı.");
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        unawaited(JetonDurum.tazele());
        await blvJetonGerekli(
            context, "Fotoğrafı açmak için jetonun yetmiyor. Hemen jeton alabilirsin.");
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Fotoğraf açılamadı.", hata: true);
    }
  }

  // ---------- sohbet menusu ----------

  Future<void> _menuSecildi(String secim) async {
    switch (secim) {
      case "profil":
        _profilAc();
        break;
      case "engelle":
        await _engelle();
        break;
      case "sikayet":
        await _sikayet();
        break;
      case "sohbetSil":
        await _sohbetSil();
        break;
    }
  }

  String? get _hedefId => widget.kisiId ?? _kisiId;

  Future<bool> _onay(String baslik, String metin, String dugme) async {
    final c = await showDialog<bool>(
      context: context,
      builder: (b) => AlertDialog(
        backgroundColor: blvYuzey,
        surfaceTintColor: Colors.transparent,
        title: Text(baslik),
        content: Text(metin),
        actions: [
          TextButton(onPressed: () => Navigator.pop(b, false), child: const Text("Vazgeç")),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD1365A), minimumSize: const Size(110, 44)),
            onPressed: () => Navigator.pop(b, true),
            child: Text(dugme),
          ),
        ],
      ),
    );
    return c == true;
  }

  Future<void> _engelle() async {
    final id = _hedefId;
    if (id == null) {
      blvBildir(context, "Kişi bilgisi bulunamadı.", hata: true);
      return;
    }
    if (!await _onay("Kişiyi engelle",
        "${widget.baslik} artık seni göremeyecek ve sana yazamayacak.", "Engelle")) {
      return;
    }
    try {
      await Api.engelle(id);
      if (!mounted) return;
      blvBildir(context, "Kişi engellendi.");
      Navigator.of(context).pop();
    } on ApiHata catch (h) {
      if (mounted) blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Engellenemedi.", hata: true);
    }
  }

  Future<void> _sikayet() async {
    final id = _hedefId;
    if (id == null) {
      blvBildir(context, "Kişi bilgisi bulunamadı.", hata: true);
      return;
    }
    const sebepler = {
      "uygunsuz": "Uygunsuz içerik",
      "taciz": "Taciz veya hakaret",
      "sahte": "Sahte hesap",
      "dolandiricilik": "Dolandiricilik",
      "diger": "Diğer",
    };
    String secilen = "uygunsuz";
    final aciklama = TextEditingController();
    final gonder = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: blvYuzey,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (b) => StatefulBuilder(
        builder: (b2, yenile) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(b2).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Şikayet et",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text("Şikayetin moderasyon ekibine iletilir.",
                  style: TextStyle(color: blvGri, fontSize: 12.5)),
              const SizedBox(height: 14),
              for (final e in sebepler.entries)
                RadioListTile<String>(
                  value: e.key,
                  groupValue: secilen,
                  onChanged: (v) => yenile(() => secilen = v ?? secilen),
                  title: Text(e.value),
                  activeColor: blvPembe,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              const SizedBox(height: 6),
              TextField(
                controller: aciklama,
                maxLines: 3,
                maxLength: 300,
                decoration: const InputDecoration(
                    hintText: "Eklemek istediğin bir şey var mi? (isteğe bağlı)",
                    counterText: ""),
              ),
              const SizedBox(height: 12),
              BlvGecisButon(metin: "Gönder", basinca: () => Navigator.pop(b2, true)),
            ],
          ),
        ),
      ),
    );
    final metin = aciklama.text.trim();
    aciklama.dispose();
    if (gonder != true || !mounted) return;
    try {
      await Api.sikayet(id, secilen, metin);
      if (mounted) blvBildir(context, "Şikayetin iletildi, teşekkürler.");
    } on ApiHata catch (h) {
      if (mounted) blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Şikayet gönderilemedi.", hata: true);
    }
  }

  Future<void> _sohbetSil() async {
    if (!await _onay("Sohbeti sil",
        "Bu sohbet senin listenden kaldırılır. Karşı taraf görmeye devam eder.", "Sil")) {
      return;
    }
    try {
      await Api.sohbetSil(widget.sohbetId);
      if (!mounted) return;
      blvBildir(context, "Sohbet silindi.");
      Navigator.of(context).pop(true);
    } on ApiHata catch (h) {
      if (mounted) blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Sohbet silinemedi.", hata: true);
    }
  }

  /// Mesaja uzun basinca: sil.
  Future<void> _mesajMenusu(Map<String, dynamic> m) async {
    final id = m["id"]?.toString();
    if (id == null) return;
    final secim = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: blvYuzey,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (b) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 42,
              height: 4,
              decoration:
                  BoxDecoration(color: blvCizgi, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: Icon(Icons.delete_outline, color: blvGri),
              title: const Text("Mesajı sil"),
              subtitle: Text("Yalnızca senden silinir.",
                  style: TextStyle(color: blvSolukGri, fontSize: 12)),
              onTap: () => Navigator.pop(b, "sil"),
            ),
            if ((m["tur"] ?? "metin").toString() != "foto")
              ListTile(
                leading: Icon(Icons.copy_all_outlined, color: blvGri),
                title: const Text("Kopyala"),
                onTap: () => Navigator.pop(b, "kopya"),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
    if (secim == null || !mounted) return;

    if (secim == "kopya") {
      await Clipboard.setData(ClipboardData(text: (m["metin"] ?? "").toString()));
      if (mounted) blvBildir(context, "Mesaj kopyalandı.");
      return;
    }

    try {
      await Api.mesajSil(id);
      if (!mounted) return;
      setState(() => _mesajlar.removeWhere((x) => x["id"]?.toString() == id));
      blvBildir(context, "Mesaj silindi.");
    } on ApiHata catch (h) {
      if (mounted) blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Mesaj silinemedi.", hata: true);
    }
  }

  /// Baslikta isme/fotografa dokununca kisinin profilini (bio dahil) acar.
  void _profilAc() {
    final id = widget.kisiId ?? _kisiId;
    if (id == null || id.isEmpty) {
      blvBildir(context, "Profil bilgisi bulunamadı.");
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfilDetayEkrani(uyeId: id)),
    );
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        titleSpacing: 0,
        centerTitle: false,
        title: InkWell(
          onTap: _profilAc,
          borderRadius: BorderRadius.circular(12),
          child: Row(children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: blvCizgi,
              backgroundImage: widget.foto != null ? NetworkImage(widget.foto!) : null,
              child: widget.foto == null
                  ? Icon(Icons.person, size: 18, color: blvSolukGri)
                  : null,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(widget.baslik,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            if (widget.mavi) ...[
              const SizedBox(width: 5),
              const Icon(Icons.verified, color: Color(0xFF3FA9F5), size: 18),
            ],
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded, color: blvSolukGri, size: 20),
            const Spacer(),
          ]),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: blvGri),
            color: blvYuzey,
            onSelected: _menuSecildi,
            itemBuilder: (b) => [
              const PopupMenuItem(value: "profil", child: Text("Profili gör")),
              const PopupMenuItem(value: "engelle", child: Text("Engelle")),
              const PopupMenuItem(value: "sikayet", child: Text("Şikayet et")),
              const PopupMenuItem(value: "sohbetSil", child: Text("Sohbeti sil")),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _akis()),
          if (_emojiAcik) _emojiPaneli(),
          _girisCubugu(),
        ],
      ),
    );
  }

  Widget _akis() {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());
    if (_hata != null) {
      return Center(child: Text(_hata!, style: TextStyle(color: blvGri)));
    }
    if (_mesajlar.isEmpty) {
      return Center(
        child: Text("İlk mesajı sen yaz.", style: TextStyle(color: blvGri)),
      );
    }
    return ListView.builder(
      controller: _kaydirma,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: _mesajlar.length,
      itemBuilder: (b, i) => _balon(_mesajlar[i]),
    );
  }

  /// Benim mesajim: SAGDA, normal kalinlikta.
  /// Karsidan gelen: SOLDA, kalin. (Kullanicinin istedigi duzen.)
  Widget _balon(Map<String, dynamic> m) {
    final benim = m["benim"] == true;
    final foto = (m["tur"] ?? "metin").toString() == "foto";
    return GestureDetector(
      onLongPress: () => _mesajMenusu(m),
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: benim ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (foto)
            _fotoBalonu(m, benim)
          else
            ConstrainedBox(
              constraints:
                  BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
              child: Text(
                (m["metin"] ?? "").toString(),
                textAlign: benim ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                  fontSize: 15.5,
                  height: 1.35,
                  color: blvLacivert,
                  fontWeight: benim ? FontWeight.w400 : FontWeight.w800,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              (m["saat"] ?? "").toString(),
              style: TextStyle(fontSize: 11, color: blvSolukGri),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _fotoBalonu(Map<String, dynamic> m, bool benim) {
    final id = (m["id"] ?? "").toString();
    final kilitli = m["kilitli"] == true;
    final en = MediaQuery.of(context).size.width * 0.62;

    final resim = CachedNetworkImage(
      imageUrl: Api.mesajFotoUrl(id, kilitli: kilitli),
      httpHeaders: Api.resimBasliklari,
      width: en,
      height: en * 1.25,
      fit: BoxFit.cover,
      placeholder: (b, u) => Container(
        width: en,
        height: en * 1.25,
        color: blvYuzey,
        child: Center(
            child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: blvSolukGri))),
      ),
      errorWidget: (b, u, e) => Container(
        width: en,
        height: en * 1.25,
        color: blvYuzey,
        child: Icon(Icons.image_not_supported_outlined, color: blvSolukGri),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (kilitli)
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: resim,
            )
          else
            resim,
          if (kilitli)
            Container(
              width: en,
              height: en * 1.25,
              color: Colors.black.withValues(alpha: 0.28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_rounded, color: Colors.white, size: 30),
                  const SizedBox(height: 10),
                  const Text(
                    "Fotoğraf gizli",
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _fotoAc(m),
                    icon: const Icon(Icons.auto_awesome, size: 17),
                    label: Text("$_fotoBedel jeton ile aç"),
                    style: FilledButton.styleFrom(
                      backgroundColor: blvPembe,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      textStyle:
                          const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _emojiPaneli() {
    return Container(
      height: 208,
      decoration: BoxDecoration(
        color: blvYuzey,
        border: Border(top: BorderSide(color: blvCizgi)),
      ),
      child: GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 8,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: _emojiler.length,
        itemBuilder: (b, i) => InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _emojiSec(_emojiler[i]),
          child: Center(
            child: Text(_emojiler[i], style: const TextStyle(fontSize: 25)),
          ),
        ),
      ),
    );
  }

  Widget _girisCubugu() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 8, 10),
        decoration: BoxDecoration(
          color: blvKabuk,
          border: Border(top: BorderSide(color: blvCizgi)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              onPressed: () => setState(() => _emojiAcik = !_emojiAcik),
              icon: Icon(
                _emojiAcik ? Icons.keyboard_alt_outlined : Icons.emoji_emotions_outlined,
                color: _emojiAcik ? blvPembe : blvGri,
                size: 24,
              ),
              tooltip: "Emoji",
            ),
            IconButton(
              onPressed: _fotoGidiyor ? null : () => _fotoGonder(),
              icon: _fotoGidiyor
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: blvGri))
                  : Icon(Icons.photo_outlined, color: blvGri, size: 24),
              tooltip: "Galeriden fotoğraf",
            ),
            IconButton(
              onPressed: _fotoGidiyor ? null : () => _fotoGonder(kamera: true),
              icon: Icon(Icons.photo_camera_outlined, color: blvGri, size: 24),
              tooltip: "Kamerayı aç",
            ),
            Expanded(
              child: TextField(
                controller: _giris,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                onTap: () {
                  if (_emojiAcik) setState(() => _emojiAcik = false);
                },
                decoration: const InputDecoration(
                  hintText: "Mesaj yaz...",
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onChanged: (v) {
                  if (v.trim().isNotEmpty) _yaziyorBildir();
                },
                onSubmitted: (_) => _gonder(),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: blvPembe,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _gonderiliyor ? null : () => _gonder(),
                child: SizedBox(
                  height: 46,
                  width: 46,
                  child: _gonderiliyor
                      ? const Padding(
                          padding: EdgeInsets.all(13),
                          child: CircularProgressIndicator(
                              strokeWidth: 2.2, color: Colors.white))
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
