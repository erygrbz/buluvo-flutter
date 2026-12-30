import "dart:convert";
import "package:http/http.dart" as http;
import "package:shared_preferences/shared_preferences.dart";

/// Yeni temiz API. Eski WebView kabugundan farkli olarak burada
/// yalnizca veri tasinir; ekranlari Flutter cizer.
const String kApiTaban = "https://api.buluvo.com";

/// Fotograflari artik API nin kendisi servis ediyor: /v1/foto/<fotograf-id>
const String kFotoTaban = "$kApiTaban/v1/foto";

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
  /// Jeton yetmedigi (402) her istekte cagrilir. Ekran kendi icinde
  /// yakalamadiysa uygulama bunu kullanarak satin alma penceresini acar.
  static void Function(String mesaj)? jetonBitti;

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

  static Future<Map<String, dynamic>> put(String yol, Map<String, dynamic> govde) async {
    final y = await http
        .put(Uri.parse("$kApiTaban$yol"),
            headers: _basliklar(govdeVar: true), body: jsonEncode(govde))
        .timeout(const Duration(seconds: 25));
    return _coz(y);
  }

  static Future<Map<String, dynamic>> post(String yol, [Map<String, dynamic>? govde]) async {
    final y = await http
        .post(Uri.parse("$kApiTaban$yol"),
            headers: _basliklar(govdeVar: true), body: jsonEncode(govde ?? const {}))
        .timeout(const Duration(seconds: 45));
    return _coz(y);
  }

  static Map<String, dynamic> _coz(http.Response y) {
    Map<String, dynamic> d;
    try {
      d = jsonDecode(utf8.decode(y.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiHata(y.statusCode, "Sunucudan beklenmeyen bir yanıt geldi.");
    }
    if (y.statusCode >= 400 || d["ok"] != true) {
      final h = ApiHata(y.statusCode, (d["hata"] ?? "Bir hata oluştu.").toString());
      if (h.jetonYetersiz) {
        try {
          jetonBitti?.call(h.mesaj);
        } catch (_) {}
      }
      throw h;
    }
    return d;
  }

  /// Resim indirirken kullanilacak basliklar (sohbet fotograflari korumali).
  static Map<String, String> get resimBasliklari {
    final t = _token;
    return t == null ? const {} : {"authorization": "Bearer $t"};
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

  // --- e-posta kodu ile giris ---
  static Future<void> kodIste(String eposta) async {
    await post("/v1/kimlik/kod-iste", {"eposta": eposta});
  }

  static Future<bool> kodDogrula(String eposta, String kod) async {
    final d = await post("/v1/kimlik/kod-dogrula", {"eposta": eposta, "kod": kod});
    await tokenYaz(d["token"] as String);
    return d["profilVar"] == true;
  }

  /// Google ile giris: idToken sunucuda dogrulanir, oturum acilir.
  /// Doner: profil tamamlanmis mi.
  static Future<bool> googleGiris(String idToken) async {
    final d = await post("/v1/kimlik/google", {"idToken": idToken});
    await tokenYaz(d["token"] as String);
    return d["profilVar"] == true;
  }

  // --- yeni uyelik ---
  static Future<void> kayitKodIste(String eposta) async {
    await post("/v1/kayit/kod-iste", {"eposta": eposta});
  }

  static Future<void> kayitTamamla({
    required String eposta,
    required String kod,
    required String ad,
    required int dogumYili,
    required String cinsiyet,
    required String aranan,
    required String sehir,
    String? ilce,
    String? sifre,
    String? dogumTarihi,
  }) async {
    final d = await post("/v1/kayit/tamamla", {
      "eposta": eposta,
      "kod": kod,
      "ad": ad,
      "dogumYili": dogumYili,
      "cinsiyet": cinsiyet,
      "aranan": aranan,
      "sehir": sehir,
      if (ilce != null && ilce.isNotEmpty) "ilce": ilce,
      if (sifre != null && sifre.isNotEmpty) "sifre": sifre,
      if (dogumTarihi != null) "dogumTarihi": dogumTarihi,
    });
    await tokenYaz(d["token"] as String);
  }

  // --- kesfet, profil, guvenlik ---
  static Future<Map<String, dynamic>> kesfet({int limit = 40}) => get("/v1/kesfet?limit=$limit");
  static Future<Map<String, dynamic>> profil(String id) => get("/v1/profil/$id");
  static Future<Map<String, dynamic>> profilGuncelle(Map<String, dynamic> alanlar) =>
      put("/v1/profil", alanlar);
  static Future<Map<String, dynamic>> engelle(String hedef) => post("/v1/engelle", {"hedef": hedef});
  static Future<Map<String, dynamic>> sikayet(String hedef, String sebep, String aciklama) =>
      post("/v1/sikayet", {"hedef": hedef, "sebep": sebep, "aciklama": aciklama});
  static Future<Map<String, dynamic>> hesapSil(String sebep) => post("/v1/hesap-sil", {"sebep": sebep});

  // --- bildirim ve jeton ---
  static Future<Map<String, dynamic>> cihazKaydet(String token, String platform) =>
      post("/v1/bildirim/cihaz", {"token": token, "platform": platform});
  static Future<Map<String, dynamic>> cihazSil(String token) =>
      post("/v1/bildirim/cihaz-sil", {"token": token});
  static Future<Map<String, dynamic>> okunmamis() => get("/v1/okunmamis");

  /// Beni begenenler (henuz karsilik verilmemis olanlar)
  static Future<Map<String, dynamic>> begenenler() => get("/v1/begenenler");
  static Future<Map<String, dynamic>> jeton() => get("/v1/jeton");

  /// VIP durumu: aktif mi, bitis, Super Like bakiyesi ve paketler.
  static Future<Map<String, dynamic>> vip() => get("/v1/vip");

  /// Play abonelik makbuzunu sunucuda dogrular, uyeligi acar.
  static Future<Map<String, dynamic>> vipSatinalma({
    required String playId,
    required String token,
  }) =>
      post("/v1/vip/satinalma", {"playId": playId, "token": token});

  /// Super Like gonderir. Hak kalmadiysa 402 doner.
  static Future<Map<String, dynamic>> superBegen(String hedef) =>
      post("/v1/deste/super", {"hedef": hedef});

  /// Play Store satin almasini sunucuda dogrular ve jetonu hesaba yazar.
  static Future<Map<String, dynamic>> jetonSatinalma({
    required String urun,
    required String token,
    String? siparis,
  }) =>
      post("/v1/jeton/satinalma", {
        "urun": urun,
        "token": token,
        if (siparis != null) "siparis": siparis,
      });

  // --- profil tamamlama (Google ile gelenler icin) ---
  static Future<void> profilTamamla({
    required String ad,
    required int dogumYili,
    required String cinsiyet,
    required String aranan,
    required String sehir,
    String? ilce,
    String? dogumTarihi,
  }) async {
    await post("/v1/profil/tamamla", {
      "ad": ad,
      "dogumYili": dogumYili,
      "cinsiyet": cinsiyet,
      "aranan": aranan,
      "sehir": sehir,
      if (ilce != null && ilce.isNotEmpty) "ilce": ilce,
      if (dogumTarihi != null) "dogumTarihi": dogumTarihi,
    });
  }

  // --- fotograf ---
  static Future<Map<String, dynamic>> fotoListe() => get("/v1/foto");
  static Future<Map<String, dynamic>> fotoYukle(String base64Veri) =>
      post("/v1/foto", {"veri": base64Veri});
  static Future<Map<String, dynamic>> fotoSil(String id) => post("/v1/foto/sil", {"id": id});

  // --- sohbet fotografi (ucretsiz gonderilir, alicida bulanik gelir) ---

  /// Sohbete fotograf gonderir. [tam] net goruntu, [onizleme] 24 piksellik
  /// kucuk goruntu; alici jeton odeyene kadar yalnizca onizlemeyi alir.
  static Future<Map<String, dynamic>> mesajFotoGonder(
          String sohbetId, String tam, String onizleme) =>
      post("/v1/sohbet/$sohbetId/foto", {"veri": tam, "onizleme": onizleme});

  /// Mesaji yalnizca kendi listemden kaldirir (karsi taraf gormeye devam eder).
  static Future<Map<String, dynamic>> mesajSil(String mesajId) =>
      post("/v1/mesaj/$mesajId/sil");

  /// Sohbeti yalnizca kendi listemden kaldirir.
  static Future<Map<String, dynamic>> sohbetSil(String sohbetId) =>
      post("/v1/sohbet/$sohbetId/sil");

  /// Bulanik fotografi jetonla acar.
  static Future<Map<String, dynamic>> mesajFotoAc(String mesajId) =>
      post("/v1/mesaj/$mesajId/ac");

  /// Sohbet fotografinin adresi (oturum basligi ile istenir).
  static String mesajFotoUrl(String mesajId, {bool kilitli = false}) =>
      "$kApiTaban/v1/mesaj/$mesajId/foto${kilitli ? "?k=1" : ""}";

  /// Kesfet/profil ekranindan dogrudan sohbet acar (eslesme sarti yok).
  static Future<Map<String, dynamic>> sohbetBaslat(String hedef) =>
      post("/v1/sohbet/baslat", {"hedef": hedef});

  // --- ilgi alanlari, kisa sorular, profil tamamlanma ---

  /// Ilgi listesi, secimlerim, sorular ve tamamlanma yuzdesi.
  static Future<Map<String, dynamic>> profilEkstra() => get("/v1/profil-ekstra");

  /// Secilen ilgi alanlari ve soru cevaplarini kaydeder.
  static Future<Map<String, dynamic>> profilEkstraYaz({
    List<String>? ilgiler,
    Map<String, String>? cevaplar,
  }) =>
      post("/v1/profil-ekstra", {
        if (ilgiler != null) "ilgiler": ilgiler,
        if (cevaplar != null) "cevaplar": cevaplar,
      });

  /// Il ve ilce listesi (sunucudan, bir kez indirilir).
  static Future<Map<String, dynamic>> yerler() => get("/v1/yerler");

  // --- boost ---
  static Future<Map<String, dynamic>> boostDurum() => get("/v1/boost");
  static Future<Map<String, dynamic>> boostBaslat() => post("/v1/boost");

  // --- sifremi unuttum ---
  static Future<void> sifreKodIste(String eposta) async {
    await post("/v1/kimlik/sifre-kod", {"eposta": eposta});
  }

  static Future<void> sifreYenile(String eposta, String kod, String sifre) async {
    await post("/v1/kimlik/sifre-yenile", {"eposta": eposta, "kod": kod, "sifre": sifre});
  }

  /// Yazma sinyali: moderator panelinde "yaziyor..." gostergesi icin.
  /// Ekran en cok 3 saniyede bir cagirir; sinyal kaybi onemsizdir.
  static Future<void> yaziyor(String sohbetId) async {
    try {
      await post("/v1/sohbet/yaziyor", {"m": sohbetId});
    } catch (_) {
      // gosterge sinyali; hata yutulur
    }
  }

  /// Uzun yoklama: yeni mesaj gelene kadar sunucu istegi acik tutar (en fazla ~25 sn).
  static Future<Map<String, dynamic>> mesajBekle(String sohbetId, String? sonMesajId) async {
    final y = Uri.parse("$kApiTaban/v1/sohbet/$sohbetId/bekle"
        "${sonMesajId != null ? "?sonra=$sonMesajId" : ""}");
    final c = await http.get(y, headers: _basliklar()).timeout(const Duration(seconds: 40));
    return _coz(c);
  }
}
