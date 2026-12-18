import "dart:math" as matematik;

import "package:flutter/material.dart";
import "dart:convert";

import "package:geolocator/geolocator.dart";
import "package:http/http.dart" as ag;

import "api.dart";
import "tema.dart";

/// Il ve ilce listesi — sunucudan bir kez alinir, oturum boyunca bellekte kalir.
class Yerler {
  static List<Map<String, dynamic>>? _iller;

  static List<Map<String, dynamic>> get iller => _iller ?? const [];

  static Future<List<Map<String, dynamic>>> yukle() async {
    final v = _iller;
    if (v != null) return v;
    final d = await Api.yerler();
    final liste = ((d["iller"] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    _iller = liste;
    return liste;
  }

  static List<String> ilceler(String? il) {
    if (il == null) return const [];
    for (final i in iller) {
      if (i["ad"] == il) {
        return ((i["ilceler"] as List?) ?? const []).map((e) => e.toString()).toList();
      }
    }
    return const [];
  }

  /// Turkce karakterleri sadelestirip karsilastirma icin anahtar uretir.
  static String anahtar(String? m) {
    if (m == null) return "";
    const kaynak = "ÇçĞğİıÖöŞşÜüÂâÎîÛû";
    const hedef = "ccggiioossuuaaiiuu";
    final b = StringBuffer();
    for (final h in m.trim().split("")) {
      final i = kaynak.indexOf(h);
      b.write(i >= 0 ? hedef[i] : h.toLowerCase());
    }
    return b.toString().replaceAll(RegExp(r"[^a-z0-9]"), "");
  }

  /// Gelen metni il listesiyle eslestirir (Antalya / ANTALYA / Antalya Province).
  static String? ilEsle(String? aday) {
    final a = anahtar(aday);
    if (a.isEmpty) return null;
    for (final i in iller) {
      final ad = i["ad"].toString();
      final k = anahtar(ad);
      if (k == a || a.startsWith(k) || a.endsWith(k)) return ad;
    }
    return null;
  }

  /// Gelen metni secili ilin ilceleriyle eslestirir.
  static String? ilceEsle(String? il, String? aday) {
    final a = anahtar(aday);
    if (a.isEmpty) return null;
    for (final t in ilceler(il)) {
      final k = anahtar(t);
      if (k == a || a.startsWith(k) || a.endsWith(k)) return t;
    }
    return null;
  }

  /// Koordinattan ilce cozumlemesi (acik adres servisi). Basarisiz olursa null.
  static Future<String?> ilceCoz(double enlem, double boylam, String il) async {
    try {
      final u = Uri.parse("https://nominatim.openstreetmap.org/reverse"
          "?format=jsonv2&zoom=10&addressdetails=1&accept-language=tr"
          "&lat=$enlem&lon=$boylam");
      final y = await ag
          .get(u, headers: {"User-Agent": "Buluvo/1.0 (https://buluvo.com)"})
          .timeout(const Duration(seconds: 10));
      if (y.statusCode != 200) return null;
      final g = jsonDecode(y.body);
      if (g is! Map) return null;
      final a = (g["address"] as Map?) ?? const {};
      for (final alan in ["town", "county", "district", "city_district", "suburb", "municipality", "city"]) {
        final e = ilceEsle(il, a[alan]?.toString());
        if (e != null) return e;
      }
    } catch (_) {
      // adres servisi yoksa yalnizca il ile devam
    }
    return null;
  }

  /// Konumdan en yakin il merkezini bulur.
  static String? enYakinIl(double enlem, double boylam) {
    String? en;
    double enKisa = double.infinity;
    for (final i in iller) {
      final e = (i["enlem"] as num?)?.toDouble();
      final b = (i["boylam"] as num?)?.toDouble();
      if (e == null || b == null) continue;
      final dx = (b - boylam) * matematik.cos(enlem * matematik.pi / 180);
      final dy = e - enlem;
      final uzak = dx * dx + dy * dy;
      if (uzak < enKisa) {
        enKisa = uzak;
        en = i["ad"]?.toString();
      }
    }
    return en;
  }

  /// Cihaz konumundan il bulur. Basarisizsa nedenini birlikte dondurur,
  /// boylece kullaniciya "ne yapmali" diyebiliyoruz.
  static Future<KonumSonuc> konumdanIl() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return KonumSonuc.hata(
          "Telefonun konum servisi kapali. Ayarlardan konumu acip tekrar dene.");
    }

    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) {
      izin = await Geolocator.requestPermission();
    }
    if (izin == LocationPermission.deniedForever) {
      return KonumSonuc.hata(
          "Konum izni kapali. Ayarlar > Uygulamalar > Buluvo > Izinler > Konum'dan acabilirsin.");
    }
    if (izin == LocationPermission.denied) {
      return KonumSonuc.hata("Konum izni verilmedi. Ili listeden de secebilirsin.");
    }

