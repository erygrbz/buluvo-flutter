import "package:flutter/services.dart";
import "package:google_sign_in/google_sign_in.dart";

import "api.dart";

/// Google ile giris.
///
/// Akis: Google hesabi secilir -> idToken alinir -> sunucuda dogrulanir ->
/// Buluvo oturumu acilir. Sifre hicbir asamada uygulamaya girilmez.
class GoogleGiris {
  /// Sunucunun bekledigi web istemci kimligi (ayarlar.json -> googleGiris.istemciId).
  /// Android'de idToken ancak bu deger verilirse donuyor.
  static const String _sunucuIstemci =
      "972797405088-ecllt6gs3m2o1hmt0kuamqc60u49jcmr.apps.googleusercontent.com";

  static final GoogleSignIn _google = GoogleSignIn(
    scopes: const ["email", "profile"],
    serverClientId: _sunucuIstemci,
  );

  static String _kisalt(String s) => s.length > 110 ? s.substring(0, 110) : s;

  /// Oturum acar. Donen deger: profil tamamlanmis mi.
  /// Kullanici vazgecerse null doner.
  static Future<bool?> girisYap() async {
    GoogleSignInAccount? hesap;
    try {
      hesap = await _google.signIn();
    } on PlatformException catch (e) {
      // Ham kodu gosteriyoruz ki sorun tesbit edilebilsin (10 = DEVELOPER_ERROR).
      throw ApiHata(0,
          "Google girisi yapilamadi. E-posta koduyla girebilirsin.\n[${_kisalt("${e.code}: ${e.message ?? ""}")}]");
    } catch (e) {
      throw ApiHata(0, "Google girisi yapilamadi.\n[${_kisalt(e.toString())}]");
    }
    if (hesap == null) return null; // kullanici vazgecti

    final kimlik = await hesap.authentication;
    final idToken = kimlik.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw ApiHata(0, "Google kimligi alinamadi (idToken bos). Tekrar deneyin.");
    }

    return Api.googleGiris(idToken);
  }

  /// Cikista Google oturumunu da birakir ki bir dahaki giriste hesap sorulsun.
  static Future<void> cikis() async {
    try {
      await _google.signOut();
    } catch (_) {
      // Google oturumu zaten kapaliysa sorun degil
    }
  }
}
