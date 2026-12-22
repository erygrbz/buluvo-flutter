import "package:cached_network_image/cached_network_image.dart";
import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "jeton.dart";
import "sohbet.dart";

class SohbetlerEkrani extends StatefulWidget {
  const SohbetlerEkrani({super.key});

  @override
  State<SohbetlerEkrani> createState() => SohbetlerEkraniDurum();
}

class SohbetlerEkraniDurum extends State<SohbetlerEkrani> {
  List<Map<String, dynamic>> _liste = [];
  bool _yukleniyor = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    yenile();
  }

  Future<void> yenile() async {
    try {
      final d = await Api.sohbetler();
      if (!mounted) return;
      setState(() {
        _liste = (d["sohbetler"] as List).cast<Map<String, dynamic>>();
        _yukleniyor = false;
        _hata = null;
      });
    } on ApiHata catch (h) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; _hata = h.mesaj; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _yukleniyor = false; _hata = "Bağlantı kurulamadı."; });
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(
        title: const Text("Sohbet"),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: JetonRozeti()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: yenile,
        child: _govde(),
      ),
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
    if (_liste.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 110),
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: blvMor.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.chat_bubble_outline, size: 36, color: blvMor),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 44),
            child: Text("Henuz sohbetin yok.\nKaydir sekmesinde birini begenerek baslayabilirsin.",
                textAlign: TextAlign.center,
                style: TextStyle(color: blvGri, height: 1.5, fontSize: 15)),
          ),
        ),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: _liste.length,
      separatorBuilder: (_, __) => Divider(height: 1, indent: 84, color: blvCizgi),
      itemBuilder: (b, i) => _satir(_liste[i]),
    );
  }

  Widget _satir(Map<String, dynamic> s) {
    final kisi = (s["kisi"] as Map).cast<String, dynamic>();
    final okunmamis = (s["okunmamis"] as num?)?.toInt() ?? 0;
    final foto = Api.fotoUrl(kisi["foto"]);
    final kalin = okunmamis > 0;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: CircleAvatar(
        radius: 28,
        backgroundColor: blvCizgi,
        backgroundImage: foto != null ? CachedNetworkImageProvider(foto) : null,
        child: foto == null ? Icon(Icons.person, color: blvSolukGri) : null,
      ),
      title: Row(children: [
        Flexible(
          child: Text(
            (kisi["ad"] ?? "Kişi").toString(),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: kalin ? FontWeight.w800 : FontWeight.w600),
          ),
        ),
        if (kisi["model"] == true || kisi["dogrulanmis"] == true) ...[
          const SizedBox(width: 5),
          const Icon(Icons.verified, color: Color(0xFF3FA9F5), size: 17),
        ],
      ]),
      subtitle: Text(
        _onizleme(s),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: kalin ? blvLacivert : blvGri,
          fontWeight: kalin ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
      trailing: okunmamis > 0
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: blvPembe, borderRadius: BorderRadius.circular(12)),
              child: Text("$okunmamis",
                  style: const TextStyle(
                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            )
          : null,
      onTap: () async {
        await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
          builder: (_) => SohbetEkrani(
            sohbetId: s["id"].toString(),
            baslik: (kisi["ad"] ?? "Sohbet").toString(),
            foto: foto,
            kisiId: kisi["id"]?.toString(),
            mavi: kisi["model"] == true || kisi["dogrulanmis"] == true,
          ),
        ));
        yenile();
      },
    );
  }

  String _onizleme(Map<String, dynamic> s) {
    final son = s["sonMesaj"];
    if (son == null || son.toString().isEmpty) return "Henüz mesaj yok";
    return s["benimMi"] == true ? "Sen: $son" : son.toString();
  }
}