    Position? k;
    try {
      k = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      // Zaman asimi veya saglayici hatasi: son bilinen konuma dusuyoruz.
      try {
        k = await Geolocator.getLastKnownPosition();
      } catch (_) {
        k = null;
      }
    }
    k ??= await Geolocator.getLastKnownPosition();
    if (k == null) {
      return KonumSonuc.hata(
          "Konum su an alinamadi. Acik alanda tekrar dene ya da ili listeden sec.");
    }

    try {
      await yukle();
    } catch (_) {
      return KonumSonuc.hata("Il listesi alinamadi. Internetini kontrol et.");
    }

    final il = enYakinIl(k.latitude, k.longitude);
    final ilce = il == null ? null : await ilceCoz(k.latitude, k.longitude, il);
    if (il == null) {
      return KonumSonuc.hata("Konumun Turkiye disinda gorunuyor. Ili listeden sec.");
    }
    return KonumSonuc.basarili(il, ilce);
  }
}

/// Konum aramasinin sonucu: ya il, ya da kullaniciya gosterilecek neden.
class KonumSonuc {
  final String? il;
  final String? ilce;
  final String? neden;
  const KonumSonuc._(this.il, this.ilce, this.neden);
  factory KonumSonuc.basarili(String il, [String? ilce]) => KonumSonuc._(il, ilce, null);
  factory KonumSonuc.hata(String neden) => KonumSonuc._(null, null, neden);
  bool get oldu => il != null;
  String get yazi => ilce == null ? (il ?? "") : "$ilce, $il";
}

/// Il + ilce secimi ve "Konumumu bul" dugmesi. Kayit ve profil ekranlari paylasir.
class IlIlceSecici extends StatefulWidget {
  final String? il;
  final String? ilce;
  final void Function(String? il, String? ilce) degisti;
  const IlIlceSecici({super.key, this.il, this.ilce, required this.degisti});

  @override
  State<IlIlceSecici> createState() => _IlIlceSeciciDurum();
}

class _IlIlceSeciciDurum extends State<IlIlceSecici> {
  bool _yukleniyor = true;
  bool _konumAraniyor = false;
  String? _il;
  String? _ilce;

  @override
  void initState() {
    super.initState();
    _il = widget.il;
    _ilce = widget.ilce;
    _getir();
  }

  Future<void> _getir() async {
    try {
      await Yerler.yukle();
    } catch (_) {
      // liste alinamazsa alanlar bos kalir
    }
    if (mounted) setState(() => _yukleniyor = false);
  }

