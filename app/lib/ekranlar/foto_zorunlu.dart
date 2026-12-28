import "dart:convert";

import "package:flutter/material.dart";
import "package:image_picker/image_picker.dart";
import "package:cached_network_image/cached_network_image.dart";

import "../api.dart";
import "../tema.dart";

/// Zorunlu fotograf ekrani: en az [gerekli] fotograf yuklenmeden kapanmaz.
/// Kayittan sonra ve eski hesaplarda kabuk acilirken fotograf sayisi
/// yetersizse gosterilir. Onay bekleyen fotograflar da sayilir; reddedilenler
/// sayilmaz.
class FotoZorunluEkrani extends StatefulWidget {
  static const int gerekli = 2;
  const FotoZorunluEkrani({super.key});

  @override
  State<FotoZorunluEkrani> createState() => _FotoZorunluDurum();
}

class _FotoZorunluDurum extends State<FotoZorunluEkrani> {
  List<Map<String, dynamic>> _fotolar = const [];
  bool _yukleniyor = true;
  bool _isliyor = false;

  @override
  void initState() {
    super.initState();
    _getir();
  }

  int get _sayi => _fotolar.length;

  Future<void> _getir() async {
    try {
      final d = await Api.fotoListe();
      final liste = (d["fotograflar"] as List?) ?? (d["fotolar"] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _fotolar = [
          for (final x in liste)
            if (x is Map && (x["status"] ?? "") != "rejected")
              Map<String, dynamic>.from(x),
        ];
        _yukleniyor = false;
      });
    } catch (_) {
      if (mounted) setState(() => _yukleniyor = false);
    }
  }

  Future<void> _ekle() async {
    if (_isliyor) return;
    final secici = ImagePicker();
    final dosya = await secici.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 82,
    );
    if (dosya == null) return;
    setState(() => _isliyor = true);
    try {
      final bayt = await dosya.readAsBytes();
      if (bayt.lengthInBytes > 8 * 1024 * 1024) {
        if (mounted) blvBildir(context, "Fotoğraf en fazla 8 MB olabilir.", hata: true);
        return;
      }
      await Api.fotoYukle(base64Encode(bayt));
      await _getir();
    } on ApiHata catch (e) {
      if (mounted) blvBildir(context, e.mesaj, hata: true);
    } catch (_) {
      if (mounted) blvBildir(context, "Fotoğraf yüklenemedi.", hata: true);
    } finally {
      if (mounted) setState(() => _isliyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    final tamam = _sayi >= FotoZorunluEkrani.gerekli;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: blvZemin,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text("Fotoğraflarını ekle"),
        ),
        body: _yukleniyor
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                children: [
                  Text(
                    "Fotoğrafı olmayan profiller kaydırma ve beğeni ekranlarında "
                    "gösterilmez. Devam etmek için en az ${FotoZorunluEkrani.gerekli} "
                    "fotoğraf eklemelisin.",
                    style: TextStyle(color: blvGri, height: 1.45),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "$_sayi / ${FotoZorunluEkrani.gerekli} fotoğraf",
                    style: TextStyle(
                      color: tamam ? const Color(0xFF34C98E) : blvPembe,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: _fotolar.length + 1,
                    itemBuilder: (_, i) {
                      if (i == _fotolar.length) {
                        return InkWell(
                          onTap: _isliyor ? null : _ekle,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            decoration: BoxDecoration(
                              color: blvYuzey,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: blvPembe, width: 1.4),
                            ),
                            child: Center(
                              child: _isliyor
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2.4))
                                  : Icon(Icons.add_a_photo_outlined,
                                      color: blvPembe, size: 28),
                            ),
                          ),
                        );
                      }
                      final f = _fotolar[i];
                      final url = Api.fotoUrl(f["storage_key"] ?? f["id"]);
                      final bekliyor = (f["status"] ?? "") == "pending";
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            url == null
                                ? Container(color: blvYuzey)
                                : CachedNetworkImage(
                                    imageUrl: url,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(color: blvYuzey),
                                    errorWidget: (_, __, ___) => Container(color: blvYuzey),
                                  ),
                            if (bekliyor)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  color: Colors.black54,
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  child: const Text(
                                    "Onay bekliyor",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white, fontSize: 10.5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  BlvGecisButon(
                    metin: tamam ? "Devam et" : "En az ${FotoZorunluEkrani.gerekli} fotoğraf ekle",
                    basinca: tamam ? () => Navigator.of(context).pop(true) : null,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Fotoğrafların onaylanana kadar yalnızca sen görürsün.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: blvSolukGri, fontSize: 12),
                  ),
                ],
              ),
      ),
    );
  }
}
