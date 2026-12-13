import "dart:convert";
import "package:http/http.dart" as http;
import "package:shared_preferences/shared_preferences.dart";

/// Yeni temiz API. Eski WebView kabugundan farkli olarak burada
/// yalnizca veri tasinir; ekranlari Flutter cizer.
const String kApiTaban = "https://api.buluvo.com";

/// Fotograflar hala mevcut sunucudan servis ediliyor.
const String kFotoTaban = "https://buluvo.com/foto";

class ApiHata implements Exception {
  final int kod;
  final String mesaj;
  ApiHata(this.kod, this.mesaj);
  bool get oturumYok => kod == 401;
  bool get jetonYetersiz => kod == 402;
  @override
  String toString() => mesaj;
}

class Api {
  static String? _token;
  static String? get token => _token;
  static bool get oturumVar => _token != null;

  static Future<void> baslat() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString("blv_token");
  }

  static Future<void> tokenYaz(String? t) async {
    _token = t;
    final p = await SharedPreferences.getInstance();
    if (t == null) {
      await p.remove("blv_token");
    } else {
      await p.setString("blv_token", t);
    }
  }

  static Map<String, String> _basliklar({bool govdeVar = false}) {
    final h = <String, String>{"accept": "application/json"};
    if (govdeVar) h["content-type"] = "application/json";
    final t = _token;
    if (t != null) h["authorization"] = "Bearer $t";
    return h;
  }

  static Future<Map<String, dynamic>> get(String yol) async {
    final y = await http
        .get(Uri.parse("$kApiTaban$yol"), headers: _basliklar())
        .timeout(const Duration(seconds: 25));
    return _coz(y);
  }

  static Future<Map<String, dynamic>> post(String yol, [Map<String, dynamic>? govde]) async {
    final y = await http
        .post(Uri.parse("$kApiTaban$yol"),
            headers: _basliklar(govdeVar: true), body: jsonEncode(govde ?? const {}))
        .timeout(const Duration(seconds: 25));
    return _coz(y);
  }

  static Map<String, dynamic> _coz(http.Response y) {
    Map<String, dynamic> d;
    try {
      d = jsonDecode(utf8.decode(y.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiHata(y.statusCode, "Sunucudan beklenmeyen bir yanit geldi.");
    }
    if (y.statusCode >= 400 || d["ok"] != true) {
      throw ApiHata(y.statusCode, (d["hata"] ?? "Bir hata olustu.").toString());
    }
    return d;
  }

  static String? fotoUrl(Object? anahtar) {
    final a = anahtar?.toString();
    if (a == null || a.isEmpty) return null;
    if (a.startsWith("http")) return a;
    return "$kFotoTaban/$a";
  }

  // --- uclar ---
  static Future<String> giris(String eposta, String sifre) async {
    final d = await post("/v1/kimlik/giris", {"eposta": eposta, "sifre": sifre});
    final t = d["token"] as String;
    await tokenYaz(t);
    return t;
  }

  static Future<void> cikis() async {
    try {
      await post("/v1/kimlik/cikis");
    } catch (_) {
      // oturum zaten gecersizse sorun degil
    }
    await tokenYaz(null);
  }

  static Future<Map<String, dynamic>> ben() => get("/v1/ben");
  static Future<Map<String, dynamic>> deste({int limit = 10}) => get("/v1/deste?limit=$limit");
  static Future<Map<String, dynamic>> kalan() => get("/v1/deste/kalan");
  static Future<Map<String, dynamic>> begen(String hedef) => post("/v1/deste/begen", {"hedef": hedef});
  static Future<Map<String, dynamic>> gec(String hedef) => post("/v1/deste/gec", {"hedef": hedef});
  static Future<Map<String, dynamic>> sohbetler() => get("/v1/sohbetler");
  static Future<Map<String, dynamic>> mesajlar(String id) => get("/v1/sohbet/$id/mesajlar");
  static Future<Map<String, dynamic>> mesajGonder(String id, String metin) =>
      post("/v1/sohbet/$id/mesaj", {"metin": metin});
}
