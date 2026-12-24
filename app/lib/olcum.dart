import "package:facebook_app_events/facebook_app_events.dart";
import "package:firebase_analytics/firebase_analytics.dart";
import "package:firebase_core/firebase_core.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Tek olcum noktasi. Google (Firebase) ve Meta bagli; TikTok SDK'si
/// eklendiginde ayni cagrilar oraya da yonlendirilecek, ekran kodlari
/// degismeyecek.
///
/// Olay adlari Google Ads'in iceri aktarabilmesi icin GA4 standardina
/// uyar (sign_up, login, purchase). Geri kalani ozel olaydir.
class Olcum {
  static FirebaseAnalytics? _fa;
  static FacebookAppEvents? _meta;
  static bool _acik = false;

  /// Acilista bir kez. Firebase zaten baslatildiysa tekrar baslatmaz.
  /// Hata olursa uygulama calismaya devam eder, yalnizca olcum kapali kalir.
  static Future<void> baslat() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      _fa = FirebaseAnalytics.instance;
      await _fa!.setAnalyticsCollectionEnabled(true);
      _acik = true;
    } catch (_) {
      _acik = false;
    }
    // Meta ayri try icinde: Firebase patlarsa Meta yine calissin, tersi de.
    try {
      final m = FacebookAppEvents();
      await m.setAdvertiserTracking(enabled: true);
      _meta = m;
    } catch (_) {
      _meta = null;
    }
  }

  static Future<void> _olay(String ad, [Map<String, Object>? p]) async {
    if (_acik && _fa != null) {
      try {
        await _fa!.logEvent(name: ad, parameters: p);
      } catch (_) {}
    }
    if (_meta != null) {
      try {
        await _meta!.logEvent(name: ad, parameters: p);
      } catch (_) {}
    }
  }

  /// Meta tarafinin standart satin alma olayi. GA4'e giden "purchase"
  /// olayina ek olarak cagrilir; Meta gelir optimizasyonu bunu bekler.
  static Future<void> _metaSatinAlma(double? tutar, String? paraBirimi) async {
    if (_meta == null || tutar == null || paraBirimi == null) return;
    try {
      await _meta!.logPurchase(amount: tutar, currency: paraBirimi);
    } catch (_) {}
  }

  static Future<void> _ozellik(String ad, String? deger) async {
    if (!_acik || _fa == null) return;
    try {
      await _fa!.setUserProperty(name: ad, value: deger);
    } catch (_) {}
  }

  // --- Oturum ---------------------------------------------------------

  /// Yeni hesap acildi. yontem: "eposta" | "google"
  static Future<void> kayitTamamlandi(String yontem) async {
    await _olay("sign_up", {"method": yontem});
    if (_meta != null) {
      try {
        await _meta!.logCompletedRegistration(registrationMethod: yontem);
      } catch (_) {}
    }
  }

  /// Mevcut hesapla giris. yontem: "sifre" | "kod" | "google"
  static Future<void> girisYapildi(String yontem) =>
      _olay("login", {"method": yontem});

  static Future<void> cikisYapildi() async {
    if (_meta != null) {
      try {
        await _meta!.clearUserID();
      } catch (_) {}
    }
    await _ozellik("cinsiyet", null);
    await _ozellik("sehir", null);
    await _ozellik("yas_araligi", null);
  }

  /// Kullanici kimligi ve kirilim ozellikleri. Kisisel veri gonderilmez;
  /// yalniz kirilim icin cinsiyet, sehir ve yas araligi yazilir.
  static Future<void> kullanici({
    String? id,
    String? cinsiyet,
    String? sehir,
    int? yas,
  }) async {
    if (id != null && _meta != null) {
      try {
        await _meta!.setUserID(id);
      } catch (_) {}
    }
    if (!_acik || _fa == null) return;
    try {
      if (id != null) await _fa!.setUserId(id: id);
    } catch (_) {}
    if (cinsiyet != null) await _ozellik("cinsiyet", cinsiyet);
    if (sehir != null) await _ozellik("sehir", sehir);
    if (yas != null) await _ozellik("yas_araligi", _yasAraligi(yas));
  }

  static String _yasAraligi(int yas) {
    if (yas < 25) return "18-24";
    if (yas < 35) return "25-34";
    if (yas < 45) return "35-44";
    if (yas < 55) return "45-54";
    return "55+";
  }

  // --- Profil ---------------------------------------------------------

  /// Profil tamamlama yuzdesi degisti.
  static Future<void> profilTamamlandi(int yuzde) =>
      _olay("profil_tamamlandi", {"yuzde": yuzde});

  static Future<void> fotoYuklendi(int toplam) =>
      _olay("foto_yuklendi", {"toplam": toplam});

  static Future<void> maviTik() => _olay("mavi_tik");

  // --- Etkilesim ------------------------------------------------------

  /// kaynak: "deste" | "kesfet" | "begenenler"
  static Future<void> begeni(String kaynak) =>
      _olay("begeni", {"kaynak": kaynak});

  static Future<void> eslesme() => _olay("eslesme");

  /// Mesaj gonderildi. Kullanicinin ilk mesaji ise ayrica "ilk_mesaj"
  /// olayi gider; bu bayrak telefonda saklanir, sohbet basina degil
  /// kullanici basina bir kez tetiklenir.
  static Future<void> mesajGonderildi() async {
    await _olay("mesaj_gonderildi");
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_ilkMesajAnahtar) == true) return;
      await p.setBool(_ilkMesajAnahtar, true);
      await _olay("ilk_mesaj");
    } catch (_) {}
  }

  static const _ilkMesajAnahtar = "olcum_ilk_mesaj";

  // --- Gelir ----------------------------------------------------------

  /// Jeton satin alindi ve sunucuda dogrulandi.
  static Future<void> jetonAlindi({
    required String urun,
    double? tutar,
    String? paraBirimi,
    int? jeton,
  }) async {
    await _olay("purchase", {
      "transaction_id": urun,
      "item_id": urun,
      "item_category": "jeton",
      if (tutar != null) "value": tutar,
      if (paraBirimi != null) "currency": paraBirimi,
      if (jeton != null) "quantity": jeton,
    });
    await _metaSatinAlma(tutar, paraBirimi);
  }

  /// VIP aboneligi basladi.
  static Future<void> vipBasladi({
    required String urun,
    double? tutar,
    String? paraBirimi,
  }) async {
    await _olay("purchase", {
      "transaction_id": urun,
      "item_id": urun,
      "item_category": "vip",
      if (tutar != null) "value": tutar,
      if (paraBirimi != null) "currency": paraBirimi,
    });
    await _metaSatinAlma(tutar, paraBirimi);
  }

  /// Jeton ekrani acildi (satin alma hunisinin baslangici).
  static Future<void> jetonEkrani(String neden) =>
      _olay("begin_checkout", {"neden": neden});

  // --- Ekranlar -------------------------------------------------------

  static Future<void> ekran(String ad) async {
    if (!_acik || _fa == null) return;
    try {
      await _fa!.logScreenView(screenName: ad);
    } catch (_) {}
  }
}
