import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";

class SohbetEkrani extends StatefulWidget {
  final String sohbetId;
  final String baslik;
  final String? foto;
  /// Dogrulanmis hesap (model / Buluvo ekibi) - adin yaninda mavi tik.
  final bool mavi;
  const SohbetEkrani({
    super.key,
    required this.sohbetId,
    required this.baslik,
    this.foto,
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
  String? _hata;
  bool _dinliyor = false;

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
      setState(() { _mesajlar = gelen; _yukleniyor = false; _hata = null; });
      if (ilk || degisti) _dibeKay();
    } on ApiHata catch (h) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; if (ilk) _hata = h.mesaj; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; if (ilk) _hata = "Baglanti kurulamadi."; });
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

  Future<void> _gonder() async {
    final metin = _giris.text.trim();
    if (metin.isEmpty || _gonderiliyor) return;
    setState(() => _gonderiliyor = true);
    try {
      await Api.mesajGonder(widget.sohbetId, metin);
      _giris.clear();
      await _getir();
    } on ApiHata catch (h) {
      if (!mounted) return;
      if (h.jetonYetersiz) {
        blvBildir(context, "Jeton bakiyen yetersiz.", hata: true);
      } else {
        blvBildir(context, h.mesaj, hata: true);
      }
    } catch (_) {
      if (mounted) blvBildir(context, "Mesaj gonderilemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _gonderiliyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        titleSpacing: 0,
        centerTitle: false,
        title: Row(children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: blvCizgi,
            backgroundImage: widget.foto != null ? NetworkImage(widget.foto!) : null,
            child: widget.foto == null ? const Icon(Icons.person, size: 18, color: blvSolukGri) : null,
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
          const Spacer(),
        ]),
      ),
      body: Column(
        children: [
          Expanded(child: _akis()),
          _girisCubugu(),
        ],
      ),
    );
  }

  Widget _akis() {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());
    if (_hata != null) {
      return Center(child: Text(_hata!, style: const TextStyle(color: blvGri)));
    }
    if (_mesajlar.isEmpty) {
      return const Center(
        child: Text("Ilk mesaji sen yaz.", style: TextStyle(color: blvGri)),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: benim ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
            child: Text(
              (m["metin"] ?? "").toString(),
              textAlign: benim ? TextAlign.right : TextAlign.left,
              style: TextStyle(
                fontSize: 15.5,
                height: 1.35,
                color: Colors.white,
                fontWeight: benim ? FontWeight.w400 : FontWeight.w800,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              (m["saat"] ?? "").toString(),
              style: const TextStyle(fontSize: 11, color: blvSolukGri),
            ),
          ),
        ],
      ),
    );
  }

  Widget _girisCubugu() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
        decoration: const BoxDecoration(
          color: blvKabuk,
          border: Border(top: BorderSide(color: blvCizgi)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _giris,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: "Mesaj yaz...",
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onSubmitted: (_) => _gonder(),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: blvPembe,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _gonderiliyor ? null : _gonder,
                child: SizedBox(
                  height: 46,
                  width: 46,
                  child: _gonderiliyor
                      ? const Padding(
                          padding: EdgeInsets.all(13),
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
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