  Future<void> _konumBul() async {
    setState(() => _konumAraniyor = true);
    try {
      final sonuc = await Yerler.konumdanIl();
      if (!mounted) return;
      if (!sonuc.oldu) {
        blvBildir(context, sonuc.neden ?? "Konum alinamadi.", hata: true);
      } else {
        setState(() {
          _il = sonuc.il;
          _ilce = sonuc.ilce;
        });
        widget.degisti(_il, _ilce);
        blvBildir(context, "Konumun: ${sonuc.yazi}");
      }
    } catch (e) {
      if (mounted) blvBildir(context, "Konum alinamadi: $e", hata: true);
    } finally {
      if (mounted) setState(() => _konumAraniyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    if (_yukleniyor) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
            child: SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.2))),
      );
    }

    final ilAdlari = Yerler.iller.map((e) => e["ad"].toString()).toList();
    final ilceListe = Yerler.ilceler(_il);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: ilAdlari.contains(_il) ? _il : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: "Il",
            prefixIcon: Icon(Icons.location_city, color: blvSolukGri),
          ),
          dropdownColor: blvYuzey,
          items: [
            for (final a in ilAdlari) DropdownMenuItem(value: a, child: Text(a)),
          ],
          onChanged: (d) {
            setState(() {
              _il = d;
              _ilce = null;
            });
            widget.degisti(_il, _ilce);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: ilceListe.contains(_ilce) ? _ilce : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: _il == null ? "Ilce (once il sec)" : "Ilce",
            prefixIcon: const Icon(Icons.place_outlined, color: blvSolukGri),
          ),
          dropdownColor: blvYuzey,
          items: [
            for (final a in ilceListe) DropdownMenuItem(value: a, child: Text(a)),
          ],
          onChanged: ilceListe.isEmpty
              ? null
              : (d) {
                  setState(() => _ilce = d);
                  widget.degisti(_il, _ilce);
                },
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _konumAraniyor ? null : _konumBul,
          icon: _konumAraniyor
              ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location, size: 18),
          label: Text(_konumAraniyor ? "Konum araniyor..." : "Konumumu bul"),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
        ),
      ],
    );
  }
}

/// Gun / Ay / Yil secimi. Dogum tarihi icin.
class DogumTarihiSecici extends StatefulWidget {
  final int? gun;
  final int? ay;
  final int? yil;
  final void Function(int? gun, int? ay, int? yil) degisti;
  const DogumTarihiSecici({super.key, this.gun, this.ay, this.yil, required this.degisti});

  @override
  State<DogumTarihiSecici> createState() => _DogumTarihiSeciciDurum();
}

class _DogumTarihiSeciciDurum extends State<DogumTarihiSecici> {
  static const _aylar = [
    "Ocak", "Subat", "Mart", "Nisan", "Mayis", "Haziran",
    "Temmuz", "Agustos", "Eylul", "Ekim", "Kasim", "Aralik",
  ];

  int? _gun;
  int? _ay;
  int? _yil;

  @override
  void initState() {
    super.initState();
    _gun = widget.gun;
    _ay = widget.ay;
    _yil = widget.yil;
  }

  int get _gunSayisi {
    final a = _ay;
    final y = _yil;
    if (a == null) return 31;
    if (a == 2) {
      final artik = y != null && (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0));
      return artik ? 29 : 28;
    }
    return const [1, 3, 5, 7, 8, 10, 12].contains(a) ? 31 : 30;
  }

  void _bildir() => widget.degisti(_gun, _ay, _yil);

  @override
  Widget build(BuildContext baglam) {
    final buYil = DateTime.now().year;
    final yillar = [for (var y = buYil - 18; y >= buYil - 80; y--) y];
    final gunler = [for (var g = 1; g <= _gunSayisi; g++) g];

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            initialValue: gunler.contains(_gun) ? _gun : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: "Gun"),
            dropdownColor: blvYuzey,
            items: [for (final g in gunler) DropdownMenuItem(value: g, child: Text("$g"))],
            onChanged: (d) {
              setState(() => _gun = d);
              _bildir();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 4,
          child: DropdownButtonFormField<int>(
            initialValue: _ay,
            isExpanded: true,
            decoration: const InputDecoration(labelText: "Ay"),
            dropdownColor: blvYuzey,
            items: [
              for (var i = 0; i < 12; i++) DropdownMenuItem(value: i + 1, child: Text(_aylar[i])),
            ],
            onChanged: (d) {
              setState(() {
                _ay = d;
                if (_gun != null && _gun! > _gunSayisi) _gun = null;
              });
              _bildir();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            initialValue: yillar.contains(_yil) ? _yil : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: "Yil"),
            dropdownColor: blvYuzey,
            items: [for (final y in yillar) DropdownMenuItem(value: y, child: Text("$y"))],
            onChanged: (d) {
              setState(() {
                _yil = d;
                if (_gun != null && _gun! > _gunSayisi) _gun = null;
              });
              _bildir();
            },
          ),
        ),
      ],
    );
  }
}
