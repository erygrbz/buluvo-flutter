import "package:flutter/services.dart";
import "package:google_sign_in/google_sign_in.dart";

import "api.dart";

/// Google ile giris.
///
/// Akis: Google hesabi secilir -> idToken alinir -> sunucuda dogrulanir ->
/// Buluvo oturumu acilir. Sifre hicbir asamada uygulamaya girilmez.
class GoogleGiris {
  /// Sunucunun bekledigi web istemci kimligi (ayarlar.json -> googleGiris.istemciId).
  /// Android tarafinda idToken ancak bu deger verilirse donuyor.
  static const String _sunucuIstemci =
      "972797405088-ecllt6gs3m2o1hmt0kuamqc60u49jcmr.apps.googleusercontent.com";

  static final GoogleSignIn _google = GoogleSignIn(
    scopes: const ["email", "profile"],
    serverClientId: _sunucuIstemci,
  );

  /// Oturum acar. Donen deger: profil tamamlanmis mi.
  /// Kullanici vazgecerse null doner.
  static Future<bool?> girisYap() async {
    GoogleSignInAccount? hesap;
    try {
      hesap = await _google.signIn();
    } on PlatformException catch (e) {
      // 10 = DEVELOPER_ERROR: imza parmak izi Google tarafinda tanimli degil
      if (e.code == "sign_in_failed" && e.message != null && e.message!.contains("10")) {
        throw ApiHata(0, "Google girisi bu surumde tanimli degil. E-posta koduyla girebilirsin.");
      }
      throw ApiHata(0, "Google girisi yapilamadi. E-posta koduyla girebilirsin.");
    }
    if (hesap == null) return null; // kullanici vazgecti

    final kimlik = await hesap.authentication;
    final idToken = kimlik.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw ApiHata(0, "Google kimligi alinamadi. Tekrar deneyin.");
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
